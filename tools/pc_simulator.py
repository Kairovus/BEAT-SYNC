#!/usr/bin/env python3
"""BEAT//SYNC Interactive PC Console Simulator (no FPGA required).

Emulates the standalone Zybo Z7-10 console experience on Windows/macOS/Linux using
stdlib tkinter (+ winsound on Windows for 48,828 Hz PCM audio):
  - Loads real FAT32 SD library folders (BEATSYNC/library/manifest.csv)
  - Parses & validates real BSYN v1 binary charts (with CRC-32 check)
  - Plays real 48,828 Hz 16-bit stereo .pcm tracks (on Windows via winsound)
  - Mirrors the exact PL 1280x720 layout, 1024 ms scroll, JUDGE_Y=600,
    25/50/100/150 ms windows, 120 ms auto-miss, and hold-note sustain/release
  - Virtual Zybo SW0-SW3 switches, BTN0-BTN3 pushbuttons, and USB D/F/J/K keys

Usage:
    python tools/pc_simulator.py
    python tools/pc_simulator.py --sd-root build/sd_card
"""

from __future__ import annotations

import argparse
import binascii
import csv
import struct
import threading
import time
import tkinter as tk
from dataclasses import dataclass
from pathlib import Path

try:
    import miniaudio
    import numpy as np
except ImportError:
    miniaudio = None
    np = None

REPO_ROOT = Path(__file__).resolve().parent.parent
BSYN_HEADER = struct.Struct("<4sHHIBBHIIiI24sII")
BSYN_NOTE = struct.Struct("<IIBBHI")

# Exact PL timing constants (rtl/hit_detector.vhd, rtl/note_controller.vhd, rtl/graphics_renderer.vhd)
PERFECT_WINDOW_MS = 25
GREAT_WINDOW_MS = 50
GOOD_WINDOW_MS = 100
MISS_WINDOW_MS = 150
MISS_TAIL_MS = 120
TRAVEL_MS = 1024
AUDIO_RATE_HZ = 48_828

# Exact 1280x720 renderer geometry
SCREEN_W = 1280
SCREEN_H = 720
PLAYFIELD_X0 = 320
LANE_W = 160
JUDGE_Y = 600
NOTE_HALF_H = 12
NOTE_MARGIN_X = 14
HOLD_MARGIN_X = 44
HUD_X0 = 992
HUD_W = 256


@dataclass
class SimNote:
    start_ms: int
    end_ms: int
    lane: int
    is_hold: bool
    note_id: int
    holding: bool = False


@dataclass
class SongEntry:
    song_id: str
    title: str
    artist: str
    difficulty: str
    duration_ms: int
    chart_path: Path
    audio_path: Path | None


def resolve_sd_path(sd_root: Path, raw: str) -> Path | None:
    raw = raw.strip()
    if not raw:
        return None
    if raw.startswith("0:/"):
        rel = raw[3:]
    elif raw.startswith("0:"):
        rel = raw[2:].lstrip("/")
    else:
        rel = f"BEATSYNC/{raw.lstrip('/')}"
    return sd_root / Path(rel)


def load_manifest(sd_root: Path) -> list[SongEntry]:
    manifest = sd_root / "BEATSYNC" / "library" / "manifest.csv"
    songs: list[SongEntry] = []
    if manifest.is_file():
        text = manifest.read_text(encoding="utf-8-sig")
        for row in csv.reader(
            line for line in text.splitlines() if line.strip() and not line.strip().startswith("#")
        ):
            if not row or row[0].strip().lower() == "id" or len(row) < 7:
                continue
            chart_p = resolve_sd_path(sd_root, row[5])
            audio_p = resolve_sd_path(sd_root, row[6])
            if chart_p is None:
                continue
            songs.append(
                SongEntry(
                    song_id=row[0].strip(),
                    title=row[1].strip()[:32],
                    artist=row[2].strip()[:32],
                    difficulty=row[3].strip()[:16],
                    duration_ms=int(row[4].strip()),
                    chart_path=chart_p,
                    audio_path=audio_p if (audio_p and audio_p.is_file()) else None,
                )
            )
    if not songs:
        # Fallback to repository assets if build/sd_card hasn't been staged yet
        demo = REPO_ROOT / "assets" / "charts" / "demo_4k.bsyn"
        if demo.is_file():
            songs.append(SongEntry("demo_001", "DEMO 4K", "BEAT//SYNC", "TUTORIAL", 8000, demo, None))
        teb = REPO_ROOT / "assets" / "charts" / "tout_est_bien_easy.bsyn"
        teb_pcm = REPO_ROOT / "assets" / "songs" / "tout_est_bien_easy.pcm"
        if teb.is_file():
            songs.append(
                SongEntry(
                    "song_002",
                    "TOUT EST BIEN",
                    "SAMPLE TRACK",
                    "EASY",
                    137472,
                    teb,
                    teb_pcm if teb_pcm.is_file() else None,
                )
            )
    return songs


def load_bsyn(path: Path) -> tuple[list[SimNote], int]:
    raw = path.read_bytes()
    if len(raw) < BSYN_HEADER.size:
        raise ValueError("BSYN file smaller than 64-byte header")
    (
        magic,
        ver,
        hdr_bytes,
        _flags,
        keys,
        rec_bytes,
        _r0,
        note_count,
        duration_ms,
        _lead_in,
        _rate,
        _audio_name,
        crc32,
        _r1,
    ) = BSYN_HEADER.unpack_from(raw, 0)
    if magic != b"BSYN" or ver != 1 or hdr_bytes != 64 or rec_bytes != 16 or keys != 4:
        raise ValueError("Invalid BSYN v1 header")
    records = raw[64:]
    if len(records) != note_count * 16:
        raise ValueError("BSYN payload size mismatch")
    if (binascii.crc32(records) & 0xFFFFFFFF) != crc32:
        raise ValueError("BSYN CRC-32 mismatch")

    notes: list[SimNote] = []
    for i in range(note_count):
        start_ms, end_ms, lane, kind, _nflags, note_id = BSYN_NOTE.unpack_from(records, i * 16)
        is_hold = (kind == 1) and (end_ms > start_ms)
        notes.append(SimNote(start_ms, end_ms, lane, is_hold, note_id))
    return notes, duration_ms


class SimAudioEngine:
    """Real-time 48,828 Hz stereo PCM + FPGA-style hitsound mixer using miniaudio."""

    # Exact chime table matching rtl/audio_codec_tx.vhd (smooth pure-sine + attack/exp-decay)
    CHIME_PARAMS = {
        "PERFECT": (784.0, 2000),
        "GREAT": (587.33, 1700),
        "GOOD": (440.0, 1400),
        "MISS": (164.81, 1000),
    }
    TONE_SAMPLES = 3072
    ATTACK_SAMPLES = 64
    DECAY_TAU = 512.0  # matches shift_right(env_q, 9) (~10.5 ms @ 48.8 kHz)

    def __init__(self) -> None:
        self._lock = threading.Lock()
        self._device = None
        self._pcm = None
        self._cursor = 0
        self._playing_song = False
        self._tone_rem = 0
        self._tone_phase = 0.0
        self._tone_inc = 0.0
        self._tone_amp = 0
        self.available = (miniaudio is not None) and (np is not None)

        if self.available:
            try:
                self._device = miniaudio.PlaybackDevice(
                    output_format=miniaudio.SampleFormat.SIGNED16,
                    nchannels=2,
                    sample_rate=AUDIO_RATE_HZ,
                    buffersize_msec=30,
                )
                gen = self._stream_generator()
                next(gen)
                self._device.start(gen)
            except Exception as exc:
                print(f"[SimAudioEngine] audio init warning: {exc}")
                self._device = None
                self.available = False

    def _stream_generator(self):
        required = yield b""
        while True:
            with self._lock:
                if self._playing_song and self._pcm is not None and self._cursor < len(self._pcm):
                    end = min(len(self._pcm), self._cursor + required)
                    chunk = self._pcm[self._cursor : end]
                    self._cursor = end
                    if len(chunk) < required:
                        out = np.zeros((required, 2), dtype=np.int32)
                        out[: len(chunk)] = chunk
                    else:
                        out = chunk.astype(np.int32)
                else:
                    out = np.zeros((required, 2), dtype=np.int32)

                if self._tone_rem > 0:
                    n = min(required, self._tone_rem)
                    idx = np.arange(n, dtype=np.float64)
                    phases = self._tone_phase + idx * self._tone_inc
                    self._tone_phase = float((self._tone_phase + n * self._tone_inc) % 1.0)
                    elapsed = (self.TONE_SAMPLES - self._tone_rem) + idx
                    self._tone_rem -= n
                    # Smooth click-free linear attack + exponential decay matching rtl/audio_codec_tx.vhd
                    env = np.where(
                        elapsed < self.ATTACK_SAMPLES,
                        self._tone_amp * ((elapsed + 1.0) / float(self.ATTACK_SAMPLES)),
                        self._tone_amp * np.exp(-(elapsed - self.ATTACK_SAMPLES) / self.DECAY_TAU),
                    )
                    wave_sin = np.round(env * np.sin(2.0 * np.pi * phases)).astype(np.int32)
                    out[:n, 0] += wave_sin
                    out[:n, 1] += wave_sin

            clipped = np.clip(out, -32768, 32767).astype("<i2")
            required = yield clipped.tobytes()

    def start_song(self, pcm_path: Path | None) -> None:
        pcm_arr = None
        if pcm_path is not None and pcm_path.is_file() and np is not None:
            raw = pcm_path.read_bytes()
            n_frames = len(raw) // 4
            if n_frames > 0:
                pcm_arr = np.frombuffer(raw[: n_frames * 4], dtype="<i2").reshape(n_frames, 2).copy()
        with self._lock:
            self._pcm = pcm_arr
            self._cursor = 0
            self._playing_song = pcm_arr is not None

    def stop_song(self) -> None:
        with self._lock:
            self._playing_song = False
            self._cursor = 0
            self._pcm = None

    def trigger_chime(self, grade: str) -> None:
        params = self.CHIME_PARAMS.get(grade)
        if params is None:
            return
        freq, amp = params
        with self._lock:
            self._tone_rem = self.TONE_SAMPLES
            self._tone_phase = 0.0
            self._tone_inc = freq / float(AUDIO_RATE_HZ)
            self._tone_amp = amp

    def close(self) -> None:
        self.stop_song()
        if self._device is not None:
            try:
                self._device.close()
            except Exception:
                pass
            self._device = None


class BeatSyncSimulator:
    def __init__(self, root: tk.Tk, sd_root: Path, scale: float) -> None:
        self.root = root
        self.sd_root = sd_root
        self.scale = scale
        self.songs = load_manifest(sd_root)

        self.root.title("BEAT//SYNC — Standalone Console PC Simulator (No FPGA Required)")
        self.root.configure(bg="#060B16")
        self.root.resizable(False, False)

        self.cw = int(SCREEN_W * scale)
        self.ch = int(SCREEN_H * scale)
        self.canvas = tk.Canvas(
            root, width=self.cw, height=self.ch, bg="#08101E", highlightthickness=0
        )
        self.canvas.pack(padx=6, pady=(6, 2))

        # Virtual Zybo Z7-10 hardware control strip (SW0..SW3, BTN0..BTN3, USB KBD toggle)
        ctrl = tk.Frame(root, bg="#0D1628", pady=6, padx=10)
        ctrl.pack(fill="x", padx=6, pady=(2, 6))

        self.sw_vars = [tk.IntVar(value=0) for _ in range(4)]
        tk.Label(ctrl, text="Zybo SW0-3:", fg="#94A3B8", bg="#0D1628", font=("Consolas", 10, "bold")).pack(side="left", padx=(0, 6))
        for i in range(4):
            cb = tk.Checkbutton(
                ctrl,
                text=f"SW{i}",
                variable=self.sw_vars[i],
                command=self.on_switch_change,
                fg="#E2E8F0",
                bg="#1E293B",
                selectcolor="#0284C7",
                activebackground="#334155",
                indicatoron=False,
                width=5,
                font=("Consolas", 9, "bold"),
            )
            cb.pack(side="left", padx=2)

        tk.Label(ctrl, text="   Zybo BTN0-3:", fg="#94A3B8", bg="#0D1628", font=("Consolas", 10, "bold")).pack(side="left", padx=(10, 6))
        for i, lbl in enumerate(["BTN0 (Play/L0)", "BTN1 (Back/L1)", "BTN2 (L2)", "BTN3 (L3)"]):
            btn = tk.Button(
                ctrl,
                text=lbl,
                bg="#1E293B",
                fg="#F8FAFC",
                activebackground="#38BDF8",
                font=("Consolas", 9, "bold"),
                relief="raised",
            )
            btn.bind("<ButtonPress-1>", lambda _e, lane=i: self.on_hw_btn_press(lane))
            btn.bind("<ButtonRelease-1>", lambda _e, lane=i: self.on_hw_btn_release(lane))
            btn.pack(side="left", padx=2)

        self.usb_connected = tk.BooleanVar(value=True)
        tk.Checkbutton(
            ctrl,
            text="USB KBD (D/F/J/K)",
            variable=self.usb_connected,
            fg="#4ADE80",
            bg="#1E293B",
            selectcolor="#15803D",
            indicatoron=False,
            padx=8,
            font=("Consolas", 9, "bold"),
        ).pack(side="right", padx=4)

        # Console state
        self.app_state = "MENU"  # MENU, PLAYING, RESULTS
        self.selected_idx = 0
        self.error_msg = ""
        self.lane_keys = {"d": 0, "f": 1, "j": 2, "k": 3}
        self.kbd_lanes = [False] * 4
        self.btn_lanes = [False] * 4
        self.lane_level = [False] * 4

        # Gameplay engine state (mirrors PL RTL)
        self.chart_notes: list[SimNote] = []
        self.chart_idx = 0
        self.lane_queues: list[list[SimNote]] = [[] for _ in range(4)]
        self.song_start_perf = 0.0
        self.song_time_ms = 0
        self.score = 0
        self.combo = 0
        self.max_combo = 0
        self.last_judgment = "NONE"
        self.judg_counts = {"PERFECT": 0, "GREAT": 0, "GOOD": 0, "MISS": 0}
        self.audio = SimAudioEngine()

        self.root.bind("<KeyPress>", self.on_key_press)
        self.root.bind("<KeyRelease>", self.on_key_release)
        self.root.protocol("WM_DELETE_WINDOW", self.on_close)

        self.tick()

    def sx(self, x: float) -> float:
        return x * self.scale

    def sy(self, y: float) -> float:
        return y * self.scale

    def stop_audio(self) -> None:
        self.audio.stop_song()

    def on_close(self) -> None:
        self.audio.close()
        self.root.destroy()

    def on_switch_change(self) -> None:
        val = sum((self.sw_vars[i].get() & 1) << i for i in range(4))
        if self.songs:
            self.selected_idx = min(val, len(self.songs) - 1)

    def on_hw_btn_press(self, lane: int) -> None:
        self.btn_lanes[lane] = True
        if self.app_state == "MENU":
            if lane == 0 and self.songs:
                self.start_selected_song()
            elif lane == 1:
                self.songs = load_manifest(self.sd_root)
                self.error_msg = ""
        elif self.app_state == "RESULTS":
            if lane in (0, 1):
                self.return_to_menu()
        else:
            self.update_merged_lanes()

    def on_hw_btn_release(self, lane: int) -> None:
        self.btn_lanes[lane] = False
        if self.app_state == "PLAYING":
            self.update_merged_lanes()

    def on_key_press(self, event: tk.Event) -> None:
        k = event.keysym.lower()
        if not self.usb_connected.get():
            return

        if self.app_state == "MENU":
            if k in ("return", "space") and self.songs:
                self.start_selected_song()
            elif k in ("right", "down") and self.songs:
                self.selected_idx = (self.selected_idx + 1) % len(self.songs)
            elif k in ("left", "up") and self.songs:
                self.selected_idx = (self.selected_idx - 1) % len(self.songs)
            elif k == "escape":
                self.songs = load_manifest(self.sd_root)
                self.error_msg = ""
            return

        if self.app_state == "RESULTS":
            if k in ("return", "space", "escape"):
                self.return_to_menu()
            return

        if self.app_state == "PLAYING":
            if k == "escape":
                self.return_to_menu()
                return
            if k in self.lane_keys:
                lane = self.lane_keys[k]
                if not self.kbd_lanes[lane]:  # ignore OS key-repeat!
                    self.kbd_lanes[lane] = True
                    self.update_merged_lanes()

    def on_key_release(self, event: tk.Event) -> None:
        k = event.keysym.lower()
        if k in self.lane_keys:
            lane = self.lane_keys[k]
            if self.kbd_lanes[lane]:
                self.kbd_lanes[lane] = False
                if self.app_state == "PLAYING":
                    self.update_merged_lanes()

    def update_merged_lanes(self) -> None:
        # Exact PL OR-merge + edge detection (rtl/beat_sync_core.vhd)
        now_ms = int((time.perf_counter() - self.song_start_perf) * 1000.0)
        self.song_time_ms = max(0, now_ms)
        for lane in range(4):
            new_lvl = self.btn_lanes[lane] or (self.usb_connected.get() and self.kbd_lanes[lane])
            old_lvl = self.lane_level[lane]
            self.lane_level[lane] = new_lvl
            if new_lvl and not old_lvl:
                self.judge_press(lane)
            elif (not new_lvl) and old_lvl:
                self.judge_release(lane)

    def apply_judgment(self, grade: str) -> None:
        self.last_judgment = grade
        self.judg_counts[grade] += 1
        self.audio.trigger_chime(grade)
        pts = {"PERFECT": 300, "GREAT": 200, "GOOD": 100, "MISS": 0}[grade]
        if grade == "MISS":
            self.combo = 0
        else:
            self.score += pts + self.combo
            self.combo = min(65535, self.combo + 1)
            if self.combo > self.max_combo:
                self.max_combo = self.combo

    def judge_press(self, lane: int) -> None:
        q = self.lane_queues[lane]
        if not q:
            return
        front = q[0]
        if front.holding:
            return
        diff = abs(self.song_time_ms - front.start_ms)
        if diff <= PERFECT_WINDOW_MS:
            grade = "PERFECT"
        elif diff <= GREAT_WINDOW_MS:
            grade = "GREAT"
        elif diff <= GOOD_WINDOW_MS:
            grade = "GOOD"
        elif diff <= MISS_WINDOW_MS:
            grade = "MISS"
        else:
            return

        self.apply_judgment(grade)
        if front.is_hold and grade != "MISS":
            front.holding = True
        else:
            q.pop(0)

    def judge_release(self, lane: int) -> None:
        q = self.lane_queues[lane]
        if not q or not q[0].holding:
            return
        front = q[0]
        diff = abs(self.song_time_ms - front.end_ms)
        if diff <= PERFECT_WINDOW_MS:
            grade = "PERFECT"
        elif diff <= GREAT_WINDOW_MS:
            grade = "GREAT"
        elif diff <= GOOD_WINDOW_MS:
            grade = "GOOD"
        else:
            grade = "MISS"  # Released too early or too late!

        self.apply_judgment(grade)
        q.pop(0)

    def start_selected_song(self) -> None:
        song = self.songs[self.selected_idx]
        self.stop_audio()
        try:
            notes, _dur = load_bsyn(song.chart_path)
        except Exception as exc:
            self.error_msg = f"BAD CHART: {exc}"
            return

        self.error_msg = ""
        self.chart_notes = notes
        self.chart_idx = 0
        self.lane_queues = [[] for _ in range(4)]
        self.score = 0
        self.combo = 0
        self.max_combo = 0
        self.last_judgment = "NONE"
        self.judg_counts = {"PERFECT": 0, "GREAT": 0, "GOOD": 0, "MISS": 0}
        self.lane_level = [False] * 4
        self.kbd_lanes = [False] * 4

        if song.audio_path:
            try:
                self.audio.start_song(song.audio_path)
            except Exception as exc:
                self.error_msg = f"AUDIO ERR: {exc}"

        self.song_start_perf = time.perf_counter()
        self.song_time_ms = 0
        self.app_state = "PLAYING"

    def return_to_menu(self) -> None:
        self.stop_audio()
        self.app_state = "MENU"
        self.lane_level = [False] * 4
        self.kbd_lanes = [False] * 4

    def step_gameplay(self) -> None:
        self.song_time_ms = int((time.perf_counter() - self.song_start_perf) * 1000.0)

        # Schedule notes within 1024 ms lookahead into 4x8 lane rings
        while self.chart_idx < len(self.chart_notes):
            n = self.chart_notes[self.chart_idx]
            if self.song_time_ms + TRAVEL_MS < n.start_ms:
                break
            if len(self.lane_queues[n.lane]) >= 8:
                break
            self.lane_queues[n.lane].append(n)
            self.chart_idx += 1

        # Auto-expire unhit heads or over-held tails past +120 ms
        for lane in range(4):
            q = self.lane_queues[lane]
            if q:
                front = q[0]
                limit = (front.end_ms if front.holding else front.start_ms) + MISS_TAIL_MS
                if self.song_time_ms > limit:
                    self.apply_judgment("MISS")
                    q.pop(0)

        if self.chart_idx >= len(self.chart_notes) and all(not q for q in self.lane_queues):
            self.stop_audio()
            self.app_state = "RESULTS"

    def draw_menu(self) -> None:
        c = self.canvas
        c.delete("all")
        c.create_rectangle(0, 0, self.cw, self.ch, fill="#08101E", outline="")

        # Title
        c.create_text(
            self.sx(640), self.sy(84), text="BEAT//SYNC", fill="#38BDF8",
            font=("Consolas", int(40 * self.scale), "bold"),
        )

        # Status strip
        c.create_rectangle(self.sx(128), self.sy(132), self.sx(1152), self.sy(180), fill="#111B2E", outline="")
        if self.error_msg:
            c.create_rectangle(self.sx(128), self.sy(132), self.sx(1152), self.sy(136), fill="#EF4444", outline="")
            c.create_text(
                self.sx(160), self.sy(158), anchor="w", text=f"ERR: {self.error_msg}",
                fill="#EF4444", font=("Consolas", int(18 * self.scale), "bold"),
            )
        else:
            c.create_rectangle(self.sx(128), self.sy(132), self.sx(1152), self.sy(136), fill="#38BDF8", outline="")
            c.create_text(
                self.sx(160), self.sy(158), anchor="w", text="SELECT LEVEL (SW0-SW3 OR ARROW KEYS)",
                fill="#38BDF8", font=("Consolas", int(18 * self.scale), "bold"),
            )

        # Main Song Card
        c.create_rectangle(self.sx(128), self.sy(200), self.sx(1152), self.sy(536), fill="#111B2E", outline="")
        c.create_rectangle(self.sx(128), self.sy(200), self.sx(1152), self.sy(204), fill="#A855F7", outline="")

        if self.songs:
            song = self.songs[self.selected_idx]
            total_s = (song.duration_ms + 500) // 1000
            mm, ss = divmod(total_s, 60)
            c.create_text(
                self.sx(160), self.sy(238), anchor="w",
                text=f"LVL {self.selected_idx + 1:02d}/{len(self.songs):02d}      TIME {mm:02d}:{ss:02d}",
                fill="#C084FC", font=("Consolas", int(20 * self.scale), "bold"),
            )
            c.create_text(
                self.sx(160), self.sy(294), anchor="w", text=song.title.upper(),
                fill="#F8FAFC", font=("Consolas", int(24 * self.scale), "bold"),
            )
            c.create_text(
                self.sx(160), self.sy(350), anchor="w", text=song.artist.upper(),
                fill="#7DD3FC", font=("Consolas", int(20 * self.scale), "bold"),
            )
            c.create_text(
                self.sx(160), self.sy(406), anchor="w",
                text=f"DIFF: {song.difficulty.upper()}   AUDIO: {'PCM' if song.audio_path else 'HITSOUND ONLY'}",
                fill="#FACC15", font=("Consolas", int(18 * self.scale), "bold"),
            )
        else:
            c.create_text(
                self.sx(160), self.sy(300), anchor="w", text="NO SONGS FOUND IN SD LIBRARY",
                fill="#EF4444", font=("Consolas", int(22 * self.scale), "bold"),
            )

        inp_txt = "INPUT: USB KBD (D F J K)" if self.usb_connected.get() else "INPUT: ONBOARD BTN0-3"
        inp_col = "#4ADE80" if self.usb_connected.get() else "#94A3B8"
        c.create_text(
            self.sx(160), self.sy(474), anchor="w", text=inp_txt,
            fill=inp_col, font=("Consolas", int(18 * self.scale), "bold"),
        )

        c.create_text(
            self.sx(640), self.sy(582), text="SW0-3 / ARROWS: SELECT    BTN0 / ENTER: PLAY    BTN1 / ESC: RESCAN",
            fill="#94A3B8", font=("Consolas", int(15 * self.scale), "bold"),
        )

    def draw_gameplay(self) -> None:
        c = self.canvas
        c.delete("all")
        c.create_rectangle(0, 0, self.cw, self.ch, fill="#08101E", outline="")

        # 4 Lanes (matches rtl/graphics_renderer.vhd exact colors)
        for lane in range(4):
            x0 = PLAYFIELD_X0 + lane * LANE_W
            x1 = x0 + LANE_W
            bg = "#0D1A2E" if (lane % 2 == 1) else "#0A1424"
            c.create_rectangle(self.sx(x0), 0, self.sx(x1), self.ch, fill=bg, outline="#283C58", width=2)

            # Receptor bar at JUDGE_Y
            bar_col = "#E0F8FF" if self.lane_level[lane] else "#1E2F48"
            c.create_rectangle(
                self.sx(x0 + 2), self.sy(JUDGE_Y - NOTE_HALF_H),
                self.sx(x1 - 2), self.sy(JUDGE_Y + NOTE_HALF_H),
                fill=bar_col, outline="",
            )
            if not self.lane_level[lane]:
                c.create_rectangle(
                    self.sx(x0 + 2), self.sy(JUDGE_Y - 2),
                    self.sx(x1 - 2), self.sy(JUDGE_Y + 2),
                    fill="#F0F4FF", outline="",
                )

            key_lbl = ["B0 / D", "B1 / F", "B2 / J", "B3 / K"][lane]
            lbl_col = "#38BDF8" if self.lane_level[lane] else "#475569"
            c.create_text(
                self.sx(x0 + LANE_W / 2), self.sy(652), text=key_lbl,
                fill=lbl_col, font=("Consolas", int(14 * self.scale), "bold"),
            )

            # Notes & hold bodies (including active-hold clamping at JUDGE_Y!)
            head_col = "#22D3EE" if lane in (0, 3) else "#F472B6"
            hold_col = "#0E7490" if lane in (0, 3) else "#9D174D"

            for n in self.lane_queues[lane]:
                if n.holding:
                    head_y = JUDGE_Y
                else:
                    head_y = JUDGE_Y - ((n.start_ms - self.song_time_ms) * JUDGE_Y) / TRAVEL_MS

                if n.is_hold and head_y > 0:
                    tail_y = JUDGE_Y - ((n.end_ms - self.song_time_ms) * JUDGE_Y) / TRAVEL_MS
                    tail_y = max(0, min(JUDGE_Y, tail_y))
                    bot_y = min(SCREEN_H - 1, head_y)
                    if bot_y >= tail_y:
                        c.create_rectangle(
                            self.sx(x0 + HOLD_MARGIN_X), self.sy(tail_y),
                            self.sx(x1 - HOLD_MARGIN_X), self.sy(bot_y),
                            fill=hold_col, outline="",
                        )

                if 0 <= head_y < SCREEN_H:
                    c.create_rectangle(
                        self.sx(x0 + NOTE_MARGIN_X), self.sy(head_y - NOTE_HALF_H),
                        self.sx(x1 - NOTE_MARGIN_X), self.sy(head_y + NOTE_HALF_H),
                        fill=head_col, outline="",
                    )

        # Right HUD Cards (STATUS, SCORE, COMBO, JUDGE)
        st_col = "#22C55E" if self.app_state == "PLAYING" else "#A855F7"
        self._draw_hud_card(48, 112, st_col, "STATUS", self.app_state, st_col)
        self._draw_hud_card(136, 248, "#A855F7", "SCORE", f"{self.score:07d}", "#F8FAFC")
        self._draw_hud_card(272, 432, "#38BDF8", "COMBO", f"{self.combo}", "#38BDF8", big=True)

        j_cols = {
            "PERFECT": "#38BDF8",
            "GREAT": "#4ADE80",
            "GOOD": "#FACC15",
            "MISS": "#EF4444",
            "NONE": "#475569",
        }
        j_txt = "---" if self.last_judgment == "NONE" else self.last_judgment
        self._draw_hud_card(456, 560, j_cols[self.last_judgment], "JUDGE", j_txt, j_cols[self.last_judgment])

        # Left diagnostics card (extra PC sim visibility: song time & judgment breakdown)
        c.create_rectangle(self.sx(32), self.sy(48), self.sx(288), self.sy(310), fill="#111B2E", outline="")
        c.create_rectangle(self.sx(32), self.sy(48), self.sx(288), self.sy(52), fill="#38BDF8", outline="")
        song = self.songs[self.selected_idx]
        info_lines = [
            f"SONG: {song.title[:18]}",
            f"TIME: {self.song_time_ms / 1000.0:6.2f} s",
            f"MAX COMBO: {self.max_combo}",
            "",
            f"PERFECT: {self.judg_counts['PERFECT']}",
            f"GREAT  : {self.judg_counts['GREAT']}",
            f"GOOD   : {self.judg_counts['GOOD']}",
            f"MISS   : {self.judg_counts['MISS']}",
            "",
            "ESC: BACK TO MENU" if self.app_state == "PLAYING" else "ENTER/BTN0: MENU",
        ]
        c.create_text(
            self.sx(48), self.sy(70), anchor="nw", text="\n".join(info_lines),
            fill="#CBD5E1", font=("Consolas", int(12 * self.scale), "bold"),
        )

    def _draw_hud_card(
        self, y0: int, y1: int, accent: str, label: str, val: str, val_col: str, big: bool = False
    ) -> None:
        c = self.canvas
        c.create_rectangle(self.sx(HUD_X0), self.sy(y0), self.sx(HUD_X0 + HUD_W), self.sy(y1), fill="#111B2E", outline="")
        c.create_rectangle(self.sx(HUD_X0), self.sy(y0), self.sx(HUD_X0 + HUD_W), self.sy(y0 + 4), fill=accent, outline="")
        c.create_text(
            self.sx(HUD_X0 + 16), self.sy(y0 + 18), anchor="w", text=label,
            fill="#94A3B8", font=("Consolas", int(11 * self.scale), "bold"),
        )
        size = int((36 if big else 22) * self.scale)
        c.create_text(
            self.sx(HUD_X0 + HUD_W / 2), self.sy((y0 + y1) / 2 + 8), text=val,
            fill=val_col, font=("Consolas", size, "bold"),
        )

    def tick(self) -> None:
        if self.app_state == "PLAYING":
            self.step_gameplay()
            self.draw_gameplay()
        elif self.app_state == "RESULTS":
            self.draw_gameplay()
        else:
            self.draw_menu()
        self.root.after(16, self.tick)  # ~60 FPS


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--sd-root",
        type=Path,
        default=REPO_ROOT / "build" / "sd_card",
        help="Path to staged FAT32 SD folder (default: build/sd_card)",
    )
    parser.add_argument(
        "--scale",
        type=float,
        default=0.85,
        help="Window scale relative to 1280x720 (default: 0.85 -> 1088x612)",
    )
    args = parser.parse_args()

    root = tk.Tk()
    BeatSyncSimulator(root, args.sd_root, args.scale)
    root.mainloop()


if __name__ == "__main__":
    main()
