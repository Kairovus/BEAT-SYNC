# BEAT//SYNC — Task Status & Verification Matrix

Clear separation of what is **implemented & tested**, **implemented — pending physical Zybo Z7-10 hardware test**, **requires manual hardware configuration**, and **planned follow-up**.

## 1. Implemented & Tested (Host + Vivado XSim + Vivado/Vitis Builds)

- [x] **BSYN v1 converter & C loader** (`tools/bsyn_convert.py`, `software/src/bsyn_loader.c`, `tests/test_bsyn.py`, `software/tests/test_bsyn_loader.c`).
- [x] **4-lane gameplay RTL with chords & hold notes** (`note_controller.vhd`, `hit_detector.vhd`, `score_controller.vhd`, `song_clock.vhd`, `chart_reader.vhd`, `game_fsm.vhd`) — hold press, sustain, timely release, early-release `J_MISS`, over-hold expiry, and `JUDGE_Y` hold-body clamping verified in XSim (`tb_hit_detector`, `tb_gameplay_chords`, `tb_beat_sync_core`).
- [x] **Extended 256-byte AXI4-Lite interface & HDMI Menu Overlay** (`beat_sync_axi_regs.vhd`, `beat_sync_core.vhd`, `beat_sync_bd_wrapper.v`, `graphics_renderer.vhd`, `zybo_z7_10_switches.xdc`) — `KBD_LANES`, `HW_INPUTS` (`SW0..SW3` + `BTN0..BTN3` + W1C latches), `MENU_*` metadata, and multi-song chart reload verified in XSim (`tb_beat_sync_core`, `tb_hud_digits`).
- [x] **microSD Song Library & Continuous PCM Streamer** (`song_library.c`, `sd_audio_stream.c`, `tools/prepare_sd_library.py`) — manifest CSV/metadata parsing, 64 KiB circular ring wraparound, misaligned chunk stitching, EOF, read error, and underrun detection verified in `software/tests/test_console_modules.c`.
- [x] **USB HID Boot Protocol Keyboard Parser** (`hid_keyboard.c`) — `D/F/J/K` single keys, 2/3/4-key chords, hold sustain/release, `ErrorRollOver` (`0x01`) preservation, menu keys, and disconnect release verified in `software/tests/test_console_modules.c`.
- [x] **Vivado 2026.1 synthesis, implementation, bitstream, and `.xsa` export** (`vivado/05_integrate_gameplay_core.tcl`) — HDMI, `BTN0..BTN3`, `SW0..SW3`, and SSM2603 pins verified.
- [x] **Vitis 2026.1 standalone platform (`xilffs` + `fsbl.elf`), `beat_sync_app.elf`, and Bootgen `BOOT.BIN`** (`scripts/build_vitis_app.py`, `scripts/build_boot_bin.py`).

## 2. Implemented — Pending Physical Zybo Z7-10 Hardware Verification

- [ ] Cold microSD boot from `BOOT.BIN` (`JP5 = SD`) with zero JTAG cable attached.
- [ ] Live FatFs SD0 mount, `manifest.csv` display on HDMI, and multi-level switching via `SW0..SW3` + `BTN0`/`BTN1`.
- [ ] Live continuous SD0 PCM audio streaming endurance at 48,828 Hz through SSM2603 `HPH OUT` (verify `UNDERRUNS=0` in UART log).
- [ ] Live bare-metal **Zynq USB0 EHCI Host + USB3320 ULPI** (`zynq_ehci_kbd.c`) enumeration, `D/F/J/K` chord gameplay, disconnect/reconnect recovery, and latency measurement (`USB_MAX_POLL_US`) with a physical USB keyboard plugged into `J11`.
- [ ] Verify end-of-song return to menu and loading a second song without reprogramming the FPGA.

## 3. Requires Manual Hardware Configuration on Zybo Z7-10

- [ ] Format microSD card as **FAT32** and copy `BOOT.BIN` + `BEATSYNC/` from `tools/prepare_sd_library.py` output.
- [ ] Set **`JP5` = `SD`** (two leftmost pins) and power-cycle for standalone boot (or `JP5 = JTAG` for XSDB debugging).
- [ ] **Short `JP2`** and leave **`JP1` open** to supply 5 V VBUS to the USB-A Host receptacle (**`J11`**); never connect `J10` and `J11` simultaneously.
- [ ] Connect 720p HDMI monitor to HDMI TX (`J8`), headphones/speakers to `HPH OUT` (green 3.5 mm jack), and optional USB-UART (`115200` baud) for diagnostics.

## 4. Planned Follow-Up (Not Blocking Standalone Bring-Up)

- [ ] Pipeline one extra register stage in `graphics_renderer.vhd` (`clk_out1` 74.25 MHz) to close residual `-0.598 ns` setup slack to `> 0 ns` WNS (`clk_fpga_0` 50 MHz already closes with `+0.195 ns` WNS and 0 failing endpoints).
- [ ] Optional HDMI audio data-island transmitter (independent of video-only `rgb2dvi`).
- [ ] Optional multi-page button-only song browser if library exceeds 16 switch-addressable levels (keyboard `Left`/`Right` already browses all 32 entries).
