#!/usr/bin/env python3
"""Convert a four-key osu!mania beatmap into the fixed-size BSYN v1 format."""

from __future__ import annotations

import argparse
import binascii
import struct
from dataclasses import dataclass
from pathlib import Path

HEADER = struct.Struct("<4sHHIBBHIIiI24sII")
NOTE = struct.Struct("<IIBBHI")


@dataclass(frozen=True)
class Note:
    start_ms: int
    end_ms: int
    lane: int
    kind: int
    note_id: int


@dataclass(frozen=True)
class TimingPoint:
    offset_ms: float
    beat_length_ms: float
    meter: int
    uninherited: bool

    @property
    def bpm(self) -> float | None:
        if not self.uninherited or self.beat_length_ms <= 0.0:
            return None
        return 60_000.0 / self.beat_length_ms


@dataclass(frozen=True)
class ParsedBeatmap:
    notes: list[Note]
    audio_name: str
    duration_ms: int
    timing_points: list[TimingPoint]
    title: str = ""
    artist: str = ""
    version: str = ""

    @property
    def initial_bpm(self) -> float | None:
        for tp in self.timing_points:
            if tp.bpm is not None:
                return tp.bpm
        return None


def _sections(text: str) -> dict[str, list[str]]:
    sections: dict[str, list[str]] = {}
    current: list[str] | None = None
    for raw in text.splitlines():
        line = raw.strip()
        if line.startswith("[") and line.endswith("]"):
            current = []
            sections[line[1:-1]] = current
        elif current is not None and line and not line.startswith("//"):
            current.append(line)
    return sections


def _key_values(lines: list[str]) -> dict[str, str]:
    result: dict[str, str] = {}
    for line in lines:
        if ":" not in line:
            continue
        key, value = line.split(":", 1)
        result[key.strip()] = value.strip()
    return result


def parse_timing_points(text: str) -> list[TimingPoint]:
    sections = _sections(text)
    points: list[TimingPoint] = []
    for raw in sections.get("TimingPoints", []):
        fields = [part.strip() for part in raw.split(",")]
        if len(fields) < 2:
            raise ValueError(f"Malformed TimingPoints line: {raw}")
        offset_ms = float(fields[0])
        beat_length_ms = float(fields[1])
        meter = int(fields[2]) if len(fields) >= 3 and fields[2] else 4
        if len(fields) >= 7 and fields[6] != "":
            uninherited = int(fields[6]) == 1
        else:
            uninherited = beat_length_ms > 0.0
        if uninherited and beat_length_ms <= 0.0:
            raise ValueError(f"Uninherited timing point must have positive beatLength: {raw}")
        points.append(
            TimingPoint(
                offset_ms=offset_ms,
                beat_length_ms=beat_length_ms,
                meter=meter,
                uninherited=uninherited,
            )
        )
    return points


def parse_beatmap(text: str) -> ParsedBeatmap:
    sections = _sections(text)
    general = _key_values(sections.get("General", []))
    metadata = _key_values(sections.get("Metadata", []))
    difficulty = _key_values(sections.get("Difficulty", []))

    if general.get("Mode") != "3":
        raise ValueError("The beatmap is not osu!mania (Mode: 3).")
    if float(difficulty.get("CircleSize", "0")) != 4.0:
        raise ValueError("Only four-key mania charts are supported (CircleSize: 4).")

    audio_name = general.get("AudioFilename", "")
    if not audio_name:
        raise ValueError("[General] AudioFilename is required.")

    timing_points = parse_timing_points(text)

    notes: list[Note] = []
    for note_id, raw in enumerate(sections.get("HitObjects", [])):
        fields = raw.split(",")
        if len(fields) < 5:
            raise ValueError(f"Malformed HitObjects line: {raw}")
        x = int(fields[0])
        start_ms = int(fields[2])
        object_type = int(fields[3])
        if not 0 <= x < 512:
            raise ValueError(f"osu!mania x coordinate out of range: {x}")
        lane = min(3, (x * 4) // 512)
        end_ms = start_ms
        kind = 0
        if object_type & 128:
            if len(fields) < 6 or not fields[5].split(":", 1)[0].isdigit():
                raise ValueError(f"Malformed hold note: {raw}")
            end_ms = int(fields[5].split(":", 1)[0])
            if end_ms < start_ms:
                raise ValueError(f"Hold note ends before it starts: {raw}")
            kind = 1
        notes.append(Note(start_ms, end_ms, lane, kind, note_id))

    notes.sort(key=lambda note: (note.start_ms, note.lane, note.end_ms, note.note_id))
    duration_ms = max((note.end_ms for note in notes), default=0)
    return ParsedBeatmap(
        notes=notes,
        audio_name=audio_name,
        duration_ms=duration_ms,
        timing_points=timing_points,
        title=metadata.get("Title", ""),
        artist=metadata.get("Artist", ""),
        version=metadata.get("Version", ""),
    )


def parse_osu(text: str) -> tuple[list[Note], str, int]:
    parsed = parse_beatmap(text)
    return parsed.notes, parsed.audio_name, parsed.duration_ms


def encode(notes: list[Note], audio_name: str, duration_ms: int, audio_rate_hz: int = 48_000) -> bytes:
    if len(audio_name.encode("utf-8")) > 23:
        raise ValueError("AudioFilename must fit in 23 UTF-8 bytes plus a NUL terminator.")
    record_bytes = b"".join(NOTE.pack(note.start_ms, note.end_ms, note.lane, note.kind, 0, note.note_id) for note in notes)
    flags = 1 | 4 | (2 if any(note.kind for note in notes) else 0)
    audio_field = audio_name.encode("utf-8") + b"\0"
    audio_field = audio_field.ljust(24, b"\0")
    header = HEADER.pack(
        b"BSYN", 1, HEADER.size, flags, 4, NOTE.size, 0,
        len(notes), duration_ms, 0, audio_rate_hz, audio_field,
        binascii.crc32(record_bytes) & 0xFFFFFFFF, 0,
    )
    assert len(header) == 64
    assert all(len(NOTE.pack(note.start_ms, note.end_ms, note.lane, note.kind, 0, note.note_id)) == 16 for note in notes)
    return header + record_bytes


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("input", type=Path, help="Input .osu file")
    parser.add_argument("output", type=Path, help="Output .bsyn file")
    parser.add_argument("--audio-rate", type=int, default=48_000)
    args = parser.parse_args()

    parsed = parse_beatmap(args.input.read_text(encoding="utf-8-sig"))
    args.output.write_bytes(encode(parsed.notes, parsed.audio_name, parsed.duration_ms, args.audio_rate))
    bpm_info = f", {parsed.initial_bpm:.1f} BPM" if parsed.initial_bpm is not None else ""
    print(f"wrote {len(parsed.notes)} notes to {args.output} ({parsed.audio_name}, {parsed.duration_ms} ms{bpm_info})")


if __name__ == "__main__":
    main()
