"""Unit tests for BSYN chart conversion, binary layout, and CRC validation."""

from __future__ import annotations

import binascii
import shutil
import struct
import subprocess
import tempfile
import unittest
from pathlib import Path

from tools import bsyn_convert


SAMPLE_OSU = """\
osu file format v14

[General]
AudioFilename: track.wav
Mode: 3

[Metadata]
Title: Test Chart

[Difficulty]
CircleSize: 4

[HitObjects]
448,192,1000,1,0,0:0:0:0:
64,192,1000,1,0,0:0:0:0:
192,192,1500,128,0,2200:0:0:0:0:
320,192,2500,1,0,0:0:0:0:
"""


class BsynConverterTests(unittest.TestCase):
    def test_parse_and_encode_chords_holds_and_crc(self) -> None:
        notes, audio_name, duration_ms = bsyn_convert.parse_osu(SAMPLE_OSU)
        self.assertEqual(audio_name, "track.wav")
        self.assertEqual(duration_ms, 2500)
        self.assertEqual(len(notes), 4)

        # Simultaneous chord at 1000 ms must be sorted by lane ascending (lane 0 before lane 3).
        self.assertEqual((notes[0].start_ms, notes[0].lane, notes[0].kind), (1000, 0, 0))
        self.assertEqual((notes[1].start_ms, notes[1].lane, notes[1].kind), (1000, 3, 0))
        self.assertEqual((notes[2].start_ms, notes[2].end_ms, notes[2].lane, notes[2].kind), (1500, 2200, 1, 1))
        self.assertEqual((notes[3].start_ms, notes[3].lane, notes[3].kind), (2500, 2, 0))

        blob = bsyn_convert.encode(notes, audio_name, duration_ms)
        self.assertEqual(len(blob), 64 + 4 * 16)

        header = bsyn_convert.HEADER.unpack(blob[:64])
        (
            magic,
            version,
            header_bytes,
            flags,
            key_count,
            record_bytes,
            reserved0,
            note_count,
            enc_duration,
            lead_in_us,
            audio_rate_hz,
            audio_field,
            chart_crc32,
            reserved1,
        ) = header

        self.assertEqual(magic, b"BSYN")
        self.assertEqual(version, 1)
        self.assertEqual(header_bytes, 64)
        self.assertEqual(flags, 1 | 2 | 4)  # MANIA | HAS_HOLDS | SORTED
        self.assertEqual(key_count, 4)
        self.assertEqual(record_bytes, 16)
        self.assertEqual(reserved0, 0)
        self.assertEqual(note_count, 4)
        self.assertEqual(enc_duration, 2500)
        self.assertEqual(lead_in_us, 0)
        self.assertEqual(audio_rate_hz, 48_000)
        self.assertEqual(audio_field.split(b"\0", 1)[0], b"track.wav")
        self.assertEqual(chart_crc32, binascii.crc32(blob[64:]) & 0xFFFFFFFF)
        self.assertEqual(reserved1, 0)

        rec0 = bsyn_convert.NOTE.unpack(blob[64:80])
        self.assertEqual(rec0[:5], (1000, 1000, 0, 0, 0))

    def test_empty_chart_encodes_valid_zero_crc(self) -> None:
        osu = """\
[General]
AudioFilename: empty.wav
Mode: 3

[Difficulty]
CircleSize: 4

[HitObjects]
"""
        notes, audio_name, duration_ms = bsyn_convert.parse_osu(osu)
        self.assertEqual(notes, [])
        self.assertEqual(duration_ms, 0)
        blob = bsyn_convert.encode(notes, audio_name, duration_ms)
        self.assertEqual(len(blob), 64)
        header = bsyn_convert.HEADER.unpack(blob)
        self.assertEqual(header[3], 1 | 4)  # MANIA | SORTED (no HAS_HOLDS)
        self.assertEqual(header[7], 0)
        self.assertEqual(header[12], 0)

    def test_rejects_non_mania_and_non_4k(self) -> None:
        with self.assertRaises(ValueError):
            bsyn_convert.parse_osu(SAMPLE_OSU.replace("Mode: 3", "Mode: 0"))
        with self.assertRaises(ValueError):
            bsyn_convert.parse_osu(SAMPLE_OSU.replace("CircleSize: 4", "CircleSize: 7"))

    def test_rejects_invalid_hold_and_coordinates(self) -> None:
        bad_hold = SAMPLE_OSU.replace("2200:0:0:0:0:", "1200:0:0:0:0:")
        with self.assertRaises(ValueError):
            bsyn_convert.parse_osu(bad_hold)

        bad_x = SAMPLE_OSU.replace("448,192,1000", "512,192,1000")
        with self.assertRaises(ValueError):
            bsyn_convert.parse_osu(bad_x)

    def test_rejects_overlong_audio_filename(self) -> None:
        with self.assertRaises(ValueError):
            bsyn_convert.encode([], "a" * 24, 0)

    def test_timing_points_and_demo_chart_fixture(self) -> None:
        repo_root = Path(__file__).resolve().parent.parent
        osu_path = repo_root / "assets" / "charts" / "demo_4k.osu"
        bsyn_path = repo_root / "assets" / "charts" / "demo_4k.bsyn"

        parsed = bsyn_convert.parse_beatmap(osu_path.read_text(encoding="utf-8-sig"))
        self.assertEqual(parsed.audio_name, "demo_4k.wav")
        self.assertEqual(len(parsed.notes), 22)
        self.assertEqual(parsed.duration_ms, 8000)
        self.assertEqual(len(parsed.timing_points), 2)
        self.assertAlmostEqual(parsed.initial_bpm or 0.0, 120.0)
        self.assertTrue(parsed.timing_points[0].uninherited)
        self.assertFalse(parsed.timing_points[1].uninherited)
        self.assertIsNone(parsed.timing_points[1].bpm)

        encoded = bsyn_convert.encode(parsed.notes, parsed.audio_name, parsed.duration_ms)
        self.assertEqual(bsyn_path.read_bytes(), encoded)

    def test_rejects_invalid_timing_point(self) -> None:
        bad_tp = SAMPLE_OSU + "\n[TimingPoints]\n1000,0,4,1,0,100,1,0\n"
        with self.assertRaises(ValueError):
            bsyn_convert.parse_beatmap(bad_tp)

    def test_c_loader_accepts_python_encoded_chart_when_gcc_available(self) -> None:
        gcc = shutil.which("gcc")
        if not gcc:
            self.skipTest("gcc not available on PATH")

        repo_root = Path(__file__).resolve().parent.parent
        blob = bsyn_convert.encode(*bsyn_convert.parse_osu(SAMPLE_OSU))

        harness_src = """\
#include <stdio.h>
#include <stdlib.h>
#include "bsyn_loader.h"

int main(int argc, char **argv) {
    FILE *f;
    uint8_t buf[4096];
    size_t n;
    bsyn_header_t hdr;
    bsyn_status_t st;
    if (argc != 2) return 2;
    f = fopen(argv[1], "rb");
    if (!f) return 3;
    n = fread(buf, 1, sizeof(buf), f);
    fclose(f);
    st = bsyn_validate_chart_buffer(buf, n, 64u, &hdr);
    if (st != BSYN_OK) return 10 - (int)st;
    if (hdr.note_count != 4u || hdr.duration_ms != 2500u) return 4;
    buf[64] ^= 0x80u;
    if (bsyn_validate_chart_buffer(buf, n, 64u, NULL) != BSYN_ERR_CRC_MISMATCH) return 5;
    return 0;
}
"""
        with tempfile.TemporaryDirectory() as tmp:
            tmp_dir = Path(tmp)
            bsyn_path = tmp_dir / "sample.bsyn"
            harness_c = tmp_dir / "harness.c"
            exe_path = tmp_dir / "harness.exe"
            bsyn_path.write_bytes(blob)
            harness_c.write_text(harness_src, encoding="utf-8")

            compile_res = subprocess.run(
                [
                    gcc,
                    "-std=c11",
                    "-Wall",
                    "-Wextra",
                    "-Werror",
                    "-DBSYN_NO_FATFS",
                    f"-I{repo_root / 'software' / 'include'}",
                    str(repo_root / "software" / "src" / "bsyn_loader.c"),
                    str(harness_c),
                    "-o",
                    str(exe_path),
                ],
                capture_output=True,
                text=True,
                check=False,
            )
            self.assertEqual(compile_res.returncode, 0, compile_res.stderr)

            run_res = subprocess.run([str(exe_path), str(bsyn_path)], capture_output=True, text=True, check=False)
            self.assertEqual(run_res.returncode, 0, run_res.stderr)


if __name__ == "__main__":
    unittest.main()
