# BEAT//SYNC

BEAT//SYNC is a four-lane rhythm game for the Digilent Zybo Z7-10. The intended design uses the Zynq-7000 Processing System (PS) for file I/O and beatmap conversion, and Programmable Logic (PL) for deterministic gameplay timing, hit detection, scoring, and video generation.

## Current status

Video bring-up milestone verified (test pattern only); gameplay and chart loading remain scaffolding. The Zybo Z7-10 outputs the 1280×720 HDMI color-bar test pattern using the current diagnostic bitstream after fixing the active-low `aux_reset_in` tie-off and initializing PS7. Gameplay RTL, PS-to-PL chart loading, Vitis builds, audio output, and power-cycle persistence are not yet validated.

The foundation deliverables are:

- [Architecture](docs/architecture.md)
- [Implementation plan](docs/implementation-plan.md)
- [Module and PS-PL interfaces](docs/interfaces.md)
- [BSYN chart format](docs/beatmap-format.md)
- [Prioritized task list](docs/task-list.md)

## Existing scaffold

The active source paths are intentionally preserved for the existing Vivado project:

- `rtl/` contains the current VHDL prototype modules.
- `software/` contains the PS-side C loader headers and source.
- `tools/bsyn_convert.py` contains the current standard-library-only osu!mania converter.
- `vivado/` contains Tcl project helpers.
- `BEAT-SYNC.xpr` targets the `digilentinc.com:zybo-z7-10:part0:1.2` board part and the `xc7z010clg400-1` device.

The requested long-term organization is represented by the new `hardware/`, `assets/`, `scripts/`, and software staging directories. No source files were moved during the foundation stage because changing the existing Vivado source paths would be an architectural/project integration change.

## Development rules

- Do not parse `.osu` files in the FPGA.
- Keep gameplay timing and hit judgment in synthesizable VHDL.
- Treat board documentation, the official Zybo Z7-10 Master XDC, and the board schematic as the source of truth for hardware integration.
- Do not claim synthesis, simulation, HDMI audio, or hardware validation without evidence.
- Keep generated Vivado/Vitis output out of the hand-maintained source tree.

## Early use

The current converter can be invoked with a Python environment that has no third-party dependencies:

```text
python tools/bsyn_convert.py <input.osu> <output.bsyn>
```

It currently accepts four-key osu!mania charts and emits BSYN v1 records. The limitations and compatibility rules are documented in [docs/beatmap-format.md](docs/beatmap-format.md).

## Validation status

- **Simulation:** Milestone 2 VHDL-2008 testbenches pass in Vivado 2026.1 XSim for the 1280×720 raster (`video_timing`) and RGB color-bar generator (`test_pattern`):

```text
vivado -mode batch -source vivado/run_milestone2_sim.tcl
```

- **Hardware (video test pattern only):** The HDMI-only Zybo Z7-10 XDC is integrated, Vivado 2026.1 synthesis/implementation completes, and the physical board displays the 1280×720 color-bar test pattern over HDMI after tying `aux_reset_in` high and initializing PS7. This validates the volatile diagnostic video path only.
- **Not yet validated:** Gameplay RTL/simulation, AXI register and chart-memory integration, Vitis PS application build, audio output, and board behavior after a power cycle.

## Manual hardware work

Board revision confirmation, HDMI bring-up, codec/I2S validation,
synthesis/implementation timing closure, and physical controller/audio
testing require Vivado/Vitis and the target board. See
[docs/task-list.md](docs/task-list.md) for the separation between automatable
work and manual hardware actions.
