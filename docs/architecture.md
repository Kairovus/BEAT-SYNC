# BEAT//SYNC Architecture

Status: **implemented standalone console architecture** (RTL simulated & synthesized in Vivado 2026.1; PS software compiled in Vitis 2026.1 & host-tested; physical Zybo Z7-10 standalone SD/USB hardware bring-up checklist in [../implementation-status.md](../implementation-status.md)).

## Goals & Architectural Boundaries

- **Target:** Digilent Zybo Z7-10 (`XC7Z010CLG400-1`), Vivado/Vitis 2026.1, bare-metal ARM Cortex-A9 PS + VHDL-2008 PL.
- **Standalone Console Operation:** Boots from FAT32 microSD (`BOOT.BIN` with `JP5 = SD`), loads a multi-song library (`BEATSYNC/library/manifest.csv`), switches songs without FPGA reconfiguration, streams 48,828 Hz stereo PCM continuously from SD, and accepts a USB HID keyboard (`D/F/J/K`) via `USB0` (`J11`, `JP2` shorted) with onboard `BTN0..BTN3` fallback.
- **PS Responsibilities:** microSD FatFs mount, manifest/metadata parsing, BSYN v1 validation & CRC-32 check, Chart BRAM loading, continuous chunked SD PCM streaming into PL audio FIFO, bare-metal Zynq USB0 EHCI Host + HID Boot Keyboard polling, menu state machine & metadata register updates.
- **PL Responsibilities:** Deterministic 50 MHz gameplay clock, BRAM chart reading, 4×8 pooled note scheduling with hold-note sustain, debounced physical button/switch handling, OR-merged keyboard+button lane edge detection, parallel 4-lane chord & hold-release judgment, scoring/combo, 720p60 HDMI rendering (playfield, HUD, and lightweight bitmap menu overlay), and SSM2603 I2S audio mixing with low-latency hitsounds.
- **Explicit Non-Goals:** No `.osu` text parsing or filesystem logic in PL; no AXI DMA (CPU-to-BRAM chart copies and 4 KiB chunked PCM FIFO writes meet bandwidth cleanly); no full songs in FPGA BRAM; `rgb2dvi` is video-only (audio uses onboard SSM2603 `HPH OUT`).

## High-Level Dataflow

```text
FAT32 microSD (J4)
  ├── BOOT.BIN  ──────────────────────────► Zynq BootROM -> FSBL -> PL .bit + PS .elf
  ├── BEATSYNC/library/manifest.csv ──────► song_library.c (static index, <= 32 songs)
  ├── BEATSYNC/songs/song_NNN/chart.bsyn ─► bsyn_loader.c (CRC-32) ─► Chart BRAM (0x42000000)
  └── BEATSYNC/songs/song_NNN/audio.pcm ──► sd_audio_stream.c (64 KiB ring, 4 KiB chunks)
                                                │
USB Keyboard (J11, JP2 shorted)                 │ AUDIO_FIFO_DATA (0x20)
  └── USB3320 ULPI -> PS7 USB0 (0xE0002000)     ▼
        └── zynq_ehci_kbd.c + hid_keyboard.c ─► beat_sync_axi_regs (0x40000000, 256 B)
                                                │   ├── CONTROL / MENU_* / KBD_LANES
Onboard BTN0..3 & SW0..3 ───────────────────────┼───┴── HW_INPUTS (debounced + W1C latches)
                                                ▼
                      50 MHz PL Gameplay Core (beat_sync_core)
                        song_clock -> chart_reader -> note_controller -> hit_detector -> score_controller
                                                │
                      VSYNC 2-FF Toggle CDC Snapshot Bridge (50 MHz -> 74.25 MHz)
                                                ▼
                      74.25 MHz PL Video Pipeline (video_timing -> graphics_renderer -> rgb2dvi -> HDMI TX)
```

## Clock & Reset Domains

| Domain | Frequency | Source | Scope |
| --- | --- | --- | --- |
| **System / Gameplay (`clk_i`)** | 50 MHz | Zynq PS7 `FCLK_CLK0` (`rst_axi`) | AXI4-Lite registers, Chart BRAM, FSM, `song_clock`, `chart_reader`, `input_controller` (`BTN0..3`, `SW0..3`), `note_controller`, `hit_detector`, `score_controller`, `audio_pcm_fifo`, `audio_codec_tx` |
| **Pixel (`pixel_clk_i`)** | 74.25 MHz | `clk_wiz_0` (`rst_pixel`) | `video_timing`, `graphics_renderer`, `rgb2dvi` (371.25 MHz TMDS serial generated internally) |
| **Audio I2S (synchronous)** | MCLK 12.5 MHz / BCLK 3.125 MHz / LRCK 48.828 kHz | Synchronous dividers in `audio_i2s_tx` | SSM2603 headphone DAC (no separate clock domain) |

All cross-domain state transfers (`song_time_ms`, 4×8 note pool + active-hold flags, merged lane level, game state, last judgment, score, combo, and menu UI metadata) cross from 50 MHz to 74.25 MHz through a **VSYNC-triggered 2-FF toggle request/ack snapshot bridge** constrained in `hardware/constraints/beat_sync_cdc.xdc`.

## PS7 Peripheral Configuration (Preserved Zybo Z7-10 Preset)

- **SD0 (`XSDPS_0`, `0xE010_0000`):** Enabled on `MIO 40..45`, Card Detect on `MIO 47`, 50 MHz SDIO clock, `xilffs` FatFs in Vitis BSP.
- **USB0 (`XUSBPS_0`, `0xE000_2000`):** Enabled on `MIO 28..39` (ULPI to Microchip USB3320 PHY) + active-low PHY reset on `MIO 46` (`XGpioPs`). Because Vitis 2026.1 `xusbps` is Device-mode only, `software/src/zynq_ehci_kbd.c` implements a lightweight bare-metal ChipIdea EHCI Host + ULPI VBUS driver directly over `0xE000_2000`.
- **UART1 (`MIO 48..49`, 115200 baud):** Diagnostic logging of boot, SD library, chart/audio errors, FIFO underruns, and USB HID status.
- **DDR3 (`0x0010_0000`–`0x3FFF_FFFF`):** Holds PS code/static buffers and optional JTAG DDR3 dev staging (`"BSAU"` at `0x0FF0_0000`).

## Vivado Block Design (`system_design.bd`)

| Cell / IP | Address / Role | Status |
| --- | --- | --- |
| `processing_system7_0` | Zybo Z7-10 `part0` preset, 50 MHz `FCLK_CLK0`, `M_AXI_GP0`, `SD0`, `USB0`, `GPIO0`, `UART1` | Preserved |
| `axi_smc_0` | 3-master AXI SmartConnect (`v_tc_0`, `beat_sync_core_0`, `axi_bram_ctrl_0`) | Preserved |
| `beat_sync_core_0` (`beat_sync_bd_wrapper`) | `0x4000_0000` (4 KiB aperture; 256 B AXI4-Lite map), `button_i[3:0]`, `sw_i[3:0]`, HDMI video, SSM2603 audio | Extended |
| `axi_bram_ctrl_0` + `chart_bram_0` | `0x4200_0000` (64 KiB True Dual-Port BRAM, 4,096 × 16-byte BSYN records) | Preserved |
| `v_tc_0` | `0x43C0_0000` (64 KiB) | Preserved |
| `clk_wiz_0`, `rst_axi`, `rst_pixel`, `video_timing_0`, `rgb2dvi_0` | 74.25 MHz 720p60 HDMI TMDS output (vendored `rgb2dvi` v1.4) | Preserved |
