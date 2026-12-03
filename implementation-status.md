# BEAT//SYNC Hardware Implementation Status

Target: Digilent Zybo Z7-10, XC7Z010CLG400-1.  Vivado: 2026.1.  Existing project: `BEAT-SYNC.xpr`.

## Milestone 1 — Block Design and IP configuration

Status: complete.  The existing `system_design.bd` was extended in place; no new project was created.

- Preserved the Zybo `part0` PS7 board preset, PS FCLK0 at 50 MHz, and M_AXI_GP0.
- Configured Clocking Wizard 6.0 for 50 MHz input and 74.25 MHz output.
- Added Processor System Reset 5.0 for control and pixel clock domains, VTC 6.2, Digilent RGB2DVI 1.4, SmartConnect 1.0, reset polarity logic, and tie-off IP.
- Tied active-low `aux_reset_in` high (`tie_high`) and active-high `mb_debug_sys_rst` low (`tie_low`) on both `rst_axi` and `rst_pixel`, with post-validation checks in `vivado/01_block_design.tcl`.
- Configured VTC for the 720p mode and RGB2DVI for its internal PLL (`kGenerateSerialClk=true`, `kClkRange=2`).
- Connected PS GP0 to VTC control through SmartConnect; Vivado assigned the VTC 64 KiB segment at `0x43C00000`.
- Externalized VTC timing, RGB video input, and HDMI TMDS interfaces as intentional milestone-1 boundaries.  Milestone 2 replaces the temporary video boundaries with the VHDL video source; milestone 3 adds explicit TMDS_33 constraints.
- `validate_bd_design` completed without errors and `save_bd_design` saved the changes.

Warnings observed:

- Four critical warnings report negative DDR DQS-to-clock delay parameters from the preserved Zybo board preset (`-0.050`, `-0.044`, `-0.035`, `-0.100`).  They were not changed; investigate against the board preset before claiming DDR hardware stability.
- Vivado 2026.1 recommends migrating `xlconstant` and `util_vector_logic` instances to inline HDL.  The current IPs remain supported in this project, but the deprecation warning is retained for follow-up.

## Milestone 2 — HDMI video timing and test pattern

Status: complete for the diagnostic video test-pattern path (simulation and physical-board HDMI display verified).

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
- Physical Zybo Z7-10 testing confirms 720p color-bar HDMI output after the
  `aux_reset_in` polarity fix and PS7 initialization. This validates the
  volatile diagnostic video path only (no gameplay, chart loading, or audio).

## Milestone 3 — XDC constraints and HDMI integration

Status: HDMI constraints integrated, synthesized, and confirmed on the Zybo Z7-10 for the test-pattern video path.

- Added the HDMI TX pin map and `TMDS_33` I/O standard from Digilent's
  official Zybo-Z7 Master XDC for the compatible Zybo Z7-10.
- `vivado/03_integrate_hdmi_constraints.tcl` adds the XDC to the active
  project, generates the BD wrapper, synthesizes the design, and asserts all
  eight HDMI top-level port assignments.
- The latest Vivado 2026.1 synthesis completed with zero errors and zero
  critical warnings. It reported 26 warnings, including an unresolved
  block-design physical-port mapping and unconnected optional/unused ports.
- Root cause of the initial "No Signal" board test: `proc_sys_reset`
  `aux_reset_in` is active-low (`C_AUX_RESET_HIGH=0`) and had been tied low,
  holding reset asserted, alongside missing PS7 initialization (`ps7_init` /
  `ps7_post_config`) needed for PS7 `FCLK_CLK0`. Tying `aux_reset_in` high and
  initializing PS7 resolved the issue and produced the HDMI test pattern.

## Milestone 4 — Simulation, Vivado validation, and synthesis

Status: video-only simulation, routing, bitstream generation, and volatile
board HDMI test-pattern display complete; gameplay, audio, Vitis build, and
power-cycle persistence remain unvalidated.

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
- Board testing confirmed the 1280×720 color-bar test pattern over HDMI after
  fixing `aux_reset_in` (`tie_high`) and running PS7 initialization.
- Verified scope is strictly video test-pattern output from a volatile
  diagnostic bitstream: gameplay RTL, PS-to-PL chart loading, Vitis
  application build, audio output, and power-cycle boot behavior are not yet
  validated.

## Milestone 5 — Full Gameplay Core Integration, Bitstream, and Vitis PS Build

Status: RTL simulation, BD integration, bitstream, `.xsa` export, and Vitis
2026.1 bare-metal ELF build complete; physical board gameplay test pending.

- Integrated `beat_sync_core_0` (`rtl/beat_sync_bd_wrapper.v` + VHDL-2008 core
  with 50 MHz -> 74.25 MHz VSYNC CDC snapshot bridge), `axi_bram_ctrl_0`, and
  64 KiB True Dual-Port `chart_bram_0` into `system_design.bd` via
  `vivado/05_integrate_gameplay_core.tcl`.
- Vendored Digilent `rgb2dvi` v1.4 sources locally under `hardware/ip/rgb2dvi/`
  so the project builds with zero locked IPs and no external IP repo dependency.
- Added official Zybo Z7-10 onboard button constraints (`BTN0..BTN3` = `K18`,
  `P16`, `K19`, `Y16`, `LVCMOS33`) from Digilent `part0_pins.xml` in
  `hardware/constraints/zybo_z7_10_buttons.xdc`, plus CDC constraints in
  `hardware/constraints/beat_sync_cdc.xdc`.
- Assigned AXI map: `beat_sync_core_0` at `0x40000000` (4 KiB),
  `axi_bram_ctrl_0` at `0x42000000` (64 KiB), `v_tc_0` at `0x43C00000` (64 KiB).
- Vivado 2026.1 XSim passes all 5 VHDL-2008 testbenches (`tb_video_timing`,
  `tb_test_pattern`, `tb_hit_detector`, `tb_gameplay_chords`,
  `tb_beat_sync_core` dual-clock 50 MHz / 74.25 MHz).
- Vivado 2026.1 Global synthesis, placement, routing, `write_bitstream`, and
  `write_hw_platform` produced `BEAT-SYNC.runs/impl_1/system_design_wrapper.bit`
  and `BEAT-SYNC.xsa`. Post-route timing: `clk_fpga_0` WNS `+1.705 ns` (0
  failing endpoints), inter-clock CDC 0 failing endpoints, WHS `+0.022 ns`,
  `clk_out1` (74.25 MHz) WNS `-0.330 ns` across 42 endpoints in VBLANK prep
  (follow-up: add one pipeline register to `p1_head_delta` for full >0 ns signoff).
- Vitis 2026.1 built `vitis_ws/beat_sync_app/build/beat_sync_app.elf` (with
  `xilffs` FatFs and embedded `demo_4k.bsyn` fallback) with zero warnings.
- Launch on physical Zybo Z7-10 via JTAG with `xsdb scripts/run_on_zybo.tcl`.
  Physical gameplay test, audio output, and non-volatile boot remain pending.
