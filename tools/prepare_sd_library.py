#!/usr/bin/env python3
"""Prepare a FAT32-compatible BEAT//SYNC standalone microSD song library folder.

Creates:
    <output_dir>/
      BOOT.BIN                (copied if --boot-bin is provided)
      BEATSYNC/
        library/
          manifest.csv
        songs/
          song_001/
            metadata.txt
            chart.bsyn
            audio.pcm         (optional if hitsound-only)

Usage examples:
    # Build sample library from repository assets:
    python tools/prepare_sd_library.py --out build/sd_card --sample-library

    # Add custom .osu + audio entries:
    python tools/prepare_sd_library.py --out build/sd_card \
        --add path/to/song1.osu path/to/song1.mp3 \
        --add path/to/song2.bsyn path/to/song2.pcm
"""

from __future__ import annotations

import argparse
import shutil
import struct
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(REPO_ROOT / "tools"))

import bsyn_convert  # noqa: E402

HEADER_STRUCT = bsyn_convert.HEADER


def read_bsyn_duration_ms(bsyn_path: Path) -> int:
    raw = bsyn_path.read_bytes()
    if len(raw) < HEADER_STRUCT.size:
        raise ValueError(f"BSYN file too small: {bsyn_path}")
    fields = HEADER_STRUCT.unpack_from(raw, 0)
    magic = fields[0]
    if magic != b"BSYN":
        raise ValueError(f"Invalid BSYN magic in {bsyn_path}")
    return int(fields[8])


def sanitize_csv(text: str) -> str:
    return text.replace(",", " ").replace("\r", " ").replace("\n", " ").strip()


def add_song_entry(
    sd_root: Path,
    index: int,
    chart_src: Path,
    audio_src: Path | None,
    title: str = "",
    artist: str = "",
    difficulty: str = "",
    auto_audio: bool = False,
) -> dict[str, object]:
    song_id = f"song_{index:03d}"
    song_dir = sd_root / "BEATSYNC" / "songs" / song_id
    song_dir.mkdir(parents=True, exist_ok=True)

    chart_dst = song_dir / "chart.bsyn"
    if chart_src.suffix.lower() == ".osu":
        parsed = bsyn_convert.parse_beatmap(chart_src.read_text(encoding="utf-8-sig"))
        if len(parsed.notes) > 4096:
            raise ValueError(
                f"{chart_src.name} has {len(parsed.notes)} notes, exceeding the 4096-note PL Chart BRAM limit."
            )
        hdr_audio = parsed.audio_name if len(parsed.audio_name.encode("utf-8")) <= 23 else "audio.pcm"
        chart_dst.write_bytes(
            bsyn_convert.encode(parsed.notes, hdr_audio, parsed.duration_ms)
        )
        if auto_audio and audio_src is None and parsed.audio_name:
            cand_audio = chart_src.parent / parsed.audio_name
            if cand_audio.is_file():
                audio_src = cand_audio
        title = title or parsed.title or chart_src.stem
        artist = artist or parsed.artist or "Unknown Artist"
        difficulty = difficulty or parsed.version or "4K"
        duration_ms = parsed.duration_ms
    else:
        shutil.copy2(chart_src, chart_dst)
        duration_ms = read_bsyn_duration_ms(chart_dst)
        title = title or chart_src.stem.replace("_", " ").title()
        artist = artist or "BEAT//SYNC"
        difficulty = difficulty or "4K"

    audio_rel = ""
    if audio_src is not None and audio_src.is_file():
        audio_dst = song_dir / "audio.pcm"
        if audio_src.suffix.lower() == ".pcm":
            shutil.copy2(audio_src, audio_dst)
        else:
            import audio_to_pcm  # noqa: E402

            audio_to_pcm.convert_audio(audio_src, audio_dst)
        audio_rel = f"0:/BEATSYNC/songs/{song_id}/audio.pcm"

    title_clean = sanitize_csv(title)[:32]
    artist_clean = sanitize_csv(artist)[:32]
    diff_clean = sanitize_csv(difficulty)[:16]

    (song_dir / "metadata.txt").write_text(
        f"id={song_id}\n"
        f"title={title_clean}\n"
        f"artist={artist_clean}\n"
        f"difficulty={diff_clean}\n"
        f"duration_ms={duration_ms}\n",
        encoding="utf-8",
    )

    return {
        "id": song_id,
        "title": title_clean,
        "artist": artist_clean,
        "difficulty": diff_clean,
        "duration_ms": duration_ms,
        "chart_path": f"0:/BEATSYNC/songs/{song_id}/chart.bsyn",
        "audio_path": audio_rel,
    }


def write_manifest(sd_root: Path, entries: list[dict[str, object]]) -> Path:
    lib_dir = sd_root / "BEATSYNC" / "library"
    lib_dir.mkdir(parents=True, exist_ok=True)
    manifest_path = lib_dir / "manifest.csv"
    lines = ["id,title,artist,difficulty,duration_ms,chart_path,audio_path"]
    for e in entries:
        lines.append(
            f"{e['id']},{e['title']},{e['artist']},{e['difficulty']},"
            f"{e['duration_ms']},{e['chart_path']},{e['audio_path']}"
        )
    manifest_path.write_text("\n".join(lines) + "\n", encoding="utf-8")
    return manifest_path


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, required=True, help="Target SD staging directory")
    parser.add_argument("--boot-bin", type=Path, default=None, help="Optional BOOT.BIN to copy to SD root")
    parser.add_argument(
        "--sample-library",
        action="store_true",
        help="Populate with the repository's sample charts/audio",
    )
    parser.add_argument(
        "--add",
        nargs=2,
        metavar=("CHART", "AUDIO"),
        action="append",
        default=[],
        help="Add a song pair (.osu/.bsyn and .pcm/.mp3/.ogg/.wav, or '-' for hitsound-only)",
    )
    args = parser.parse_args()

    args.out.mkdir(parents=True, exist_ok=True)
    entries: list[dict[str, object]] = []

    if args.sample_library:
        demo_bsyn = REPO_ROOT / "assets" / "charts" / "demo_4k.bsyn"
        if demo_bsyn.is_file():
            entries.append(
                add_song_entry(
                    args.out,
                    len(entries) + 1,
                    demo_bsyn,
                    None,
                    title="DEMO 4K",
                    artist="BEAT//SYNC",
                    difficulty="TUTORIAL",
                )
            )
        teb_bsyn = REPO_ROOT / "assets" / "charts" / "tout_est_bien_easy.bsyn"
        teb_pcm = REPO_ROOT / "assets" / "songs" / "tout_est_bien_easy.pcm"
        if teb_bsyn.is_file():
            entries.append(
                add_song_entry(
                    args.out,
                    len(entries) + 1,
                    teb_bsyn,
                    teb_pcm if teb_pcm.is_file() else None,
                    title="TOUT EST BIEN",
                    artist="SAMPLE TRACK",
                    difficulty="EASY",
                )
            )

    for chart_arg, audio_arg in args.add:
        chart_path = Path(chart_arg)
        is_auto = audio_arg.lower() == "auto"
        audio_path = None if (audio_arg == "-" or is_auto) else Path(audio_arg)
        entries.append(
            add_song_entry(args.out, len(entries) + 1, chart_path, audio_path, auto_audio=is_auto)
        )

    if not entries:
        raise SystemExit("No songs specified. Use --sample-library and/or --add CHART AUDIO.")

    manifest = write_manifest(args.out, entries)

    if args.boot_bin is not None:
        if not args.boot_bin.is_file():
            raise FileNotFoundError(f"BOOT.BIN not found: {args.boot_bin}")
        shutil.copy2(args.boot_bin, args.out / "BOOT.BIN")

    print(f"Prepared BEAT//SYNC SD card tree at {args.out} ({len(entries)} songs, manifest: {manifest})")


if __name__ == "__main__":
    main()
