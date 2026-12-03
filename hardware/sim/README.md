# Hardware simulation staging area

## Video testbenches (Milestone 2)

- `tb_video_timing.vhd` checks reset, counters, sync, blanking, active-video,
  and field behavior against an independent reference raster.
- `tb_test_pattern.vhd` checks the eight color bars, timing pass-through,
  and blanking behavior.

Run with Vivado XSim:

```text
vivado -mode batch -source vivado/run_milestone2_sim.tcl
```

## Gameplay & full-core testbenches

- `tb_hit_detector.vhd` checks single-lane timing windows (early/late
  Perfect/Great/Good/Miss boundaries and out-of-window ignore), 2/3/4-lane
  simultaneous chords, and unsigned timestamps above 2^31 ms.
- `tb_gameplay_chords.vhd` checks `song_clock` us/ms accumulation and
  pause/resume/stop, plus integrated `note_controller` + `hit_detector` +
  `score_controller` chord clearing, deterministic scoring, mixed hit+miss
  chords, and single-cycle miss expiry.
- `tb_beat_sync_core.vhd` runs an end-to-end simulation of the full PL core:
  AXI4-Lite register handshake (valid + over-capacity error), synchronous BRAM
  chart reading, pooled note scheduling, debounced single/chord/hold hits,
  auto-miss combo reset, `STATE_RESULTS` transition, AXI telemetry readback,
  and RBG-packed `graphics_renderer` pixel checks.

Run with Vivado XSim:

```text
vivado -mode batch -source vivado/run_gameplay_sim.tcl
```

All testbenches use VHDL-2008 and require Vivado XSim or another simulator
that supports `std.env.stop`.
