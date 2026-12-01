# BEAT//SYNC Interfaces

Status: proposed contract for review. Interfaces marked `existing` describe the current scaffold. Interfaces marked `planned` are not yet implemented and must not be treated as completed functionality.

## Naming and timing conventions

- `_i` is an input, `_o` is an output.
- `clk_i` is the synchronous clock for a module; `rst_i` is active-high synchronous reset unless a module explicitly documents otherwise.
- Gameplay time is an unsigned absolute time in milliseconds unless the signal name ends in `_us`.
- `valid` means the payload is meaningful. A `ready` signal may be added only where the producer can safely stall.
- Buttons are lane ordered `[3:0]`, with lane 0 corresponding to the leftmost chart lane.
- All multi-byte PS/PL register and chart fields are little-endian.

## Existing RTL interfaces

These entities are present in the current root `rtl/` scaffold:

| Entity | Important ports | Current role | Status |
| --- | --- | --- | --- |
| `input_controller` | `button_i[3:0]`, `button_level_o[3:0]`, `press_o[3:0]`, `release_o[3:0]` | Synchronize, debounce, and edge-detect buttons | Existing prototype |
| `song_clock` | `start_i`, `pause_i`, `stop_i`, `audio_sample_tick`, `sample_count_o[63:0]`, `time_us_o[63:0]` | Sample-driven song clock | Existing prototype; planned `game_timer` contract |
| `hit_detector` | `song_time_ms_i[31:0]`, `note_valid_i[3:0]`, packed note times, `press_i[3:0]`, `judgment_o`, `lane_o[1:0]`, `valid_o` | Combinational judgment selection | Existing prototype |
| `score_controller` | `judgment_i`, `judgment_valid_i`, `score_o[31:0]`, `combo_o[15:0]`, `max_combo_o[15:0]` | Score and combo accumulation | Existing prototype |
| `game_fsm` | `start_i`, `pause_i`, `resume_i`, `song_done_i`, `state_o[2:0]` | Menu/ready/playing/paused/results state | Existing prototype |
| `note_controller` | chart note input, hit input, active note outputs | One active note per lane | Prototype limitation; not the final scheduler |
| `graphics_renderer` | pixel coordinates, active video, song time, packed active notes, `rgb_o[23:0]` | Direct RGB lane/note renderer | Existing prototype; no timing generator |
| `beat_sync_core` | wrapper-like composition of the above | Wiring example | Not a complete PS/PL top level |

The current core passes active notes into the hit detector and renderer from external ports. The planned chart reader/scheduler must replace those temporary ports after the contract is reviewed.

## Planned gameplay module contracts

### `game_timer`

```text
clk_i              : input  clock
rst_i              : input  synchronous reset
run_i              : input  start/run request
pause_i            : input  pause request
stop_i             : input  reset-to-zero request
audio_sample_tick_i: input  one-cycle tick at the configured sample rate
time_us_o          : output unsigned(63 downto 0)
time_ms_o          : output unsigned(31 downto 0), derived from time_us_o
running_o          : output status
```

The timer must define whether a control request takes effect on the same or next clock edge and must preserve bounded accumulated error for the configured sample rate.

### `note_scheduler`

```text
clk_i              : input
rst_i              : input
song_time_ms_i     : input unsigned(31 downto 0)
chart_valid_i      : input, next chart record is available
chart_ready_o      : output, scheduler can accept a chart record
chart_start_ms_i   : input unsigned(31 downto 0)
chart_end_ms_i     : input unsigned(31 downto 0)
chart_lane_i       : input unsigned(1 downto 0)
chart_kind_i       : input, 0 tap / 1 hold
chart_last_i       : input, end-of-chart marker or derived count boundary
active_valid_o     : output, active-note slots
active_start_ms_o  : output packed active start times
active_end_ms_o    : output packed active end times
active_lane_o      : output packed lane data, if the pool is not lane-indexed
active_kind_o      : output packed note kinds
note_miss_o        : output one-cycle miss event with lane/note identity
```

The final active-note pool size is a reviewed resource/throughput parameter. The current one-note-per-lane behavior is not sufficient for dense charts.

### `note_movement`

```text
song_time_ms_i     : input
active_valid_i     : input active-note set
active_start_ms_i  : input note start times
travel_ms_g        : generic or registered gameplay parameter
position_o         : output lane-local render position and visibility
```

Movement is a pure time-to-geometry function and must not alter gameplay time or judgment state.

### `hit_detector`

```text
clk_i              : input, if the accepted event is registered
rst_i              : input
song_time_ms_i     : input
active_note_i      : input active note set
press_i[3:0]       : input one-cycle debounced press events
release_i[3:0]     : input one-cycle release events for holds
window generics    : perfect/great/good/miss thresholds in ms
judgment_o         : output enum/code
judgment_lane_o    : output unsigned(1 downto 0)
judgment_note_id_o : output note identity or active-slot identity
judgment_valid_o   : output one-cycle accepted judgment
```

For simultaneous presses, arbitration order and whether multiple notes can be accepted in one clock must be explicitly tested. A miss must be emitted once, not every clock after the miss window.

### `score_manager`

```text
judgment_i         : input judgment code
judgment_valid_i   : input one-cycle event
score_o            : output unsigned(31 downto 0)
combo_o            : output unsigned(15 downto 0)
max_combo_o        : output unsigned(15 downto 0)
accuracy_sum_o     : output implementation-defined fixed-point accumulator
judgment_counts_o  : output counters for UI/status
```

The score formula and overflow behavior must be fixed before hardware validation. The current prototype adds the previous combo to non-miss points; that is provisional.

## PS-PL AXI4-Lite register map

The addresses below match `software/include/beat_sync_regs.h`. The register block is planned; the generated base address must come from Vivado and must not be hardcoded in the repository.

| Offset | Name | Access | Meaning |
| ---: | --- | --- | --- |
| `0x00` | `CONTROL` | W | bit 0 start, bit 1 pause, bit 2 stop; pulse semantics to be confirmed in RTL |
| `0x04` | `STATUS` | R | game state, chart/load/error flags; bit allocation to be frozen with the AXI block |
| `0x08` | `SONG_TIME_LO` | R | lower 32 bits of song time in microseconds |
| `0x0C` | `SONG_TIME_HI` | R | upper 32 bits of song time in microseconds |
| `0x10` | `CHART_COUNT` | RW during load | note count supplied by PS and reported after commit |
| `0x14` | `AUDIO_LEVEL` | R or optional | diagnostic/sample level; not required for gameplay correctness |

The status bit allocation, chart commit sequence, and optional interrupt register are intentionally unresolved until the custom AXI-Lite block is implemented and simulated. The first version may use polling only.

## Chart BRAM interface

The PS validates the 64-byte BSYN header and CRC, then writes only the fixed-size 16-byte note records to chart BRAM. The PL chart reader consumes records in ascending record index. In v1:

- record 0 begins at BRAM byte offset 0;
- record stride is 16 bytes;
- `CHART_COUNT` bounds reads;
- lane is 0-3;
- `start_ms` and `end_ms` are absolute song times;
- the PS must finish the copy before asserting the start command;
- a future double-buffered loader may add bank/commit registers without changing note record layout.

## Video interface

The renderer contract is currently coordinate-based:

```text
pixel_x_i[11:0], pixel_y_i[10:0] : current pixel coordinate
active_video_i                  : 1 when the coordinate is visible
rgb_o[23:0]                     : RGB888 pixel
```

The timing generator/video subsystem owns sync, blanking, and pixel-clock generation. If the renderer is changed to AXI4-Stream, the stream width, `tuser` frame marker, `tlast`, and `tready` behavior must be documented before the change.

## Audio interface

Gameplay depends only on an abstract sample tick and, later, a sample stream contract. The physical adapter owns codec configuration, I2S framing, buffering, and output pins. This keeps SSM2603 bring-up and any later HDMI-audio implementation out of gameplay logic.
