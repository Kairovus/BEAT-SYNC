# BEAT//SYNC

BEAT//SYNC is a standalone four-lane osu!mania-style rhythm-game console built for the **Digilent Zybo Z7-10 (Zynq-7000 `XC7Z010CLG400-1`)**.

It boots directly from a FAT32 microSD card (`BOOT.BIN`), loads a multi-song library (`BEATSYNC/library/manifest.csv`), streams 48,828 Hz stereo PCM audio continuously from the microSD card to the onboard SSM2603 codec, renders a 1280×720@60 HDMI menu & gameplay interface, and supports a standard **USB HID keyboard (`D/F/J/K`)** alongside onboard **switches (`SW0–SW3`)** and **pushbuttons (`BTN0–BTN3`)**.

---

## System Overview & Dataflow

```mermaid
flowchart LR
  subgraph SD["FAT32 microSD Card (Zybo Slot J4)"]
    BOOT["BOOT.BIN<br/>(FSBL + .bit + .elf)"]
    MAN["BEATSYNC/library/manifest.csv"]
    SONGS["BEATSYNC/songs/song_NNN/<br/>chart.bsyn + audio.pcm"]
  end

  subgraph PS["Zynq ARM Cortex-A9 PS (Bare-Metal Vitis C)"]
    LIB["song_library.c<br/>(Static manifest parser)"]
    LDR["bsyn_loader.c<br/>(BSYN v1 + CRC-32)"]
    STRM["sd_audio_stream.c<br/>(64 KiB ring, 4 KiB chunks)"]
    USB["zynq_ehci_kbd.c + hid_keyboard.c<br/>(USB0 EHCI Host + HID Boot D/F/J/K)"]
    APP["main.c Console FSM<br/>(Menu / Load / Play / Results)"]
  end

  subgraph PL_SYS["PL Gameplay & Audio (50 MHz clk_i)"]
    AXI["beat_sync_axi_regs<br/>(AXI4-Lite @ 0x40000000, 256 B)"]
    BRAM["Chart BRAM<br/>(64 KiB TDP @ 0x42000000)"]
    INP["BTN0..3 + SW0..3 Debounce<br/>+ KBD_LANES OR-Merge"]
    GAME["song_clock + chart_reader +<br/>note_controller (4x8 + holds) +<br/>hit_detector + score_controller"]
    AFIFO["audio_pcm_fifo (1024)<br/>+ audio_codec_tx (SSM2603)"]
  end

  subgraph PL_VID["PL Video (74.25 MHz pixel_clk_i)"]
    VTIM["video_timing (1280x720@60)"]
    CDC["VSYNC Snapshot CDC Bridge"]
    GFX["graphics_renderer<br/>(Playfield + HUD + Menu Overlay)"]
    DVI["rgb2dvi (TMDS HDMI)"]
  end

  MAN --> LIB --> APP
  SONGS --> LDR -- "Port A (16B notes)" --> BRAM
  SONGS --> STRM -- "AUDIO_FIFO_DATA" --> AFIFO --> HPH["SSM2603 3.5 mm HPH OUT"]
  USB -- "KBD_LANES [3:0]" --> AXI --> INP
  APP -- "CONTROL / MENU_*" --> AXI
  BTN["Zybo BTN0..3 & SW0..3"] --> INP
  INP -- "HW_INPUTS" --> AXI
  INP --> GAME --> CDC
  AXI -- "Menu metadata" --> CDC
  VTIM --> GFX
  VTIM -- "vsync" --> CDC --> GFX --> DVI --> HDMI["HDMI TX Out"]
```

---

## Standalone SD-Card Layout & Song Preparation

Format a microSD card as **FAT32** and place `BOOT.BIN` at the root alongside the `BEATSYNC/` library:

```text
SD_CARD/
├── BOOT.BIN
└── BEATSYNC/
    ├── library/
    │   └── manifest.csv
    └── songs/
        ├── song_001/
        │   ├── metadata.txt
        │   ├── chart.bsyn
        │   └── audio.pcm
        └── song_002/
            ├── metadata.txt
            ├── chart.bsyn
            └── audio.pcm
```

### Manifest Format (`BEATSYNC/library/manifest.csv`)

```csv
id,title,artist,difficulty,duration_ms,chart_path,audio_path
song_001,DEMO 4K,BEAT//SYNC,TUTORIAL,8000,0:/BEATSYNC/songs/song_001/chart.bsyn,
song_002,TOUT EST BIEN,SAMPLE TRACK,EASY,137472,0:/BEATSYNC/songs/song_002/chart.bsyn,0:/BEATSYNC/songs/song_002/audio.pcm
```

### Preparing Songs on Host PC

```powershell
# Prepare a ready-to-copy SD folder from sample assets + BOOT.BIN:
python tools/prepare_sd_library.py --out build/sd_card --sample-library --boot-bin build/BOOT.BIN

# Or add custom 4-key osu!mania (.osu) + audio (.mp3/.ogg/.wav/.flac) tracks:
python tools/prepare_sd_library.py --out build/sd_card --boot-bin build/BOOT.BIN `
    --add path/to/song1.osu path/to/song1.mp3 `
    --add path/to/song2.osu path/to/song2.ogg
```

Individual conversion tools remain available:
- `python tools/bsyn_convert.py chart.osu chart.bsyn` (4K osu!mania `.osu` → BSYN v1 binary)
- `python tools/audio_to_pcm.py audio.mp3 audio.pcm` (audio → 48,828 Hz 16-bit signed interleaved stereo PCM)

---

## Hardware Setup, Jumpers & Controls (Zybo Z7-10)

### Required Board Jumpers
- **Standalone SD Boot (`JP5`):** Set `JP5` to **`SD`** (two leftmost pins) and **power-cycle** the board (Zynq BootROM samples `JP5` only on cold reset). For JTAG development, set `JP5` to **`JTAG`**.
- **USB Keyboard Host Power (`JP2` / `JP1`):**
  - **Short `JP2`** and leave **`JP1` open** to supply 5 V VBUS on the USB-A Host receptacle (**`J11`**) via IC12 / USB3320.
  - Plug a standard USB HID keyboard directly into **`J11`** (do not connect `J10` and `J11` simultaneously).

### Controls

| Context | Onboard Switches / Buttons | USB HID Keyboard |
| --- | --- | --- |
| **Level Selection Menu** | `SW0–SW3`: 4-bit binary level select (`0–15`)<br/>`BTN0`: Load & start selected song<br/>`BTN1`: Rescan microSD / clear error | `Left`/`Right`/`Up`/`Down`: Change song<br/>`Enter` or `Space`: Load & start<br/>`Esc`: Rescan microSD |
| **Gameplay (4 Lanes + Holds)** | `BTN0` (Lane 0), `BTN1` (Lane 1), `BTN2` (Lane 2), `BTN3` (Lane 3) | `D` (Lane 0), `F` (Lane 1), `J` (Lane 2), `K` (Lane 3)<br/>`Esc`: Abort to menu |
| **Results Screen** | `BTN0` or `BTN1`: Return to level selection menu | `Enter`, `Space`, or `Esc`: Return to menu |

Physical buttons (`BTN0–BTN3`) and USB keyboard (`D/F/J/K`) are OR-merged in PL, so onboard buttons always work as a zero-interference fallback and even support simultaneous mixed chords.

---

## Hardware Pinout & AXI Register Map

### Verified Zybo Z7-10 Pinout (`hardware/constraints/`)

| Interface | Signals & Pins | I/O Standard | Constraint File |
| --- | --- | --- | --- |
| **Buttons (Lanes 0–3 / Menu)** | `BTN0=K18`, `BTN1=P16`, `BTN2=K19`, `BTN3=Y16` | `LVCMOS33` | `zybo_z7_10_buttons.xdc` |
| **Switches (Level Select)** | `SW0=G15`, `SW1=P15`, `SW2=W13`, `SW3=T16` | `LVCMOS33` | `zybo_z7_10_switches.xdc` |
| **HDMI TX** | `CLK=H16/H17`, `D0=D19/D20`, `D1=C20/B20`, `D2=B19/A20` | `TMDS_33` | `zybo_z7_10_hdmi.xdc` |
| **SSM2603 Audio** | `BCLK=R19`, `MCLK=R17`, `MUTEN=P18`, `PBDAT=R18`, `PBLRC=T19`, `SCL=N18`, `SDA=N17` | `LVCMOS33` | `zybo_z7_10_audio.xdc` |
| **Diagnostic LEDs** | `LD0=M14` (FCLK), `LD1=M15` (PS rst), `LD2=G14` (clk_wiz rst), `LD3=D18` (PLL lock) | `LVCMOS33` | `hdmi_clock_debug.xdc` |

### AXI4-Lite Register Map (`beat_sync_core_0` @ `0x40000000`, 256-byte aperture)

| Offset | Name | Access | Description |
| ---: | --- | --- | --- |
| `0x00` | `CONTROL` | W (pulse) | `[0]` START, `[1]` PAUSE, `[2]` STOP, `[3]` LOAD_BEGIN, `[4]` LOAD_COMMIT |
| `0x04` | `STATUS` | R | `[2:0]` `game_state`, `[3]` CHART_READY, `[4]` LOAD_BUSY, `[5]` LOAD_ERROR |
| `0x08` | `SONG_TIME_LO` | R | `song_time_us[31:0]` (latches `HI` snapshot) |
| `0x0C` | `SONG_TIME_HI` | R | Latched `song_time_us[63:32]` |
| `0x10` | `CHART_COUNT` | RW | Note count (`<= 4096`) |
| `0x14` | `AUDIO_LEVEL` | R | Diagnostic audio level |
| `0x18` | `SCORE` | R | Live 32-bit unsigned score |
| `0x1C` | `COMBO_INFO` | R | `[31:16]` `max_combo`, `[15:0]` `combo` |
| `0x20` | `AUDIO_FIFO_DATA` | W | Packed stereo PCM: `[31:16]` Right `int16`, `[15:0]` Left `int16` |
| `0x24` | `AUDIO_FIFO_STATUS` | R | `[15:0]` FIFO count, `[16]` full, `[17]` empty, `[18]` I2C `init_done`, `[19]` `init_err` |
| `0x28` | `KBD_LANES` | RW | `[3:0]` USB HID lane bitmask (`D/F/J/K`), `[4]` USB keyboard connected flag |
| `0x2C` | `HW_INPUTS` | R / W1C | `[3:0]` debounced `BTN0..3`, `[7:4]` debounced `SW0..3`, `[11:8]` `BTN0..3` press latches (W1C), `[15:12]` merged lane level |
| `0x30` | `MENU_CTRL` | RW | `[2:0]` `ui_mode` (`0=GAMEPLAY, 1=MENU, 2=LOADING, 3=ERROR`), `[7:4]` `selected_idx`, `[15:8]` `song_count`, `[19:16]` `error_code` |
| `0x34` | `MENU_TIME_INFO` | RW | `[15:0]` 4-digit `MM:SS` BCD duration |
| `0x40`–`0x5C` | `MENU_TITLE[0..7]` | RW | 32 ASCII bytes packed LE (song title) |
| `0x60`–`0x7C` | `MENU_ARTIST[0..7]` | RW | 32 ASCII bytes packed LE (artist) |
| `0x80`–`0x8C` | `MENU_DIFF[0..3]` | RW | 16 ASCII bytes packed LE (difficulty) |

---

## Build, Simulation & Deployment Workflow

### 1. Run Host & RTL Simulation Tests (No FPGA Required)

```powershell
# Python converter + BSYN format tests
python -m unittest discover -s tests -v

# Host C unit tests (BSYN loader, SD manifest, continuous PCM streaming, USB HID parser)
gcc -std=c11 -Wall -Wextra -Werror -DBSYN_NO_FATFS -I software/include software/src/bsyn_loader.c software/tests/test_bsyn_loader.c -o build/test_bsyn_loader.exe
./build/test_bsyn_loader.exe

gcc -std=c11 -Wall -Wextra -Werror -DBSYN_NO_FATFS -DBEAT_SYNC_HOST_TEST -I software/include software/src/song_library.c software/src/sd_audio_stream.c software/src/hid_keyboard.c software/src/zynq_ehci_kbd.c software/tests/test_console_modules.c -o build/test_console_modules.exe
./build/test_console_modules.exe

# Vivado 2026.1 XSim behavioral testbenches (taps, chords, holds, USB kbd, switches, menu, song reload)
vivado -mode batch -source vivado/run_gameplay_sim.tcl
vivado -mode batch -source vivado/run_milestone2_sim.tcl
```

### 2. Build Bitstream, Vitis ELF/FSBL & Standalone `BOOT.BIN`

```powershell
# 1. Synthesize, implement, write bitstream & export BEAT-SYNC.xsa
vivado -mode batch -source vivado/05_integrate_gameplay_core.tcl

# 2. Build Vitis 2026.1 standalone platform (with xilffs + fsbl.elf) and beat_sync_app.elf
vitis -s scripts/build_vitis_app.py

# 3. Package FSBL + bitstream + ELF into standalone SD-bootable BOOT.BIN
python scripts/build_boot_bin.py --out build/BOOT.BIN

# 4. Assemble FAT32 microSD staging folder (BOOT.BIN + BEATSYNC/ library)
python tools/prepare_sd_library.py --out build/sd_card --sample-library --boot-bin build/BOOT.BIN
```

Copy the contents of `build/sd_card/` to the root of a FAT32 microSD card, insert into Zybo slot **`J4`**, set **`JP5 = SD`**, short **`JP2`** (for USB keyboard on `J11`), connect HDMI + headphones (`HPH OUT`), and power on.

### 3. JTAG Development Workflow (Preserved)

```powershell
# Stage chart + audio over JTAG DDR3 (no microSD needed)
xsdb scripts/run_song_jtag.tcl assets/charts/tout_est_bien_easy.bsyn assets/songs/tout_est_bien_easy.pcm

# Program bitstream + run ELF over JTAG (uses microSD library if inserted)
xsdb scripts/run_on_zybo.tcl
```

---

## Implementation Status Summary

- **Implemented & Tested (Host + Vivado XSim + Vivado/Vitis Builds):**
  - 4-lane tap, chord, and **hold-note press/sustain/release/early-drop/over-hold** RTL & renderer.
  - Extended 256-byte AXI4-Lite register map (`KBD_LANES`, `HW_INPUTS` with debounced `SW0–SW3` & W1C button latches, `MENU_*` metadata) + 720p HDMI Menu/Loading/Error overlay.
  - Multi-song switching with clean chart reload, zero stale notes, and score/combo reset.
  - Static FAT32 `manifest.csv` / `metadata.txt` library parser (`song_library.c`), 64 KiB circular ring / 4 KiB chunked continuous SD PCM streamer (`sd_audio_stream.c`), USB HID Boot Protocol report parser (`hid_keyboard.c`), `tools/prepare_sd_library.py`, and `scripts/build_boot_bin.py`.
- **Implemented — Pending Physical Zybo Z7-10 Hardware Verification:**
  - Cold microSD boot (`BOOT.BIN` with `JP5 = SD`), live FatFs SD0 48,828 Hz PCM audio streaming endurance, live `SW0–SW3` / HDMI menu walkthrough, and live **USB3320 / Zynq USB0 EHCI Host** enumeration & latency measurement with a physical USB keyboard on `J11` (`JP2` shorted).
  - See [implementation-status.md](implementation-status.md) for the step-by-step 13-stage hardware verification checklist and post-route timing report.
