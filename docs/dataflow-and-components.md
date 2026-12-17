# BEAT//SYNC — Dataflow, Input Handler & Component Reference

BEAT//SYNC is a 4-lane rhythm game running on a **Digilent Zybo Z7-10 (Zynq-7000 XC7Z010)**.  
The **ARM Processing System (PS)** handles offline-formatted chart loading, validation, and PCM audio streaming, while the **Programmable Logic (PL)** handles deterministic gameplay timing, debounced input, hit detection, scoring, 720p HDMI rendering, and SSM2603 I2S audio output.

---

## 1. Clock Domains & Synchronization

| Domain | Frequency | Source | Scope |
| --- | --- | --- | --- |
| **System / Gameplay (`clk_i`)** | 50 MHz | Zynq PS7 `FCLK_CLK0` | AXI4-Lite registers, Chart BRAM, FSM, `song_clock`, `chart_reader`, `input_controller`, `note_controller`, `hit_detector`, `score_controller`, entire audio subsystem |
| **Pixel (`pixel_clk_i`)** | 74.25 MHz | `clk_wiz_0` | `video_timing`, `graphics_renderer`, `rgb2dvi` (371.25 MHz serial TMDS generated internally) |
| **Audio I2S (derived from `clk_i`)** | MCLK 12.5 MHz / BCLK 3.125 MHz / LRCK 48.828 kHz | Synchronous dividers in `audio_i2s_tx` | SSM2603 DAC playback (no separate clock domain) |

**Clock-Domain Crossing (CDC):** `beat_sync_core` isolates the 50 MHz gameplay logic from the 74.25 MHz video pipeline with a **VSYNC-triggered 2-FF toggle request/ack snapshot bridge**:
1. On `vsync_i` rising edge (`pixel_clk_i`), the video side toggles `req_tog_pix`.
2. After 2-FF sync (`ASYNC_REG`) into `clk_i`, the gameplay side captures a coherent snapshot (`song_time_ms`, full 4×8 note pool, `button_level`, `game_state`, `last_judgment`, `score`, `combo`) and toggles `ack_tog_sys`.
3. After 2-FF sync back into `pixel_clk_i`, the renderer latches the snapshot and pulses `pix_frame_update` (1 cycle during VBLANK). Zero tearing and no multi-bit asynchronous paths (constrained in `hardware/constraints/beat_sync_cdc.xdc`).

---

## 2. End-to-End Dataflow

```mermaid
flowchart LR
  subgraph Host["Host PC (Offline Tools)"]
    OSU[".osu (4K mania)"] --> BSYN_CONV["bsyn_convert.py"] --> BSYN[".bsyn v1"]
    AUD[".ogg/.mp3/.wav"] --> AUD_CONV["audio_to_pcm.py"] --> PCM["48,828 Hz Stereo .pcm"]
  end

  subgraph PS["Zynq ARM PS (DDR3 / SD / Vitis C)"]
    STAGE["JTAG DDR3 / SD / Embedded"] --> LOADER["bsyn_loader.c<br/>(Validate + CRC-32)"]
    STAGE --> FEED["main.c Audio Loop<br/>(~1 ms FIFO refill)"]
  end

  subgraph PL_SYS["PL Gameplay & Audio (50 MHz clk_i)"]
    AXI["beat_sync_axi_regs<br/>(AXI4-Lite)"]
    BRAM["Chart BRAM<br/>(64 KiB TDP)"]
    FSM["game_fsm"]
    CLK["song_clock<br/>(48 kHz tick -> ms/us)"]
    CR["chart_reader<br/>(1024 ms lookahead)"]
    INP["input_controller<br/>(2-FF sync + 5 ms debounce)"]
    NC["note_controller<br/>(4x8 lane ring pools)"]
    HD["hit_detector<br/>(4-lane chord eval)"]
    SC["score_controller<br/>(Score / Combo)"]
    AFIFO["audio_pcm_fifo<br/>(1024 stereo samples)"]
    ACODEC["audio_codec_tx<br/>(Mix + Chime + I2C + I2S)"]
  end

  subgraph PL_VID["PL Video (74.25 MHz pixel_clk_i)"]
    VTIM["video_timing<br/>(1280x720@60)"]
    CDC["VSYNC Snapshot<br/>CDC Bridge"]
    GFX["graphics_renderer<br/>(VBLANK prep + Pixel/HUD)"]
    DVI["rgb2dvi<br/>(TMDS HDMI)"]
  end

  BSYN --> STAGE
  PCM --> STAGE
  LOADER -- "Port A (16B records)" --> BRAM
  LOADER -- "CONTROL / CHART_COUNT" --> AXI
  FEED -- "AUDIO_FIFO_DATA" --> AXI

  AXI --> FSM
  FSM --> CLK
  CLK --> CR
  CLK --> NC
  CLK --> HD
  BRAM -- "Port B (32-bit words)" --> CR
  CR -- "Valid/Ready note stream" --> NC
  BTN["Zybo BTN0..BTN3"] --> INP
  INP -- "press_o (gated by PLAYING)" --> HD
  NC -- "Front note per lane" --> HD
  HD -- "hit_valid" --> NC
  HD -- "hit judgments" --> SC
  NC -- "miss_valid (>120 ms)" --> SC
  SC -- "Score / Combo" --> AXI

  AXI -- "PCM wr_en / wdata" --> AFIFO --> ACODEC --> HPH["SSM2603 3.5 mm HPH OUT"]
  HD -. "judgment chime" .-> ACODEC
  NC -. "miss chime" .-> ACODEC

  NC -- "4x8 pool" --> CDC
  INP -- "button_level" --> CDC
  SC --> CDC
  CLK --> CDC
  FSM --> CDC
  VTIM -- "x, y, hsync, vsync, active" --> GFX
  VTIM -- "vsync" --> CDC
  CDC --> GFX --> DVI --> HDMI["HDMI TX Out"]
```

### Flow Summary

1. **Chart & Audio Prep (Host → PS):**
   - `tools/bsyn_convert.py` converts 4-key osu!mania `.osu` beatmaps into tightly packed **BSYN v1** binaries (64-byte header + CRC-32 + sorted 16-byte note records).
   - `tools/audio_to_pcm.py` resamples song audio to **48,828 Hz** 16-bit interleaved stereo PCM (`[15:0]=L`, `[31:16]=R`) at `0.75×` gain (leaving headroom for hitsounds).
   - `scripts/run_song_jtag.tcl` stages `.bsyn` and `.pcm` directly into Zybo DDR3 (`0x0FF10000` / `0x10000000`) with magic header `"BSAU"` at `0x0FF00000` (fallback priority in `main.c`: JTAG DDR3 → SD `0:/song.bsyn` → compiled `demo_chart_data.h`).
2. **Chart Commit (PS → PL):**
   - `bsyn_loader.c` verifies header, exact size, CRC-32, lane range, and sort order.
   - Issues `STOP | LOAD_BEGIN` → copies 16-byte note records into **64 KiB True Dual-Port Chart BRAM** (max 4,096 notes) → writes `CHART_COUNT` → issues `LOAD_COMMIT` → polls `STATUS.CHART_READY`.
   - `main.c` waits for SSM2603 I2C init, prefills 512 stereo samples into the PL audio FIFO, then asserts `CONTROL.START`.
3. **Real-Time Gameplay Loop (50 MHz PL):**
   - `song_clock` advances on a 48 kHz Bresenham tick (`USE_INTERNAL_TICK = true`), producing drift-free `time_us` and `time_ms`.
   - `chart_reader` fetches 4×32-bit words per note from BRAM Port B and dispatches each note once `song_time_ms + 1024 ms >= note.start_ms`.
   - `note_controller` buffers up to **8 active notes per lane** (32 total) in per-lane ring queues. Each lane's head is always its earliest unconsumed note.
   - `hit_detector` evaluates all 4 lanes in parallel on every button press; hits pop the head note, while notes unhit past `start_ms + 120 ms` are auto-popped by `note_controller` as `J_MISS`.
   - Combined hit/miss events are registered (1-cycle pipeline register to close timing) and accumulated by `score_controller`, which updates live score, combo, max combo, and `last_judgment_r`.
   - When `chart_done = '1'` and all 4 lane rings are empty (`pool_all_empty = '1'`), `game_fsm` transitions to `STATE_RESULTS` (where `main.c` waits 3 s and auto-replays).
4. **Video Output (74.25 MHz PL):**
   - On VSYNC, `graphics_renderer` runs a 33-cycle 2-stage pipeline during VBLANK to precompute screen `Y` positions for all 32 pooled notes and a 24-cycle Double-Dabble BCD conversion for the 7-digit score and 4-digit combo.
   - During active video (`1280×720`), pixel generation uses only fast comparisons and a 5×7 bitmap font ROM, packing pixels as **RBG** for Digilent `rgb2dvi`.
5. **Audio Output (50 MHz PL):**
   - While in `STATE_PLAYING`, `main.c` polls `AUDIO_FIFO_STATUS` every ~1 ms and tops up `audio_pcm_fifo` to 896 / 1,024 samples (~21 ms capacity).
   - At 48.828 kHz (`sample_tick`), `audio_codec_tx` pops one stereo sample, saturating-adds a 50 ms square-wave judgment chime with 3-step decay, and shifts it out via `audio_i2s_tx` to the SSM2603 headphone DAC.

---

## 3. Input Handler Deep Dive (`rtl/input_controller.vhd`)

### Hardware Mapping
Defined in `hardware/constraints/zybo_z7_10_buttons.xdc` and `hardware/constraints/zybo_z7_10_switches.xdc` (`LVCMOS33`, active-high pushbuttons & slide switches), plus USB HID keyboard (`KBD_LANES[3:0]` @ `0x28`):

| Signal | Hardware Control / Key | FPGA Pin / Source | Function |
| --- | --- | --- | --- |
| `button_i[0]` | `BTN0` (or USB `D`) | `K18` / `KBD_LANES[0]` | Lane 0 (Leftmost, `B0`) / Menu Confirm (`BTN0`) |
| `button_i[1]` | `BTN1` (or USB `F`) | `P16` / `KBD_LANES[1]` | Lane 1 (`B1`) / Menu Back & Rescan (`BTN1`) |
| `button_i[2]` | `BTN2` (or USB `J`) | `K19` / `KBD_LANES[2]` | Lane 2 (`B2`) |
| `button_i[3]` | `BTN3` (or USB `K`) | `Y16` / `KBD_LANES[3]` | Lane 3 (Rightmost, `B3`) |
| `sw_i[3:0]` | `SW0..SW3` | `G15, P15, W13, T16` | 4-bit binary level selection (`0..15`) read via `HW_INPUTS[7:4]` |

### Internal 3-Stage Pipeline (per lane, 50 MHz `clk_i`)

```text
button_i[3:0] (async)
   │
   ▼
[Stage 1: 2-FF Synchronizer]    sync_ff1 -> sync_ff2  (eliminates metastability)
   │
   ▼
[Stage 2: Debounce Filter]      Per-lane counter: must differ from `stable` for
   │                            DEBOUNCE_CYCLES = (50 MHz / 1000) * 5 ms = 250,000 cycles
   │                            (any bounce resets count[lane] to 0)
   ▼
stable[3:0] ───────────────────► button_level_o  (sustained state -> HUD/lane glow)
   │
   ├─► stable_d (1-clk delay)
   │
   ▼
[Stage 3: Edge Detector]        press_o   = stable AND (NOT stable_d)     (1-cycle pulse)
                                release_o = (NOT stable) AND stable_d     (1-cycle pulse)
```

### Key Behaviors & Downstream Wiring
- **Total input latency:** `2 clocks` (synchronizer) + `5 ms` (debounce) = **5.00 ms** deterministic latency—well within the `±25 ms` PERFECT window.
- **Play-state gating (`beat_sync_core.vhd`):** `active_press <= button_press when is_playing = '1' else (others => '0')` and `active_release <= (button_release or (front_holding and not button_level)) when is_playing = '1' else (others => '0')`. Presses/releases in `MENU`, `READY`, `PAUSED`, or `RESULTS` cannot trigger false hits or alter score, while `button_level_o` still illuminates the lane receptor (`JUDGE_Y` bar and `B0..B3` labels) for live hardware feedback.
- **Chord support:** All 4 lanes run independent debounce counters and edge detectors, and `hit_detector` evaluates all 4 bits of `active_press` / `active_release` simultaneously in one cycle—chords (including mixed tap + hold presses/releases) never drop or serialize inputs.
- **Hit window matching (`hit_detector.vhd`):**
  - **Tap notes & hold heads (`holding_i(lane) = '0'`):** When `active_press(lane) = '1'` and `front_valid(lane) = '1'`, computes `diff = |song_time_ms - note_start_ms|`:
    - `≤ 25 ms` → **PERFECT** (+300 + combo)
    - `≤ 50 ms` → **GREAT** (+200 + combo)
    - `≤ 100 ms` → **GOOD** (+100 + combo)
    - `≤ 150 ms` → **MISS** (combo reset to 0, consumes note immediately)
    - `> 150 ms` → **Ignored** (stray early press does not consume an upcoming note)
  - **Hold sustain & tail release (`holding_i(lane) = '1'`):** A `PERFECT`/`GREAT`/`GOOD` press on a hold head (`kind = 1`, `end_ms > start_ms`) keeps the note active in `note_controller` with `lane_holding(lane) = '1'` (and anchors its rendered head at `JUDGE_Y` while the tail shrinks). When `active_release(lane) = '1'`, `hit_detector` computes `diff = |song_time_ms - note_end_ms|`:
    - `≤ 25 ms` → **PERFECT**, `≤ 50 ms` → **GREAT**, `≤ 100 ms` → **GOOD**
    - `> 100 ms` (released too early or too late) → **MISS** (drops the hold immediately and resets combo)
    - Never released past `end_ms + 120 ms` → auto-expired by `note_controller` as **MISS**.

---

## 4. Component Reference

### A. PL Core, Bus & State Control (`rtl/`)

| Component | File | Responsibility |
| --- | --- | --- |
| **Package** | `rtl/beat_sync_pkg.vhd` | Shared constants (`NUM_LANES=4`, `NOTES_PER_LANE=8`, `MAX_CHART_NOTES=4096`), FSM state codes, `judgment_t` enum, note pool array types, and judgment packing/summary helpers. |
| **BD Wrapper** | `rtl/beat_sync_bd_wrapper.v` | Verilog-2001 Vivado IP Integrator wrapper exposing standard `S_AXI` (AXI4-Lite) and `BRAM_CHART` (byte-addressed Port B) interfaces; instantiates `beat_sync_core` + `audio_codec_tx`. |
| **Top PL Core** | `rtl/beat_sync_core.vhd` | Connects all gameplay modules, optional 48 kHz internal tick generator, hit/miss merger + 1-cycle timing register, VSYNC CDC snapshot bridge, and `graphics_renderer`. |
| **AXI4-Lite Regs** | `rtl/beat_sync_axi_regs.vhd` | PS↔PL control/status slave (`0x00..0x24`): generates 1-cycle control pulses, validates `CHART_COUNT <= 4096`, latches atomic 64-bit `SONG_TIME` snapshot on LO read, and forwards PCM FIFO writes. |
| **Game FSM** | `rtl/game_fsm.vhd` | 5-state machine: `MENU (000)` → `READY (001)` (on `LOAD_COMMIT`) → `PLAYING (010)` (on `START`) ↔ `PAUSED (011)` → `RESULTS (100)` (on `song_done`). `LOAD_BEGIN` resets to `MENU`; `STOP` returns to `READY`/`MENU`. |

### B. PL Gameplay Engine (`rtl/`)

| Component | File | Responsibility |
| --- | --- | --- |
| **Song Clock** | `rtl/song_clock.vhd` | Advances on `audio_sample_tick` (48 kHz) when running; uses integer remainder accumulation (`1,000,000 / 48,000`) to output exact `sample_count_o`, 64-bit `time_us_o`, and 32-bit `time_ms_o` with no hardware divider. |
| **Chart Reader** | `rtl/chart_reader.vhd` | 5-state FSM (`CR_IDLE` → `CR_WAIT_BRAM` → `CR_CAPTURE` → `CR_WAIT_WINDOW` → `CR_DONE`) reading 4×32-bit words per 16-byte BSYN note from BRAM Port B and emitting notes when `song_time_ms + 1024 ms >= start_ms`. |
| **Input Controller** | `rtl/input_controller.vhd` | 2-FF metastability synchronizer, 5 ms per-lane debounce filter, and rising/falling edge detector for `BTN0..BTN3`. |
| **Note Controller** | `rtl/note_controller.vhd` | Maintains 4 independent 8-slot circular queues (32 simultaneous active notes). Exposes the head of each lane and active-hold state (`active_holding_o` / `pool_holding_o`) to `hit_detector` and `graphics_renderer`, holds active hold notes until tail release, pops completed/missed notes, and auto-expires unhit heads past `start_ms + 120 ms` or over-held tails past `end_ms + 120 ms` (`miss_valid_o`). |
| **Hit Detector** | `rtl/hit_detector.vhd` | Purely combinational 4-lane timing judge evaluating `|song_time_ms - front_start_ms|` on press (taps & hold heads) and `|song_time_ms - front_end_ms|` on release (actively held notes) against `25 / 50 / 100 / 150 ms` windows simultaneously across all lanes. |
| **Score Controller** | `rtl/score_controller.vhd` | Processes all valid lane judgments per clock in deterministic lane order (`0..3`): adds `base_pts (300/200/100) + current_combo`, increments `combo` (saturating at 65,535), tracks `max_combo`, and resets `combo` to 0 on `J_MISS`. |

### C. PL Video Pipeline (`rtl/`, `hardware/`)

| Component | File | Responsibility |
| --- | --- | --- |
| **Video Timing** | `hardware/video/video_timing.vhd` | Generates 720p60 CEA-861 raster timing (`1650×750` total, `1280×720` active, HSYNC `1390..1430`, VSYNC `725..730`) on `pixel_clk_i`. |
| **Graphics Renderer** | `rtl/graphics_renderer.vhd` | Two-stage renderer: **(A) VBLANK prep** computes Y-coords for all 32 pooled notes (`TRAVEL_MS = 1024 ms`, `JUDGE_Y = 600`) and Double-Dabble BCD for score/combo; **(B) Active video** draws 4 lanes (`x = 320..959`), hold bodies, note heads, judgment bar, `B0..B3` indicators, and 4 HUD cards (`STATUS`, `SCORE`, `COMBO`, `JUDGE`) using a 5×7 font ROM, outputting RBG-packed 24-bit video with 1-cycle aligned syncs. |
| **RGB2DVI** | `hardware/ip/rgb2dvi/` | Vendored Digilent TMDS encoder (`rgb2dvi_bd_wrap.vhd`, `TMDS_Encoder.vhd`, `OutputSERDES.vhd`, `ClockGen.vhd`) converting 24-bit parallel video + syncs into differential HDMI `TMDS_Clk` and `TMDS_Data[2:0]`. |
| **Heartbeat LED** | `hardware/video/fclk_heartbeat.vhd` | 26-bit counter toggling a board LED from `FCLK_CLK0` as a live clock indicator. |

### D. PL Audio Pipeline (`rtl/`)

| Component | File | Responsibility |
| --- | --- | --- |
| **Audio Codec Top** | `rtl/audio_codec_tx.vhd` | Orchestrates SSM2603 I2C init, PCM FIFO playback, judgment hitsound synthesizer (880 / 660 / 523 / 220 Hz 50 ms decayed square wave), 16-bit saturating mixer, and I2S transmission. |
| **SSM2603 I2C Init** | `rtl/ssm2603_i2c_init.vhd` | Autonomous 100 kHz open-drain I2C master targeting codec address `0x1A` (`0x34` write). Runs the 11-register datasheet startup sequence (SW reset, power-up, 0 dB HP volume, 16-bit I2S slave, 40 ms VMID charge wait, unmute). |
| **PCM FIFO** | `rtl/audio_pcm_fifo.vhd` | Synchronous 1024×32-bit BRAM FIFO (~21 ms stereo buffer at 48.828 kHz) decoupling PS AXI bursts from real-time I2S consumption. |
| **I2S Transmitter** | `rtl/audio_i2s_tx.vhd` | Master I2S TX generating `MCLK` (12.5 MHz), `BCLK` (3.125 MHz), and `PBLRC` (48.828 kHz) synchronously from 50 MHz `clk_i`, shifting 16-bit stereo PCM MSB-first with 1-BCLK I2S delay and pulsing `sample_tick_o` once per stereo frame. |

### E. PS Software & Host Tooling (`software/`, `tools/`, `scripts/`)

| Component | File | Responsibility |
| --- | --- | --- |
| **PS Main App** | `software/src/main.c` | Standalone console FSM (`BOOT → SD_INIT → LIBRARY → MENU → LOAD → PLAY → RESULTS → MENU`): polls USB HID keyboard + `HW_INPUTS`, updates `MENU_*` HDMI overlay, loads selected song into BRAM, streams SD PCM audio at ~250 µs cadence, and preserves JTAG DDR3 staging / embedded demo fallbacks. |
| **Song Library** | `software/src/song_library.c` | Zero-`malloc` FAT32 `manifest.csv` and `metadata.txt` parser (up to 32 songs), menu ASCII word packer, and `MM:SS` BCD duration encoder. |
| **SD Audio Stream** | `software/src/sd_audio_stream.c` | Continuous 48,828 Hz stereo PCM streamer using a 64 KiB static circular RAM ring (`~335 ms`), 4 KiB chunked FatFs reads gated by PL FIFO headroom (`>= 768` samples), underrun/EOF/error tracking, plus memory-buffer backend for JTAG DDR3. |
| **USB HID Parser** | `software/src/hid_keyboard.c` | Hardware-independent USB HID Boot Protocol 8-byte report parser (`D/F/J/K` → lanes `0..3`, 6KRO chords/holds/releases, rollover preservation, menu keys, disconnect release). |
| **Zynq EHCI Host** | `software/src/zynq_ehci_kbd.c` | Bare-metal Zynq-7000 `USB0` (`0xE000_2000`) ChipIdea EHCI Host + Microchip USB3320 ULPI driver (MIO 46 reset, ULPI VBUS drive, non-blocking attach/reset/enumeration, Periodic Frame List Interrupt IN polling). |
| **BSYN Loader** | `software/src/bsyn_loader.c` | Validates BSYN v1 headers, payload size, IEEE CRC-32, note kinds/lanes, and monotonic ordering; executes the `STOP/LOAD_BEGIN → BRAM write → CHART_COUNT → LOAD_COMMIT → poll CHART_READY` protocol. |
| **Reg / Format Headers** | `software/include/beat_sync_regs.h`, `bsyn_format.h` | Exact C definitions matching `beat_sync_axi_regs.vhd` (256-byte register map) and the 64B/16B packed BSYN v1 binary structs. |
| **SD Packager** | `tools/prepare_sd_library.py` | Assembles a ready-to-copy FAT32 `BEATSYNC/` library (`manifest.csv`, `metadata.txt`, `chart.bsyn`, `audio.pcm`) + optional `BOOT.BIN`. |
| **Beatmap & Audio Converters** | `tools/bsyn_convert.py`, `tools/audio_to_pcm.py` | Host CLIs converting `.osu` → `.bsyn` v1 and `.ogg/.mp3/.wav/.flac` → 48,828 Hz 16-bit stereo `.pcm`. |
| **Boot & JTAG Scripts** | `scripts/build_vitis_app.py`, `scripts/build_boot_bin.py`, `scripts/run_song_jtag.tcl`, `scripts/run_on_zybo.tcl` | Headless Vitis 2026.1 ELF/FSBL build, Bootgen `BOOT.BIN` generator, and preserved XSDB JTAG runners. |

---

## 5. Quick Interface Reference

### AXI4-Lite Register Map (`beat_sync_axi_regs`, 256 Bytes @ `0x40000000`)

| Offset | Name | Access | Bit Layout |
| --- | --- | --- | --- |
| `0x00` | `CONTROL` | W (pulse) | `[0]` START, `[1]` PAUSE, `[2]` STOP, `[3]` LOAD_BEGIN, `[4]` LOAD_COMMIT |
| `0x04` | `STATUS` | R | `[2:0]` `game_state`, `[3]` CHART_READY, `[4]` LOAD_BUSY, `[5]` LOAD_ERROR |
| `0x08` | `SONG_TIME_LO` | R | `song_time_us[31:0]` (atomically latches `HI` on read) |
| `0x0C` | `SONG_TIME_HI` | R | Latched `song_time_us[63:32]` |
| `0x10` | `CHART_COUNT` | RW | Number of notes in Chart BRAM (validated `<= 4096` on `LOAD_COMMIT`) |
| `0x14` | `AUDIO_LEVEL` | R | Diagnostic audio level |
| `0x18` | `SCORE` | R | Live 32-bit unsigned score |
| `0x1C` | `COMBO_INFO` | R | `[31:16]` `max_combo`, `[15:0]` `combo` |
| `0x20` | `AUDIO_FIFO_DATA` | W | Packed stereo PCM: `[31:16]` Right `int16`, `[15:0]` Left `int16` |
| `0x24` | `AUDIO_FIFO_STATUS` | R | `[15:0]` FIFO count, `[16]` full, `[17]` empty, `[18]` I2C `init_done`, `[19]` `init_err` |
| `0x28` | `KBD_LANES` | RW | `[3:0]` USB HID lane bitmask (`D/F/J/K`), `[4]` USB keyboard connected |
| `0x2C` | `HW_INPUTS` | R / W1C | `[3:0]` `BTN0..3`, `[7:4]` `SW0..3`, `[11:8]` `BTN0..3` press latches (W1C), `[15:12]` merged `lane_level` |
| `0x30` | `MENU_CTRL` | RW | `[2:0]` `ui_mode`, `[7:4]` `selected_idx`, `[15:8]` `song_count`, `[19:16]` `error_code` |
| `0x34` | `MENU_TIME_INFO` | RW | `[15:0]` 4-digit `MM:SS` BCD duration |
| `0x40`–`0x8C` | `MENU_TITLE/ARTIST/DIFF` | RW | 32B title (`0x40..0x5C`), 32B artist (`0x60..0x7C`), 16B diff (`0x80..0x8C`), ASCII LE |

### Chart BRAM Record Layout (16 bytes / 4×32-bit words, little-endian)

| Word Offset | Bits | Field | Notes |
| --- | --- | --- | --- |
| `+0x00` | `[31:0]` | `start_ms` | Absolute hit time in ms (monotonic ascending) |
| `+0x04` | `[31:0]` | `end_ms` | `== start_ms` for tap; `>= start_ms` for hold |
| `+0x08` | `[7:0]` / `[15:8]` / `[31:16]` | `lane` / `kind` / `flags` | `lane`: `0..3`; `kind`: `0`=tap, `1`=hold (bit 8 read by `chart_reader`) |
| `+0x0C` | `[31:0]` | `note_id` | Sequential identifier |
