library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.beat_sync_pkg.all;

-- Per-lane pooled note scheduler (NOTES_PER_LANE = 8 active notes per lane = 32 total).
-- Because BSYN v1 records arrive sorted by start_ms, the head entry in each lane ring
-- is always the earliest active target note for hit_detector, while the full pool is
-- exposed to graphics_renderer for multi-note scrolling and hold-body rendering.
entity note_controller is
  generic (
    MISS_TAIL_MS : natural := 120
  );
  port (
    clk_i                 : in  std_logic;
    rst_i                 : in  std_logic;
    clear_i               : in  std_logic := '0';
    song_time_ms_i        : in  unsigned(31 downto 0);
    chart_note_valid_i    : in  std_logic;
    chart_note_start_ms_i : in  unsigned(31 downto 0);
    chart_note_end_ms_i   : in  unsigned(31 downto 0);
    chart_note_lane_i     : in  unsigned(1 downto 0);
    chart_note_kind_i     : in  std_logic;
    chart_note_ready_o    : out std_logic;
    hit_valid_i           : in  std_logic_vector(NUM_LANES - 1 downto 0);
    hit_miss_i            : in  std_logic_vector(NUM_LANES - 1 downto 0) := (others => '0');
    miss_valid_o          : out std_logic_vector(NUM_LANES - 1 downto 0);
    -- Front (earliest) active note per lane for hit_detector
    active_valid_o        : out std_logic_vector(NUM_LANES - 1 downto 0);
    active_start_ms_o     : out unsigned(NUM_LANES * 32 - 1 downto 0);
    active_end_ms_o       : out unsigned(NUM_LANES * 32 - 1 downto 0);
    active_hold_o         : out std_logic_vector(NUM_LANES - 1 downto 0);
    active_holding_o      : out std_logic_vector(NUM_LANES - 1 downto 0);
    -- Full active note pool for graphics_renderer
    pool_valid_o          : out pool_valid_t;
    pool_start_ms_o       : out pool_times_t;
    pool_end_ms_o         : out pool_times_t;
    pool_hold_o           : out pool_hold_t;
    pool_holding_o        : out pool_hold_t;
    all_empty_o           : out std_logic
  );
end entity;

architecture rtl of note_controller is
  type ptr_array_t is array (0 to NUM_LANES - 1) of natural range 0 to NOTES_PER_LANE - 1;
  type cnt_array_t is array (0 to NUM_LANES - 1) of natural range 0 to NOTES_PER_LANE;

  signal slot_valid    : pool_valid_t := (others => (others => '0'));
  signal slot_hold     : pool_hold_t  := (others => (others => '0'));
  signal slot_holding  : pool_hold_t  := (others => (others => '0'));
  signal slot_start_ms : pool_times_t := (others => (others => (others => '0')));
  signal slot_end_ms   : pool_times_t := (others => (others => (others => '0')));
  signal head_ptr      : ptr_array_t  := (others => 0);
  signal tail_ptr      : ptr_array_t  := (others => 0);
  signal lane_count    : cnt_array_t  := (others => 0);
  signal lane_holding  : std_logic_vector(NUM_LANES - 1 downto 0) := (others => '0');
  signal miss_reg      : std_logic_vector(NUM_LANES - 1 downto 0) := (others => '0');
begin
  process (clk_i)
    variable v_head       : ptr_array_t;
    variable v_tail       : ptr_array_t;
    variable v_cnt        : cnt_array_t;
    variable push_lane    : natural range 0 to NUM_LANES - 1;
    variable expire_limit : unsigned(32 downto 0);
    variable song_ext     : unsigned(32 downto 0);
  begin
    if rising_edge(clk_i) then
      if rst_i = '1' or clear_i = '1' then
        slot_valid    <= (others => (others => '0'));
        slot_hold     <= (others => (others => '0'));
        slot_holding  <= (others => (others => '0'));
        slot_start_ms <= (others => (others => (others => '0')));
        slot_end_ms   <= (others => (others => (others => '0')));
        head_ptr      <= (others => 0);
        tail_ptr      <= (others => 0);
        lane_count    <= (others => 0);
        lane_holding  <= (others => '0');
        miss_reg      <= (others => '0');
      else
        miss_reg <= (others => '0');
        v_head   := head_ptr;
        v_tail   := tail_ptr;
        v_cnt    := lane_count;
        song_ext := '0' & song_time_ms_i;

        -- 1. Advance active front notes (hold sustain, hit/release pop, or expiry miss).
        for lane in 0 to NUM_LANES - 1 loop
          if v_cnt(lane) > 0 then
            if lane_holding(lane) = '1' then
              expire_limit := ('0' & slot_end_ms(lane)(v_head(lane))) + to_unsigned(MISS_TAIL_MS, 33);
              if hit_valid_i(lane) = '1' then
                -- Hold tail released (judged by hit_detector): pop note and exit hold state.
                slot_valid(lane)(v_head(lane))   <= '0';
                slot_holding(lane)(v_head(lane)) <= '0';
                lane_holding(lane)               <= '0';
                if v_head(lane) = NOTES_PER_LANE - 1 then
                  v_head(lane) := 0;
                else
                  v_head(lane) := v_head(lane) + 1;
                end if;
                v_cnt(lane) := v_cnt(lane) - 1;
              elsif song_ext > expire_limit then
                -- Hold over-held past end_ms + MISS_TAIL_MS: auto-miss and pop note.
                slot_valid(lane)(v_head(lane))   <= '0';
                slot_holding(lane)(v_head(lane)) <= '0';
                lane_holding(lane)               <= '0';
                if v_head(lane) = NOTES_PER_LANE - 1 then
                  v_head(lane) := 0;
                else
                  v_head(lane) := v_head(lane) + 1;
                end if;
                v_cnt(lane)    := v_cnt(lane) - 1;
                miss_reg(lane) <= '1';
              end if;
            else
              expire_limit := ('0' & slot_start_ms(lane)(v_head(lane))) + to_unsigned(MISS_TAIL_MS, 33);
              if hit_valid_i(lane) = '1' then
                if slot_hold(lane)(v_head(lane)) = '1' and hit_miss_i(lane) = '0' then
                  -- Hold head hit (PERFECT/GREAT/GOOD): keep slot active until tail release.
                  lane_holding(lane)               <= '1';
                  slot_holding(lane)(v_head(lane)) <= '1';
                else
                  -- Tap hit or hold head MISS: pop note immediately.
                  slot_valid(lane)(v_head(lane))   <= '0';
                  slot_holding(lane)(v_head(lane)) <= '0';
                  if v_head(lane) = NOTES_PER_LANE - 1 then
                    v_head(lane) := 0;
                  else
                    v_head(lane) := v_head(lane) + 1;
                  end if;
                  v_cnt(lane) := v_cnt(lane) - 1;
                end if;
              elsif song_ext > expire_limit then
                slot_valid(lane)(v_head(lane))   <= '0';
                slot_holding(lane)(v_head(lane)) <= '0';
                if v_head(lane) = NOTES_PER_LANE - 1 then
                  v_head(lane) := 0;
                else
                  v_head(lane) := v_head(lane) + 1;
                end if;
                v_cnt(lane)    := v_cnt(lane) - 1;
                miss_reg(lane) <= '1';
              end if;
            end if;
          end if;
        end loop;

        -- 2. Push incoming scheduled note into its target lane ring if space is available.
        push_lane := to_integer(chart_note_lane_i);
        if chart_note_valid_i = '1' and lane_count(push_lane) < NOTES_PER_LANE then
          slot_valid(push_lane)(v_tail(push_lane))   <= '1';
          slot_holding(push_lane)(v_tail(push_lane)) <= '0';
          if chart_note_kind_i = '1' and chart_note_end_ms_i > chart_note_start_ms_i then
            slot_hold(push_lane)(v_tail(push_lane)) <= '1';
          else
            slot_hold(push_lane)(v_tail(push_lane)) <= '0';
          end if;
          slot_start_ms(push_lane)(v_tail(push_lane)) <= chart_note_start_ms_i;
          slot_end_ms(push_lane)(v_tail(push_lane))   <= chart_note_end_ms_i;
          if v_tail(push_lane) = NOTES_PER_LANE - 1 then
            v_tail(push_lane) := 0;
          else
            v_tail(push_lane) := v_tail(push_lane) + 1;
          end if;
          v_cnt(push_lane) := v_cnt(push_lane) + 1;
        end if;

        head_ptr   <= v_head;
        tail_ptr   <= v_tail;
        lane_count <= v_cnt;
      end if;
    end if;
  end process;

  chart_note_ready_o <= '1' when lane_count(to_integer(chart_note_lane_i)) < NOTES_PER_LANE else '0';
  miss_valid_o       <= miss_reg;
  active_holding_o   <= lane_holding;
  pool_valid_o       <= slot_valid;
  pool_start_ms_o    <= slot_start_ms;
  pool_end_ms_o      <= slot_end_ms;
  pool_hold_o        <= slot_hold;
  pool_holding_o     <= slot_holding;
  all_empty_o        <= '1' when (lane_count(0) = 0 and lane_count(1) = 0 and
                                  lane_count(2) = 0 and lane_count(3) = 0) else '0';

  front_map : process (all)
  begin
    for lane in 0 to NUM_LANES - 1 loop
      if lane_count(lane) > 0 then
        active_valid_o(lane) <= '1';
      else
        active_valid_o(lane) <= '0';
      end if;
      active_hold_o(lane) <= slot_hold(lane)(head_ptr(lane));
      active_start_ms_o(lane * 32 + 31 downto lane * 32) <= slot_start_ms(lane)(head_ptr(lane));
      active_end_ms_o(lane * 32 + 31 downto lane * 32)   <= slot_end_ms(lane)(head_ptr(lane));
    end loop;
  end process;
end architecture;
