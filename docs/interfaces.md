# BEAT//SYNC Interfaces

Status: **implemented hardware/software contract** matching `rtl/beat_sync_axi_regs.vhd`, `rtl/beat_sync_core.vhd`, `software/include/beat_sync_regs.h`, and `software/include/bsyn_format.h`.

## Naming and Timing Conventions

- `_i` is an input, `_o` is an output.
- `clk_i` is the synchronous 50 MHz gameplay/AXI clock; `pixel_clk_i` is the 74.25 MHz HDMI pixel clock; `rst_i` / `pixel_rst_i` are active-high synchronous resets (`s_axi_aresetn` is active-low).
- Gameplay timestamps are unsigned 32-bit absolute milliseconds (`song_time_ms`) unless suffixed `_us` (64-bit microseconds).
- Lanes are ordered `[3:0]` with bit `0` = leftmost lane (`BTN0` / `D`) and bit `3` = rightmost lane (`BTN3` / `K`).
- All multi-byte AXI registers, menu ASCII words, and BSYN chart fields are little-endian.

## Implemented RTL Modules (`rtl/`)

| Entity | Key Ports | Role |
| --- | --- | --- |
| `beat_sync_axi_regs` | `S_AXI` (`ADDR_WIDTH=8`, 256 B), status/input ports, `kbd_lanes_o`, `kbd_connected_o`, `ui_mode_o`, `menu_*_o` | PS↔PL control, status, audio FIFO write, USB keyboard lane state, switch/button readback, and HDMI menu metadata |
| `input_controller` | `button_i[3:0]`, `button_level_o[3:0]`, `press_o[3:0]`, `release_o[3:0]` | 2-FF synchronizer, 5 ms per-lane debounce, and rising/falling edge detector (used for `BTN0..3` and `SW0..3`) |
| `song_clock` | `start_i`, `pause_i`, `stop_i`, `audio_sample_tick`, `sample_count_o[63:0]`, `time_us_o[63:0]`, `time_ms_o[31:0]` | Divider-free 48 kHz Bresenham sample-driven clock |
| `chart_reader` | BRAM Port B (`addr[13:0]`, `en`, `dout[31:0]`), valid/ready note stream, `chart_done_o` | 1-cycle-latency BRAM reader dispatching 16-byte BSYN records with 1024 ms lookahead |
| `note_controller` | Chart stream in, `hit_valid_i[3:0]`, `hit_miss_i[3:0]`, `miss_valid_o[3:0]`, `active_*_o`, `active_holding_o[3:0]`, `pool_*_o`, `pool_holding_o`, `all_empty_o` | 4×8 per-lane ring queues with hold-note sustain state, zero-length hold normalization, and `MISS_TAIL_MS = 120 ms` head/tail expiry |
| `hit_detector` | `song_time_ms_i`, `note_valid_i[3:0]`, `note_time_ms_i[127:0]`, `note_end_ms_i[127:0]`, `holding_i[3:0]`, `press_i[3:0]`, `release_i[3:0]`, `lane_judgments_o`, `lane_valid_o[3:0]`, `any_valid_o` | Parallel 4-lane chord-safe judge (`25/50/100/150 ms`) for tap presses, hold heads, and hold tail releases (early/late release outside `100 ms` → `J_MISS`) |
| `score_controller` | `lane_judgments_i`, `lane_valid_i[3:0]`, `score_o[31:0]`, `combo_o[15:0]`, `max_combo_o[15:0]` | Deterministic lane `0..3` score/combo accumulation (`300/200/100 + combo`) |
| `game_fsm` | `chart_ready_i`, `load_begin_i`, `load_commit_i`, `start_i`, `pause_i`, `resume_i`, `stop_i`, `song_done_i`, `state_o[2:0]` | 5-state gameplay FSM (`MENU`, `READY`, `PLAYING`, `PAUSED`, `RESULTS`) |
| `graphics_renderer` | `x_i`, `y_i`, syncs, `pool_*_i`, `pool_holding_i`, `button_level_i`, `ui_mode_i`, `menu_*_i`, `rgb_o[23:0]` | 74.25 MHz 720p RBG renderer (playfield, active-hold clamping at `JUDGE_Y`, HUD, and full-ASCII 5×7 Menu/Loading/Error overlay) |
| `audio_codec_tx` | `play_enable_i`, `judgment_*_i`, `pcm_fifo_*`, `ac_mclk/bclk/pblrc/pbdat/muten/scl/sda` | SSM2603 I2C init + 1024-sample BRAM PCM FIFO + hitsound synth/mixer + I2S master TX |

## PS–PL AXI4-Lite Register Map (`0x4000_0000`, 256 Bytes)

Base addresses come from Vitis `xparameters.h` (`XPAR_BEAT_SYNC_CORE_0_BASEADDR = 0x40000000`, `XPAR_AXI_BRAM_CTRL_0_BASEADDR = 0x42000000`).

| Offset | Name | Access | Bit Layout |
| ---: | --- | --- | --- |
| `0x00` | `CONTROL` | W (pulse) | `[0]` START, `[1]` PAUSE, `[2]` STOP, `[3]` LOAD_BEGIN, `[4]` LOAD_COMMIT |
| `0x04` | `STATUS` | R | `[2:0]` `game_fsm` state, `[3]` CHART_READY, `[4]` LOAD_BUSY, `[5]` LOAD_ERROR |
| `0x08` | `SONG_TIME_LO` | R | `song_time_us[31:0]` (atomically latches `HI` on read) |
| `0x0C` | `SONG_TIME_HI` | R | Latched `song_time_us[63:32]` |
| `0x10` | `CHART_COUNT` | RW | Note count supplied by PS prior to `LOAD_COMMIT` (validated `<= 4096`) |
| `0x14` | `AUDIO_LEVEL` | R | Diagnostic audio level |
| `0x18` | `SCORE` | R | Live 32-bit unsigned gameplay score |
| `0x1C` | `COMBO_INFO` | R | `[31:16]` `max_combo`, `[15:0]` current `combo` |
| `0x20` | `AUDIO_FIFO_DATA` | W | Packed stereo 16-bit signed PCM (`[31:16]` Right, `[15:0]` Left) |
| `0x24` | `AUDIO_FIFO_STATUS` | R | `[15:0]` FIFO count (`0..1024`), `[16]` full, `[17]` empty, `[18]` I2C `init_done`, `[19]` `init_err` |
| `0x28` | `KBD_LANES` | RW | `[3:0]` USB HID lane state (`D/F/J/K`), `[4]` USB keyboard connected flag |
| `0x2C` | `HW_INPUTS` | R / W1C | `[3:0]` debounced `BTN0..3`, `[7:4]` debounced `SW0..3`, `[11:8]` `BTN0..3` rising-edge latches (write `1` to clear), `[15:12]` merged `lane_level` |
| `0x30` | `MENU_CTRL` | RW | `[2:0]` `ui_mode` (`0=GAMEPLAY, 1=MENU, 2=LOADING, 3=ERROR`), `[7:4]` `selected_idx` (`0..15`), `[15:8]` `song_count`, `[19:16]` `error_code` (`0=NONE, 1=NO_SD, 2=NO_MANIFEST, 3=BAD_CHART, 4=NO_AUDIO, 5=SD_READ, 6=UNDERRUN`) |
| `0x34` | `MENU_TIME_INFO` | RW | `[15:12]` min tens, `[11:8]` min ones, `[7:4]` sec tens, `[3:0]` sec ones (BCD `MM:SS`) |
| `0x40`–`0x5C` | `MENU_TITLE[0..7]` | RW | 32 ASCII bytes packed little-endian (4 chars/word, space-padded) |
| `0x60`–`0x7C` | `MENU_ARTIST[0..7]` | RW | 32 ASCII bytes packed little-endian |
| `0x80`–`0x8C` | `MENU_DIFF[0..3]` | RW | 16 ASCII bytes packed little-endian |

### Chart Load & Level-Switch Handshake

1. PS sets `MENU_CTRL.ui_mode = LOADING`, writes `CONTROL = STOP | LOAD_BEGIN`, and closes any open SD audio file.
2. PS reads and validates the `.bsyn` buffer (header, exact length, IEEE CRC-32, lane/kind/timestamp/sort invariants) before writing BRAM.
3. PS copies `note_count` tightly packed 16-byte records (`4 × uint32_t` LE) into Chart BRAM starting at byte offset `0`.
4. PS writes `CHART_COUNT = header.note_count`, then `CONTROL = LOAD_COMMIT`, and polls `STATUS` until `LOAD_BUSY == 0` and `CHART_READY == 1` (aborting to `UI_MODE_ERROR` if `LOAD_ERROR == 1`).
5. PS opens the song's `.pcm` file, prefills the 64 KiB software ring and 512 samples in the PL audio FIFO, sets `MENU_CTRL.ui_mode = GAMEPLAY`, clears `HW_INPUTS` button latches, and writes `CONTROL = START`.

## Input Merge Contract (`beat_sync_core`)

- `lane_level[3:0] <= debounced_btn_level[3:0] or kbd_lanes[3:0]`
- Rising/falling edges on `lane_level` drive `hit_detector` (`press_i` / `release_i`) while `is_playing = '1'`.
- When no USB keyboard is connected (or on disconnect), `kbd_lanes = "0000"`, leaving onboard `BTN0..BTN3` unaffected.

## Video & Audio Interfaces

- **Video:** `video_timing` generates 1280×720@60 CEA-861 raster timing (`74.25 MHz`); `graphics_renderer` outputs 1-cycle-aligned RBG24 pixels to vendored Digilent `rgb2dvi` (video-only DVI/TMDS).
- **Audio:** PS streams 48,828 Hz 16-bit stereo PCM in 4 KiB FatFs chunks through a 64 KiB circular RAM buffer into the 1024-sample PL FIFO (`AUDIO_FIFO_DATA`); `audio_codec_tx` mixes song audio with decayed hitsounds to the Zybo SSM2603 `HPH OUT` jack.
