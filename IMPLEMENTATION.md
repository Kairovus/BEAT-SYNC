# BEAT//SYNC implementation scaffold

This file records the initial scaffold. The reviewed foundation contracts now live in [`docs/architecture.md`](docs/architecture.md), [`docs/interfaces.md`](docs/interfaces.md), [`docs/beatmap-format.md`](docs/beatmap-format.md), and [`docs/implementation-plan.md`](docs/implementation-plan.md).

This commit creates the first source scaffold for the architecture described in the project brief.

## What is implemented

- `rtl/input_controller.vhd`: two-flop synchronization, debounce, press/release edges for four buttons.
- `rtl/song_clock.vhd`: audio-sample-driven sample counter and microsecond song time.
- `rtl/game_fsm.vhd`: menu, ready, playing, paused, and results states.
- `rtl/hit_detector.vhd`: four-lane Perfect/Great/Good/Miss windows.
- `rtl/score_controller.vhd`: score, combo, and max-combo accumulator.
- `rtl/note_controller.vhd`: one active note per lane for the first prototype.
- `rtl/graphics_renderer.vhd`: direct 1280×720 lane, judgement-line, and note renderer.
- `rtl/beat_sync_core.vhd`: wiring example for the gameplay/video core.
- `software/`: Vitis/FatFs header validation and a minimal PS loader entry point.
- `tools/bsyn_convert.py`: standard-library-only osu!mania four-key converter.
- `vivado/add_rtl_sources.tcl`: adds VHDL files without inventing board constraints.

## Important prototype limits

- The note controller intentionally supports one active note per lane. Upgrade it to an active-note pool before dense charts.
- The renderer assumes the caller supplies pixel coordinates and active-video timing. Instantiate VTC/AXI4-Stream to Video Out/RGB2DVI in Vivado.
- HDMI audio is not implemented here. RGB2DVI is video-only; audio requires a verified HDMI TX subsystem or a separate custom data-island/TMDS implementation.
- `software/src/main.c` will not build until Vivado generates `XPAR_BEAT_SYNC_REGS_0_S00_AXI_BASEADDR` and the Vitis BSP provides FatFs/Xilinx headers.
- Milestone 3 adds HDMI-only constraints sourced from Digilent's Zybo-Z7 Master XDC. Physical board HDMI test-pattern output is verified (volatile diagnostic bitstream); full-board constraints, gameplay, and audio validation remain pending.

The scaffold is not a completed or hardware-validated game. Video timing and test-pattern testbenches pass, and the Zybo Z7-10 displays the 1280×720 HDMI test pattern after tying `aux_reset_in` high and initializing PS7, but there is no validated AXI register/chart-memory path, gameplay, audio output, Vitis build, or power-cycle persistence. See [`implementation-status.md`](implementation-status.md) and [`docs/task-list.md`](docs/task-list.md) for status and next work.

## First Vivado actions

1. Run `vivado/add_rtl_sources.tcl` with `BEAT-SYNC.xpr` open.
2. Add the Zybo Z7-10 PS7 board preset, enable DDR3L, SD0, QSPI, UART, GP0, HP0, FCLK_CLK0, and IRQ_F2P.
3. Add SmartConnect, AXI BRAM Controller, Block Memory Generator, Clocking Wizard, Processor System Reset, VTC, AXI4-Stream to Video Out, and Digilent RGB2DVI.
4. Add the exact board XDC and run synthesis before adding DMA or HDMI audio.
