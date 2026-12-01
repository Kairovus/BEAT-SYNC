# BEAT//SYNC Implementation Plan

This plan keeps the project simulation-first and separates automatable RTL/software work from board-dependent work. No phase should silently change a reviewed interface; changes must update [interfaces.md](interfaces.md) and the relevant testbench/documentation.

## Phase 0 - Foundation and contract review

Status: documentation created; review pending.

Deliverables:

- PS/PL architecture and clock-domain decisions.
- Module interfaces and provisional AXI register map.
- BSYN v1 binary format, byte order, CRC scope, and unsupported features.
- Repository staging directories without duplicating or moving the existing Vivado sources.
- Prioritized AI/manual task split.

Exit criteria: architecture, interfaces, and format are reviewed and any changes are recorded before new gameplay RTL is added.

## Phase 1 - Software chart pipeline

Dependencies: Phase 0 review.

Work:

- Split parser responsibilities from the current converter without changing the BSYN v1 wire contract.
- Parse `[General]`, `[Metadata]`, `[Difficulty]`, `[TimingPoints]`, and `[HitObjects]` with explicit validation.
- Expose timing points/BPM to software callers even though v1 PL scheduling uses absolute note times.
- Add unit tests for four-key mapping, taps, holds, sorting, malformed fields, UTF-8 audio names, and CRC/header round trips.
- Add deterministic fixture charts under `assets/charts/` and keep copyrighted songs out of the repository.

Exit criteria: a known `.osu` fixture converts to a byte-for-byte checked BSYN fixture, and invalid input fails with an actionable error.

## Phase 2 - RTL primitives and simulation harness

Dependencies: Phase 0 interface review; simulator/toolchain availability.

Work:

- Define canonical interfaces for timer, scheduler, movement, hit detection, score, FSM, and renderer.
- Add focused testbenches for timer accuracy, button synchronization/debounce, early/perfect/late judgment, misses, score/combo, and FSM transitions.
- Resolve current prototype issues before integration, including note selection semantics and width/overflow assumptions.
- Keep all RTL synthesizable; put file I/O, assertions requiring simulator-only features, and waveform helpers in testbench code.

Exit criteria: each primitive has a repeatable simulation test with documented expected results.

## Phase 3 - Chart storage and PS-PL control

Dependencies: Phase 1 BSYN reader; Phase 2 interfaces; manual Vivado IP selection.

Work:

- Create the minimal AXI4-Lite register block described in [interfaces.md](interfaces.md).
- Add AXI BRAM Controller plus Block Memory Generator for the note-record region.
- Implement the PL chart reader and scheduler ready/valid handshake.
- Extend the PS loader from header-only validation to CRC validation and record transfer.
- Add a simulation model/testbench for chart loading, start, pause, stop, status, and song-time readback.

Exit criteria: a simulated chart can be loaded and consumed in order without text parsing in PL.

## Phase 4 - Integrated gameplay

Dependencies: Phase 3 chart path.

Work:

- Replace the one-active-note-per-lane prototype with a bounded active-note pool or a formally documented chart-density limit.
- Implement hold-note press, sustain, release, and miss semantics.
- Connect judgment events to score/combo and game-state transitions.
- Add randomized and boundary-condition simulation for simultaneous notes, lane conflicts, pause/resume, counter wrap, and end-of-chart behavior.

Exit criteria: integrated gameplay simulation passes a deterministic reference chart and reports score/combo/judgment results.

## Phase 5 - Video timing and graphics

Dependencies: Phase 4 gameplay events; manual video mode selection.

Work:

- Choose and configure the 720p60 or reviewed target timing.
- Add pixel-clock generation and timing/active-video logic.
- Connect lane/note renderer, hit line, game state, score, and combo overlays.
- Add graphics timing simulation and at least one frame-level regression check.
- Run synthesis/timing analysis before adding decorative effects.

Exit criteria: simulated timing is correct and the renderer meets the selected pixel-clock timing constraints.

## Phase 6 - Audio adapter

Dependencies: Phase 4 gameplay clock contract; manual board/audio decision.

Work:

- Implement the abstract sample interface and sample-tick synchronization.
- Bring up the SSM2603 codec path first if the board documentation and selected IP flow support it.
- Keep audio buffering/prefetch independent from chart scheduling.
- Investigate a verified HDMI audio transmitter/data-island implementation separately; do not couple it to RGB2DVI assumptions.

Exit criteria: audio sample timing is measured and correlated with the gameplay timer on hardware or a validated simulation model.

## Phase 7 - Hardware integration and validation

Dependencies: Phases 3-6; official board files and Master XDC.

Work:

- Configure the Zynq PS7 board preset and clocks in Vivado.
- Add only the required IP cores and generate output products.
- Import the exact board XDC after verifying the Zybo Z7-10 revision.
- Synthesize, implement, inspect timing/utilization, and generate the bitstream.
- Build the Vitis application with the generated BSP and test SD, controls, video, audio, and reset behavior.
- Use ILA only for targeted timing/transfer diagnosis.

Exit criteria: the board runs a known chart with measured timing, responsive input, correct score/combo, stable video, and the selected audio path.

## Dependency summary

```text
Foundation review
      |
      +--> Software parser/converter tests
      |
      +--> RTL primitive testbenches
                |
                +--> AXI + BRAM chart path
                              |
                              +--> Integrated gameplay
                                          |
                                          +--> Video
                                          |
                                          +--> Audio adapter
                                                        |
                                                        +--> Board validation
```
