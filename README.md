# BEAT//SYNC

# BEAT//SYNC

BEAT//SYNC is a four-lane osu!mania-style rhythm game built for the **Digilent Zybo Z7-10 (Zynq-7000 `XC7Z010CLG400-1`)**.

It splits responsibilities cleanly across the Zynq SoC:
- **Processing System (ARM PS):** Validates offline-converted **BSYN v1** beatmaps, loads note records into PL Chart BRAM over AXI, manages playback lifecycle, and streams 16-bit stereo PCM song audio from DDR3 into the PL audio FIFO.
- **Programmable Logic (FPGA PL):** Runs deterministic 50 MHz gameplay timing, 4-lane debounced button input, parallel chord hit detection, scoring/combo tracking, 1280×720@60 HDMI rendering with HUD, and SSM2603 I2S audio mixing with low-latency hitsounds.

---

## System Overview & Dataflow

```mermaid
flowchart LR
  subgraph Host["Host PC (Offline Tools)"]
    OSU[".osu (4K mania)"] --> BSYN_CONV["tools/bsyn_convert.py"] --> BSYN[".bsyn v1"]
    AUD[".ogg/.mp3/.wav/.flac"] --> AUD_CONV["tools/audio_to_pcm.py"] --> PCM["48,828 Hz Stereo .pcm"]
  end

  subgraph PS["Zynq ARM PS (Bare-Metal Vitis C)"]
    STAGE["JTAG DDR3 / SD / Embedded"] --> LOADER["bsyn_loader.c<br/>(Validate + CRC-32)"]
    STAGE --> FEED["main.c Audio Loop<br/>(~1 ms FIFO refill)"]
  end

  subgraph PL_SYS["PL Gameplay & Audio (50 MHz clk_i)"]
    AXI["beat_sync_axi_regs<br/>(AXI4-Lite @ 0x40000000)"]
    BRAM["Chart BRAM<br/>(64 KiB TDP @ 0x42000000)"]
    FSM["game_fsm"]
    CLK["song_clock<br/>(48 kHz tick -> us/ms)"]
    CR["chart_reader<br/>(1024 ms lookahead)"]
    INP["input_controller<br/>(2-FF sync + 5 ms debounce)"]
    NC["note_controller<br/>(4x8 lane ring pools)"]
    HD["hit_detector<br/>(4-lane chord judge)"]
    SC["score_controller<br/>(Score / Combo)"]
    AFIFO["audio_pcm_fifo<br/>(1024 stereo samples)"]
    ACODEC["audio_codec_tx<br/>(Mix + Chimes + I2C + I2S)"]
  end

  subgraph PL_VID["PL Video (74.25 MHz pixel_clk_i)"]
    VTIM["video_timing<br/>(1280x720@60)"]
    CDC["VSYNC Snapshot<br/>CDC Bridge"]
    GFX["graphics_renderer<br/>(VBLANK prep + 720p HUD)"]
    DVI["rgb2dvi<br/>(TMDS HDMI)"]
  end

  BSYN --> STAGE
  PCM --> STAGE
  LOADER -- "Port A (16B records)" --> BRAM
  LOADER -- "CONTROL / CHART_COUNT" --> AXI
  FEED -- "AUDIO_FIFO_DATA" --> AXI

  AXI --> FSM --> CLK
  CLK --> CR
  CLK --> NC
  CLK --> HD
  BRAM -- "Port B (32-bit words)" --> CR
  CR -- "Valid/Ready note stream" --> NC
  BTN["Zybo BTN0..BTN3"] --> INP
  INP -- "press_o (gated by PLAYING)" --> HD
  NC -- "Head note per lane" --> HD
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

### End-to-End Runtime Dataflow

1. **Asset Preparation (Host PC):**
   - `tools/bsyn_convert.py` parses 4-key osu!mania `.osu` charts (taps and holds) into fixed-size **BSYN v1** binaries (64-byte header + IEEE CRC-32 + sorted 16-byte note records). The FPGA never parses `.osu` text.
   - `tools/audio_to_pcm.py` decodes `.ogg`/`.mp3`/`.wav`/`.flac` tracks and resamples them to **48,828 Hz** 16-bit interleaved stereo PCM (`[15:0]=Left`, `[31:16]=Right`, default `0.75×` gain for hitsound mixing headroom).
2. **Chart & Audio Staging (Host → PS):**
   - `main.c` resolves assets in priority order: **JTAG DDR3 staging** (`"BSAU"` magic header at `0x0FF00000`, chart at `0x0FF10000`, PCM at `0x10000000`) → **microSD FatFs** (`0:/song.bsyn`) → **embedded fallback** (`demo_chart_data.h`).
   - `bsyn_loader.c` validates header fields, exact payload length, CRC-32, lane range (`0..3`), and monotonic timestamp order before touching PL registers.
3. **Chart Commit Handshake (PS → PL):**
   - PS writes `CONTROL = STOP | LOAD_BEGIN`, copies up to 4,096 × 16-byte records into **64 KiB True Dual-Port Chart BRAM** (`0x42000000`), writes `CHART_COUNT`, asserts `CONTROL = LOAD_COMMIT`, and polls `STATUS.CHART_READY`.
   - PS waits for SSM2603 I2C initialization (`AUDIO_FIFO_STATUS[18]`), prefills 512 stereo PCM samples into the PL FIFO, and asserts `CONTROL = START`.
4. **Deterministic Gameplay Loop (50 MHz PL):**
   - `song_clock` steps from a 48 kHz Bresenham tick to generate drift-free `time_us` and `time_ms` without a hardware divider.
   - `chart_reader` streams 4 × 32-bit words per note from BRAM Port B and dispatches each note once `song_time_ms + 1024 ms >= note.start_ms`.
   - `note_controller` manages **4 × 8 per-lane circular queues** (32 simultaneous active notes). Each lane's head is always the earliest unconsumed note.
   - `input_controller` runs a 2-FF synchronizer, 5 ms per-lane debounce filter, and rising/falling edge detector on `BTN0..BTN3`.
   - `hit_detector` evaluates all 4 lanes in parallel on every press during `STATE_PLAYING` (full 2/3/4-key chord support):
     - `≤ 25 ms` → **PERFECT** (`+300 + combo`)
     - `≤ 50 ms` → **GREAT** (`+200 + combo`)
     - `≤ 100 ms` → **GOOD** (`+100 + combo`)
     - `≤ 150 ms` → **MISS** (consumes note, resets combo)
     - `> 150 ms` → **Ignored** (stray early press does not consume upcoming notes)
   - Unhit notes past `start_ms + 120 ms` auto-expire as `J_MISS`. Combined hit/miss events pass through a 1-cycle pipeline register into `score_controller`, which updates live score, combo, max combo, and last judgment.
   - When `chart_done = '1'` and all 4 lane pools are empty, `game_fsm` enters `STATE_RESULTS` (where `main.c` waits 3 s and automatically replays).
5. **720p HDMI Video Pipeline (74.25 MHz PL):**
   - A **VSYNC-triggered 2-FF toggle request/ack CDC bridge** transfers a tear-free frame snapshot (`song_time_ms`, full 4×8 note pool, `button_level`, `game_state`, `last_judgment`, `score`, `combo`) from 50 MHz to 74.25 MHz during VBLANK.
   - During VBLANK, `graphics_renderer` runs a pipelined Y-coordinate precompute for all 32 pooled notes (`TRAVEL_MS = 1024 ms`, `JUDGE_Y = 600`) and Double-Dabble BCD conversion for the 7-digit score and 4-digit combo.
   - During active video (`1280×720`), the renderer draws the 4-lane playfield (`x = 320..959`), hold bodies, note heads, judgment bar, live `B0..B3` press highlights, and `STATUS` / `SCORE` / `COMBO` / `JUDGE` HUD cards (5×7 bitmap font ROM), packing pixels in **RBG** order for the locally vendored Digilent `rgb2dvi` TMDS transmitter.
6. **Audio Output Pipeline (50 MHz PL):**
   - While in `STATE_PLAYING`, `main.c` polls `AUDIO_FIFO_STATUS` every ~1 ms and tops up `audio_pcm_fifo` (1,024-sample / ~21 ms BRAM FIFO) to 896 samples.
   - `ssm2603_i2c_init` configures the onboard SSM2603 codec over 100 kHz I2C (`0x1A`) at power-up (0 dB headphone volume, 16-bit I2S slave, 40 ms VMID charge wait, unmute).
   - `audio_i2s_tx` derives `MCLK` (12.5 MHz), `BCLK` (3.125 MHz), and `PBLRC` (48.828 kHz) synchronously from 50 MHz `clk_i`, while `audio_codec_tx` saturating-mixes each popped PCM sample with 50 ms decayed square-wave judgment chimes (`880 / 660 / 523 / 220 Hz`) out to the 3.5 mm `HPH OUT` jack.

---

## Clock Domains

| Domain | Frequency | Source | Scope |
| --- | --- | --- | --- |
| **System / Gameplay (`clk_i`)** | 50 MHz | Zynq PS7 `FCLK_CLK0` | AXI4-Lite regs, Chart BRAM, FSM, `song_clock`, `chart_reader`, `input_controller`, `note_controller`, `hit_detector`, `score_controller`, entire audio subsystem |
| **Pixel (`pixel_clk_i`)** | 74.25 MHz | `clk_wiz_0` | `video_timing`, `graphics_renderer`, `rgb2dvi` (371.25 MHz serial TMDS generated internally) |
| **Audio I2S (synchronous)** | MCLK 12.5 MHz / BCLK 3.125 MHz / LRCK 48.828 kHz | Synchronous dividers in `audio_i2s_tx` | SSM2603 DAC playback (no separate clock domain) |

---

## PS↔PL Memory & Register Map

### AXI Address Map (`system_design.bd`)

| Peripheral | Base Address | Size | Purpose |
| --- | --- | --- | --- |
| `beat_sync_core_0` (`S_AXI`) | `0x40000000` | 4 KiB | Control/status, song clock, score/combo, audio FIFO |
| `axi_bram_ctrl_0` (`chart_bram_0`) | `0x42000000` | 64 KiB | True Dual-Port Chart BRAM (up to 4,096 × 16-byte notes) |
| `v_tc_0` | `0x43C00000` | 64 KiB | Video Timing Controller block-design peripheral |

### AXI4-Lite Registers (`beat_sync_axi_regs` / `software/include/beat_sync_regs.h`)

| Offset | Name | Access | Description |
| ---: | --- | --- | --- |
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

### JTAG DDR3 Staging Layout (`scripts/run_song_jtag.tcl` & `software/src/main.c`)

| DDR3 Address | Contents |
| --- | --- |
| `0x0FF00000` | 16-byte header: `[0]=0x42534155 ("BSAU")`, `[1]=chart_bytes`, `[2]=audio_samples`, `[3]=0` |
| `0x0FF10000` | Raw `.bsyn` file bytes |
| `0x10000000` | Raw 48,828 Hz 16-bit interleaved stereo `.pcm` stream (up to 256 MiB) |

---

## Hardware Pinout (Digilent Zybo Z7-10)

All constraints are sourced from Digilent's official Zybo Z7-10 Master XDC and board definition files under `hardware/constraints/`:

| Interface | Signals & Pins | I/O Standard | Constraint File |
| --- | --- | --- | --- |
| **Buttons (Lanes 0–3)** | `BTN0=K18`, `BTN1=P16`, `BTN2=K19`, `BTN3=Y16` | `LVCMOS33` | `zybo_z7_10_buttons.xdc` |
| **HDMI TX** | `CLK=H16/H17`, `D0=D19/D20`, `D1=C20/B20`, `D2=B19/A20` | `TMDS_33` | `zybo_z7_10_hdmi.xdc` |
| **SSM2603 Audio** | `BCLK=R19`, `MCLK=R17`, `MUTEN=P18`, `PBDAT=R18`, `PBLRC=T19`, `SCL=N18`, `SDA=N17` | `LVCMOS33` | `zybo_z7_10_audio.xdc` |
| **Diagnostic LEDs** | `LD0=M14` (FCLK heartbeat), `LD1=M15` (PS reset), `LD2=G14` (clk_wiz reset), `LD3=D18` (pixel PLL lock) | `LVCMOS33` | `hdmi_clock_debug.xdc` |

---

## Complete Workflow

### 1. Convert a Beatmap & Song Audio (Host PC)

```powershell
# Convert a 4-key osu!mania chart to BSYN v1 (Python stdlib only)
python tools/bsyn_convert.py path/to/chart.osu assets/charts/my_song.bsyn

# Convert song audio (.ogg/.mp3/.wav/.flac) to 48,828 Hz 16-bit stereo PCM
# Uses miniaudio, ffmpeg on PATH, or stdlib WAV fallback (+ numpy)
python tools/audio_to_pcm.py path/to/audio.mp3 assets/songs/my_song.pcm
```

### 2. Run Automated Tests & RTL Simulations

```powershell
# Python converter & BSYN binary format tests
python -m unittest discover -s tests

# Video timing & test-pattern XSim testbenches
vivado -mode batch -source vivado/run_milestone2_sim.tcl

# Gameplay chord, hit detector, and dual-clock beat_sync_core XSim testbenches
vivado -mode batch -source vivado/run_gameplay_sim.tcl
```

Additional focused VHDL-2008 testbenches are available in `hardware/sim/` (`tb_hud_digits.vhd`, `tb_audio_tx.vhd`, and C loader tests in `software/tests/test_bsyn_loader.c`).

### 3. Build Hardware Bitstream & `.xsa` (Vivado 2026.1)

`rgb2dvi` is vendored locally under `hardware/ip/rgb2dvi/`, so the project builds self-contained with zero external IP repo dependencies:

```powershell
vivado -mode batch -source vivado/05_integrate_gameplay_core.tcl
```

Outputs:
- Bitstream: `BEAT-SYNC.runs/impl_1/system_design_wrapper.bit`
- Hardware platform: `BEAT-SYNC.xsa`

### 4. Build Bare-Metal PS Application (Vitis 2026.1)

```powershell
vitis -s scripts/build_vitis_app.py
```

Outputs:
- Standalone platform (with `xilffs` FatFs): `vitis_ws/beat_sync_plat/`
- PS executable: `vitis_ws/beat_sync_app/build/beat_sync_app.elf`

### 5. Deploy & Play on Zybo Z7-10

Connect HDMI to a 720p-capable monitor, headphones/speakers to the Zybo **HPH OUT** (3.5 mm green jack), USB-JTAG/UART (`115200` baud), and run one of the XSDB launch scripts:

```powershell
# Option A (Recommended): Full song + chart over JTAG DDR3 (no microSD required)
xsdb scripts/run_song_jtag.tcl assets/charts/tout_est_bien_easy.bsyn assets/songs/tout_est_bien_easy.pcm

# Option B: Chart-only direct BRAM load over JTAG (hitsounds only, no ELF needed)
xsdb scripts/run_chart_jtag.tcl assets/charts/tout_est_bien_easy.bsyn

# Option C: Program bitstream + run ELF (loads 0:/song.bsyn from microSD, or falls back to demo_4k.bsyn)
xsdb scripts/run_on_zybo.tcl
```

Play with onboard buttons **`BTN0`–`BTN3`** (left to right).

---

## Repository Layout

| Path | Contents |
| --- | --- |
| `rtl/` | Synthesizable VHDL-2008 gameplay/video/audio core (`beat_sync_core.vhd`, `graphics_renderer.vhd`, `audio_codec_tx.vhd`, `ssm2603_i2c_init.vhd`, etc.) and `beat_sync_bd_wrapper.v` |
| `hardware/` | `constraints/` (Zybo Z7-10 XDCs + CDC constraints), `ip/rgb2dvi/` (vendored TMDS encoder), `video/` (`video_timing.vhd`, `fclk_heartbeat.vhd`), and `sim/` (VHDL-2008 testbenches) |
| `software/` | Bare-metal PS C loader (`main.c`, `bsyn_loader.c`), shared register/BSYN headers (`include/`), and host unit tests (`tests/test_bsyn_loader.c`) |
| `tools/` | Offline host converters: `bsyn_convert.py` (`.osu` → `.bsyn`) and `audio_to_pcm.py` (audio → `.pcm`) |
| `scripts/` | Vitis headless builder (`build_vitis_app.py`) and XSDB JTAG launch scripts (`run_song_jtag.tcl`, `run_chart_jtag.tcl`, `run_on_zybo.tcl`) |
| `vivado/` | Reproducible Vivado Tcl flows for block design, integration, and XSim simulation |
| `assets/` | Sample 4K charts (`demo_4k.bsyn`, `tout_est_bien_easy.bsyn`) and converted song PCM (`tout_est_bien_easy.pcm`) |
| `tests/` | Python unit tests for BSYN conversion and CRC validation |
| `docs/` | Detailed technical documentation (see below) |

---

## Documentation

- [Dataflow, Input Handler & Component Reference](docs/dataflow-and-components.md) — Detailed signal-level dataflow, input pipeline, and module catalog
- [BSYN v1 Chart Format](docs/beatmap-format.md) — Binary header, 16-byte note record layout, and CRC-32 rules
- [Hardware Implementation Status](implementation-status.md) — Milestone-by-milestone Vivado/Vitis integration log
- [Architecture Proposal](docs/architecture.md) & [Interfaces](docs/interfaces.md) — Original system boundaries and contract notes

---

## Notes & Known Limitations

- **Audio sink:** Audio outputs through the onboard **SSM2603 3.5 mm headphone jack (`HPH OUT`)**. `rgb2dvi` is a video-only DVI/TMDS transmitter and does not carry HDMI audio data islands.
- **Hold notes:** Hold-note bodies render visually and their head is judged on press; `input_controller` generates clean `release_o` pulses reserved for future hold-tail judgment.
- **Boot persistence:** Current deployment scripts load the bitstream, ELF, and song assets over JTAG (volatile). Non-volatile microSD/QSPI `BOOT.BIN` packaging is a separate follow-up step.
