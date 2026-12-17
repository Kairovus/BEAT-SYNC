# BEAT//SYNC — Implementation Overview

BEAT//SYNC has evolved from its initial scaffold into a standalone microSD-booted, multi-level rhythm-game console targeting the **Digilent Zybo Z7-10 (`XC7Z010CLG400-1`)** with **Vivado 2026.1** and **Vitis 2026.1**.

## Implemented Architecture Modules

### PL RTL (`rtl/`)
- `beat_sync_pkg.vhd`: Shared constants, FSM states, UI overlay modes (`GAMEPLAY/MENU/LOADING/ERROR`), `judgment_t`, note-pool types, and menu ASCII string types.
- `beat_sync_axi_regs.vhd`: 256-byte AXI4-Lite slave (`0x4000_0000`, inside existing 4 KiB aperture) implementing control/status, song-time snapshot, chart count, score/combo, audio FIFO write/status, `KBD_LANES` (USB HID input), `HW_INPUTS` (`BTN0..3` + `SW0..3` + W1C press latches), and `MENU_*` metadata registers.
- `input_controller.vhd`: 2-FF synchronizer, configurable debounce filter, and rising/falling edge detector (instantiated for both `BTN0..3` and `SW0..3`).
- `song_clock.vhd`: Divider-free 48 kHz sample-driven monotonic `time_us` and `time_ms` counter.
- `chart_reader.vhd`: 1-cycle-latency synchronous BRAM reader streaming 16-byte BSYN v1 records with 1024 ms lookahead.
- `note_controller.vhd`: 4×8 per-lane circular pools with active hold-note sustain tracking (`active_holding_o` / `pool_holding_o`), head/tail expiry (`MISS_TAIL_MS = 120 ms`), and zero-length hold normalization.
- `hit_detector.vhd`: Parallel 4-lane chord-safe timing judge (`25/50/100/150 ms`) supporting tap presses, hold head presses, and hold tail releases (including early-release `J_MISS`).
- `score_controller.vhd`: Deterministic lane `0..3` score, combo, and max-combo accumulator.
- `graphics_renderer.vhd`: 74.25 MHz 720p renderer with VBLANK note/BCD precompute, active-hold clamping at `JUDGE_Y`, playfield + HUD cards, and lightweight 5×7 ASCII bitmap Menu / Loading / Error overlay.
- `beat_sync_core.vhd` & `beat_sync_bd_wrapper.v`: Complete PL top level with OR-merged physical button + USB keyboard lanes, VSYNC 2-FF CDC snapshot bridge, and `audio_codec_tx` (SSM2603 I2C + 1024-sample PCM FIFO + hitsound mixer + I2S TX).

### Bare-Metal ARM PS Software (`software/`)
- `bsyn_loader.c`: BSYN v1 header, length, IEEE CRC-32, lane/kind/sort validation, and AXI/BRAM load handshake.
- `song_library.c`: Zero-`malloc` FAT32 `manifest.csv` and `metadata.txt` parser (up to 32 songs), menu ASCII word packer, and `MM:SS` BCD encoder.
- `sd_audio_stream.c`: Continuous 48,828 Hz stereo PCM streamer using a 64 KiB static circular RAM ring (`~335 ms`), 4 KiB FatFs chunk reads, FIFO headroom gating (`>= 768` samples), underrun/error/EOF handling, plus memory-buffer backend for JTAG DDR3 compatibility.
- `hid_keyboard.c`: Hardware-independent USB HID Boot Protocol 8-byte report parser (`D/F/J/K` → lanes `0..3`, 6KRO chords/holds/releases, rollover preservation, menu keys, disconnect release).
- `zynq_ehci_kbd.c`: Bare-metal Zynq-7000 `USB0` ChipIdea EHCI Host + Microchip USB3320 ULPI driver (MIO 46 reset, ULPI VBUS drive, non-blocking attach/reset/enumeration, Periodic Frame List Interrupt IN polling).
- `main.c`: Standalone console state machine (`BOOT → SD_INIT → LIBRARY → MENU → LOAD → PLAY → RESULTS → MENU`) with JTAG DDR3 staging and embedded demo fallbacks preserved.

### Host Tools & Packaging (`tools/`, `scripts/`)
- `tools/bsyn_convert.py`: 4K osu!mania `.osu` → BSYN v1 converter.
- `tools/audio_to_pcm.py`: Audio → 48,828 Hz 16-bit signed stereo `.pcm` converter.
- `tools/prepare_sd_library.py`: Builds a FAT32-ready `BEATSYNC/` SD-card folder with `manifest.csv`, `metadata.txt`, `chart.bsyn`, `audio.pcm`, and optional `BOOT.BIN`.
- `scripts/build_vitis_app.py`: Headless Vitis 2026.1 platform (`xilffs` + `fsbl.elf`) and `beat_sync_app.elf` builder.
- `scripts/build_boot_bin.py`: Reproducible Bootgen `BOOT.BIN` packager (`fsbl.elf` + `.bit` + `beat_sync_app.elf`).
- `scripts/run_on_zybo.tcl`, `scripts/run_song_jtag.tcl`, `scripts/run_chart_jtag.tcl`: Preserved JTAG development/debug workflows.

## Verification & Known Limitations

- **Verified offline:** All VHDL-2008 XSim testbenches, host C unit tests (`test_bsyn_loader.c`, `test_console_modules.c`), Python unit tests, Vivado synthesis/implementation/bitstream/XSA export, Vitis ELF/FSBL build, and `BOOT.BIN` packaging.
- **Pending physical hardware test:** Cold SD boot (`JP5 = SD`), live FatFs audio streaming on Zybo SD0, live USB keyboard enumeration on Zybo `J11` (`JP2` shorted), and HDMI audio (not supported by video-only `rgb2dvi`; audio uses SSM2603 3.5 mm `HPH OUT`).
- Detailed status and hardware test checklist: [implementation-status.md](implementation-status.md).
