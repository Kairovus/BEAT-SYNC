#!/usr/bin/env python3
"""Convert .ogg / .mp3 / .wav / .flac audio to BEAT//SYNC raw 16-bit stereo PCM.

Output format:
  - Sample rate: 48,828 Hz (exact match to 50 MHz / 1024 = 48,828.125 Hz I2S frame rate)
  - Channels:    2 (interleaved little-endian int16: [15:0]=Left, [31:16]=Right)
  - Gain:        default 0.75 (-2.5 dB headroom for hitsound mixing)
"""

from __future__ import annotations

import argparse
import shutil
import subprocess
import wave
from pathlib import Path

import numpy as np

TARGET_RATE_HZ = 48_828


def _decode_with_miniaudio(src: Path, rate_hz: int) -> np.ndarray:
    import miniaudio  # type: ignore

    decoded = miniaudio.decode_file(
        str(src),
        output_format=miniaudio.SampleFormat.SIGNED16,
        nchannels=2,
        sample_rate=rate_hz,
    )
    return np.frombuffer(decoded.samples, dtype="<i2").reshape(-1, 2)


def _decode_with_ffmpeg(src: Path, rate_hz: int) -> np.ndarray:
    ffmpeg = shutil.which("ffmpeg")
    if not ffmpeg:
        raise RuntimeError("ffmpeg not found on PATH")
    cmd = [
        ffmpeg,
        "-v", "error",
        "-i", str(src),
        "-f", "s16le",
        "-acodec", "pcm_s16le",
        "-ac", "2",
        "-ar", str(rate_hz),
        "pipe:1",
    ]
    proc = subprocess.run(cmd, check=True, capture_output=True)
    return np.frombuffer(proc.stdout, dtype="<i2").reshape(-1, 2)


def _decode_wav_stdlib(src: Path, rate_hz: int) -> np.ndarray:
    with wave.open(str(src), "rb") as wf:
        ch = wf.getnchannels()
        sw = wf.getsampwidth()
        sr = wf.getframerate()
        raw = wf.readframes(wf.getnframes())
    if sw != 2:
        raise ValueError(f"Only 16-bit WAV supported in stdlib fallback (got {sw * 8}-bit)")
    samples = np.frombuffer(raw, dtype="<i2").reshape(-1, ch)
    if ch == 1:
        samples = np.repeat(samples, 2, axis=1)
    elif ch > 2:
        samples = samples[:, :2]
    if sr != rate_hz:
        n_out = int(round(samples.shape[0] * (rate_hz / sr)))
        x_old = np.linspace(0.0, 1.0, samples.shape[0], endpoint=False)
        x_new = np.linspace(0.0, 1.0, n_out, endpoint=False)
        left = np.interp(x_new, x_old, samples[:, 0].astype(np.float64))
        right = np.interp(x_new, x_old, samples[:, 1].astype(np.float64))
        samples = np.stack([left, right], axis=1).round().clip(-32768, 32767).astype("<i2")
    return samples


def convert_audio(src: Path, dst: Path, rate_hz: int = TARGET_RATE_HZ, gain: float = 0.75) -> tuple[int, float]:
    samples: np.ndarray | None = None
    errors: list[str] = []

    try:
        samples = _decode_with_miniaudio(src, rate_hz)
    except Exception as exc:
        errors.append(f"miniaudio: {exc}")

    if samples is None:
        try:
            samples = _decode_with_ffmpeg(src, rate_hz)
        except Exception as exc:
            errors.append(f"ffmpeg: {exc}")

    if samples is None and src.suffix.lower() == ".wav":
        samples = _decode_wav_stdlib(src, rate_hz)

    if samples is None:
        raise RuntimeError(
            "Unable to decode audio file. Install miniaudio (`python -m pip install miniaudio`) "
            f"or ffmpeg. Details: {'; '.join(errors)}"
        )

    if gain != 1.0:
        scaled = (samples.astype(np.float32) * float(gain)).round().clip(-32768, 32767).astype("<i2")
    else:
        scaled = samples.astype("<i2", copy=False)

    dst.parent.mkdir(parents=True, exist_ok=True)
    dst.write_bytes(scaled.tobytes())
    n_frames = int(scaled.shape[0])
    return n_frames, n_frames / float(rate_hz)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("input", type=Path, help="Input audio file (.ogg, .mp3, .wav, .flac)")
    parser.add_argument("output", type=Path, help="Output raw 16-bit stereo PCM file (.pcm)")
    parser.add_argument("--rate", type=int, default=TARGET_RATE_HZ, help="Output sample rate Hz")
    parser.add_argument("--gain", type=float, default=0.75, help="Linear gain scale (default 0.75)")
    args = parser.parse_args()

    n_frames, dur_s = convert_audio(args.input, args.output, args.rate, args.gain)
    size_mb = args.output.stat().st_size / (1024 * 1024)
    print(f"wrote {n_frames} stereo samples ({dur_s:.2f} s, {size_mb:.2f} MiB) to {args.output} @ {args.rate} Hz")


if __name__ == "__main__":
    main()
