# Prioritized Task List

This list separates work that can be generated and checked in the repository from work that needs Vivado, Vitis, the official board files, or a physical Zybo Z7-10. Priority P0 is required before new gameplay RTL is expanded.

## P0 - Review and baseline

### AI/repository work

- Review and approve [architecture.md](architecture.md), [interfaces.md](interfaces.md), and [beatmap-format.md](beatmap-format.md).
- Freeze the first AXI register semantics and chart-load sequence.
- Add a Python unit-test harness for the existing converter and BSYN byte layout.
- Add a minimal four-key tap/hold fixture without copyrighted media.
- Add VHDL testbench skeletons and simulator-independent expected vectors.
- Record the chosen VHDL simulator and supported VHDL standard.

### Manual/hardware work

- Confirm the exact Zybo Z7-10 board revision and installed Vivado/Vitis versions.
- Confirm the board part, PS7 preset, and available Digilent board repository.
- Obtain the official Zybo Z7-10 Master XDC and board schematic; do not copy pin assignments from an unverified source.
- Confirm the intended monitor resolution and refresh rate.
- Confirm whether the first audio milestone is SSM2603 headphone/line output or another approved path.

## P1 - Make the software contract executable

### AI/repository work

- Implement timing-point/BPM extraction in the PS-side parser.
- Add header/record size assertions, CRC verification, and malformed-chart diagnostics.
- Separate parser, converter, and PS-loader responsibilities while preserving BSYN v1.
- Add golden-file tests for sorting, lane mapping, taps, holds, empty charts, and boundary times.

### Manual/hardware work

- Build a Vitis BSP with the actual PS configuration and FatFs support.
- Confirm SD-card boot/mount behavior on the target board.

## P1 - Make the PL primitives measurable

### AI/repository work

- Add testbenches for game timer accuracy, note scheduling, movement, debounce/press edges, early/perfect/late judgment, misses, scoring, combo, and FSM transitions.
- Resolve current prototype limitations: one active note per lane, provisional score formula, and external active-note inputs.
- Keep test-only stimulus, file I/O, and waveform helpers out of synthesizable RTL.

### Manual/hardware work

- Select the simulator and confirm its VHDL-2008 support.
- Review clock frequency assumptions against the PS and selected audio/video clocks.

## P2 - Integrate PS and PL

### AI/repository work

- Implement the AXI4-Lite register block and chart-reader handshake.
- Add AXI BRAM Controller/Block Memory Generator Tcl or block-design automation after the IP configuration is confirmed.
- Add a PS transfer test and a PL chart-load simulation.
- Add optional IRQ support only if status polling is inadequate.

### Manual/hardware work

- Configure the Zynq PS7, AXI interconnect, BRAM, and clocks in Vivado.
- Verify generated base-address macros and address-map assignments.
- Generate IP output products and export the hardware platform to Vitis.

## P2 - Video

### AI/repository work

- Add pixel timing/coordinate testbench coverage.
- Connect game state, score, combo, hit line, and note geometry to the renderer.
- Add only the graphics needed for a readable first play screen.

### Manual/hardware work

- Select and configure the video timing generator, AXI4-Stream to Video Out path if needed, and Digilent RGB2DVI IP.
- Confirm the physical Zybo Z7-10 revision and validate HDMI output against
  the official board schematic.
- Test the selected monitor and inspect synthesis/implementation timing.

## P3 - Audio and final hardware validation

### AI/repository work

- Implement the audio adapter interface and synchronization tests.
- Add SSM2603 codec-control/I2S RTL or software only after the board wiring and IP choice are confirmed.
- Investigate HDMI audio packetization as a separate deliverable with its own test plan.
- Add ILA probes and debug registers only where they answer a specific unresolved timing/transfer question.

### Manual/hardware work

- Validate codec reset/configuration and audible output on the board.
- Measure sample tick, gameplay time, video timing, and input latency.
- Verify HDMI audio independently; RGB2DVI video presence is not evidence of HDMI audio support.
- Run full synthesis, implementation, bitstream download, reset, SD, video, input, scoring, and audio tests.

## Explicitly not in the foundation stage

- No large gameplay RTL expansion.
- No generated XDC or guessed pin mappings.
- No AXI DMA until BRAM/CPU transfer measurements justify it.
- No claim that existing RTL simulates, synthesizes, or runs on hardware.
- No assumption that RGB2DVI carries audio.
