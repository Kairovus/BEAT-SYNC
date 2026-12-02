# Hardware simulation staging area

The Milestone 2 testbenches verify the 720p raster source and RGB2DVI
color-bar output:

- `tb_video_timing.vhd` checks reset, counters, sync, blanking, active-video,
  and field behavior against an independent reference raster.
- `tb_test_pattern.vhd` checks the eight color bars, timing pass-through,
  and blanking behavior.

Vivado XSim can run both testbenches with:

```text
vivado -mode batch -source vivado/run_milestone2_sim.tcl
```

The testbenches use VHDL-2008 and require Vivado XSim or another simulator
that supports `std.env.stop`. Add source files and testbenches to the Vivado
project before running the command.
