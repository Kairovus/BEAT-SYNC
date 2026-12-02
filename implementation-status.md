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

Exit criteria remain hardware-dependent: run both testbenches, synthesis,
implementation, and confirm 720p timing/HDMI output on the target monitor.

## Milestone 3 — XDC constraints and HDMI integration

Status: pending.

## Milestone 4 — Simulation, Vivado validation, and synthesis

Status: pending.

No bitstream has been generated, and no physical-board functionality is claimed.
