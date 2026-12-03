# BEAT//SYNC Hardware Implementation Status

Target: Digilent Zybo Z7-10, XC7Z010CLG400-1.  Vivado: 2026.1.  Existing project: `BEAT-SYNC.xpr`.

## Milestone 1 — Block Design and IP configuration

Status: complete.  The existing `system_design.bd` was extended in place; no new project was created.

- Preserved the Zybo `part0` PS7 board preset, PS FCLK0 at 50 MHz, and M_AXI_GP0.
- Configured Clocking Wizard 6.0 for 50 MHz input and 74.25 MHz output.
- Added Processor System Reset 5.0 for control and pixel clock domains, VTC 6.2, Digilent RGB2DVI 1.4, SmartConnect 1.0, reset polarity logic, and tie-off IP.
- Configured VTC for the 720p mode and RGB2DVI for its internal PLL (`kGenerateSerialClk=true`, `kClkRange=2`).
- Connected PS GP0 to VTC control through SmartConnect; Vivado assigned the VTC 64 KiB segment at `0x43C00000`.
- Externalized VTC timing, RGB video input, and HDMI TMDS interfaces as intentional milestone-1 boundaries.  Milestone 2 replaces the temporary video boundaries with the VHDL video source; milestone 3 adds explicit TMDS_33 constraints.
- `validate_bd_design` completed without errors and `save_bd_design` saved the changes.

Warnings observed:

- Four critical warnings report negative DDR DQS-to-clock delay parameters from the preserved Zybo board preset (`-0.050`, `-0.044`, `-0.035`, `-0.100`).  They were not changed; investigate against the board preset before claiming DDR hardware stability.
- Vivado 2026.1 recommends migrating `xlconstant` and `util_vector_logic` instances to inline HDL.  The current IPs remain supported in this project, but the deprecation warning is retained for follow-up.

## Milestone 2 — HDMI video timing and test pattern

Status: repository sources and Vivado block-design integration complete;
physical-board validation pending.

- Existing repository sources now provide `video_timing.vhd` and
  `test_pattern.vhd` for the 1280×720 progressive raster and RBG-packed
  RGB2DVI data.
- Milestone-2 block-design automation removes the temporary external timing
  and RGB boundaries, instantiates both VHDL modules, and connects the raster
  directly to RGB2DVI.
- Focused VHDL-2008 testbenches cover the raster counter, sync/blanking,
  color bars, timing pass-through, and reset behavior.
- Vivado 2026.1 XSim passes both committed VHDL-2008 testbenches.
- The block design validates after integration and is saved in
  `system_design.bd`.

Remaining hardware-dependent criteria are implementation timing closure and
confirming 720p HDMI output on the target monitor.

## Milestone 3 — XDC constraints and HDMI integration

Status: HDMI constraints integrated and synthesis validated; physical-board
validation pending.

- Added the HDMI TX pin map and `TMDS_33` I/O standard from Digilent's
  official Zybo-Z7 Master XDC for the compatible Zybo Z7-10.
- `vivado/03_integrate_hdmi_constraints.tcl` adds the XDC to the active
  project, generates the BD wrapper, synthesizes the design, and asserts all
  eight HDMI top-level port assignments.
- The latest Vivado 2026.1 synthesis completed with zero errors and zero
  critical warnings. It reported 26 warnings, including an unresolved
  block-design physical-port mapping and unconnected optional/unused ports.
- The first hardware test used the generated bitstream but showed "No Signal"
  after programming the FPGA through Vivado Hardware Manager only. The video
  clock depends on PS7 FCLK_CLK0; initialize the PS7 (`ps7_init` and
  `ps7_post_config`) before treating this as an HDMI pin-map failure.

## Milestone 4 — Simulation, Vivado validation, and synthesis

Status: simulation, routing, and bitstream generation complete; HDMI hardware
validation failed pending PS7 initialization.

- Both standalone XSim testbenches pass: video timing counters/sync/blanking/
  reset, and test-pattern color bars/blanking/timing pass-through.
- Fixed the simulation runners by removing a redundant `run all` that
  otherwise kept Vivado open after each testbench had stopped.
- Vivado implementation routed successfully and generated
  `BEAT-SYNC.runs/impl_1/system_design_wrapper.bit` on 2026-12-03. The routed
  timing report shows 0 failing synchronous endpoints (WNS 4.969 ns); HDMI
  output delays are not constrained, and the methodology report flags two
  clock-definition issues that should be reviewed before signoff.
- The XDC maps all eight HDMI pins to `TMDS_33`. The placed-I/O report
  confirms the assignments in bank 35, whose VCCO is 3.3 V.
- The first board test used Vivado Hardware Manager's FPGA-only programming
  flow. Since the pixel clock is derived from PS7 FCLK_CLK0, run PS7
  initialization before retesting the HDMI output.
- The current video source is a test pattern, not gameplay.
