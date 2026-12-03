library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.beat_sync_pkg.all;

-- Timing-clean 1280x720 4-lane rhythm renderer for 74.25 MHz pixel clock.
-- Precomputes all 32 pooled note Y-coordinates once per frame (32 clocks during
-- VBLANK using a single shared multiplier), so active-video pixel generation
-- performs only 11-bit range comparisons (~4 ns critical path, zero per-pixel DSPs).
-- Outputs RBG-packed vid_pData by default for Digilent RGB2DVI v1.4.
entity graphics_renderer is
  generic (
    H_ACTIVE             : positive := 1280;
    V_ACTIVE             : positive := 720;
    PLAYFIELD_X0         : positive := 320;
    LANE_WIDTH           : positive := 160;
    JUDGE_Y              : positive := 600;
    TRAVEL_SHIFT         : positive := 10; -- 2^10 = 1024 ms scroll window
    PACK_RBG_FOR_RGB2DVI : boolean  := true
  );
  port (
    clk_i           : in  std_logic;
    rst_i           : in  std_logic;
    frame_update_i  : in  std_logic; -- 1-cycle pulse after new frame snapshot is latched
    x_i             : in  unsigned(11 downto 0);
    y_i             : in  unsigned(10 downto 0);
    hsync_i         : in  std_logic;
    vsync_i         : in  std_logic;
    active_video_i  : in  std_logic;
    song_time_ms_i  : in  unsigned(31 downto 0);
    pool_valid_i    : in  pool_valid_t;
    pool_start_ms_i : in  pool_times_t;
    pool_end_ms_i   : in  pool_times_t;
    pool_hold_i     : in  pool_hold_t;
    button_level_i  : in  std_logic_vector(NUM_LANES - 1 downto 0);
    game_state_i    : in  std_logic_vector(2 downto 0);
    last_judgment_i : in  judgment_t;
    score_i         : in  unsigned(31 downto 0);
    combo_i         : in  unsigned(15 downto 0);
    rgb_o           : out std_logic_vector(23 downto 0);
    hsync_o         : out std_logic;
    vsync_o         : out std_logic;
    active_video_o  : out std_logic
  );
end entity;

architecture rtl of graphics_renderer is
  constant TRAVEL_MS     : natural := 2 ** TRAVEL_SHIFT;
  constant PLAYFIELD_X1  : natural := PLAYFIELD_X0 + (NUM_LANES * LANE_WIDTH);
  constant NOTE_HALF_H   : natural := 12;
  constant HOLD_MARGIN_X : natural := 44;
  constant NOTE_MARGIN_X : natural := 14;
  constant HUD_X0        : natural := 992;
  constant HUD_W         : natural := 256;

  type y_lane_arr_t is array (0 to NOTES_PER_LANE - 1) of unsigned(10 downto 0);
  type y_pool_arr_t is array (0 to NUM_LANES - 1) of y_lane_arr_t;

  function pack_pixel(
    r : std_logic_vector(7 downto 0);
    g : std_logic_vector(7 downto 0);
    b : std_logic_vector(7 downto 0)
  ) return std_logic_vector is
  begin
    if PACK_RBG_FOR_RGB2DVI then
      return r & b & g;
    else
      return r & g & b;
    end if;
  end function;

  -- Precomputed per-frame note screen coordinates (2-stage pipeline, 33 clocks on VBLANK)
  signal prep_active   : std_logic := '0';
  signal prep_idx      : natural range 0 to (NUM_LANES * NOTES_PER_LANE) - 1 := 0;

  -- Pipeline stage 1 registers (mux + 32-bit time deltas; stage 2 runs DSP48 + write)
  signal p1_en             : std_logic := '0';
  signal p1_lane           : natural range 0 to NUM_LANES - 1 := 0;
  signal p1_slot           : natural range 0 to NOTES_PER_LANE - 1 := 0;
  signal p1_valid          : std_logic := '0';
  signal p1_hold           : std_logic := '0';
  signal p1_head_in_range  : std_logic := '0';
  signal p1_head_past      : std_logic := '0';
  signal p1_head_delta     : unsigned(TRAVEL_SHIFT downto 0) := (others => '0');
  signal p1_end_above      : std_logic := '0';
  signal p1_end_past       : std_logic := '0';
  signal p1_end_delta      : unsigned(TRAVEL_SHIFT downto 0) := (others => '0');

  signal note_head_vis : pool_valid_t := (others => (others => '0'));
  signal note_hold_vis : pool_valid_t := (others => (others => '0'));
  signal note_head_y   : y_pool_arr_t := (others => (others => (others => '0')));
  signal note_tail_y   : y_pool_arr_t := (others => (others => (others => '0')));
  signal note_bot_y    : y_pool_arr_t := (others => (others => (others => '0')));

  signal rgb_r    : std_logic_vector(23 downto 0) := (others => '0');
  signal hsync_r  : std_logic := '0';
  signal vsync_r  : std_logic := '0';
  signal active_r : std_logic := '0';
begin
  -- Stage A (VBLANK): 2-stage pipelined precompute of Y positions for all 32 slots.
  prep_proc : process (clk_i)
    variable s0_lane    : natural range 0 to NUM_LANES - 1;
    variable s0_slot    : natural range 0 to NOTES_PER_LANE - 1;
    variable note_start : unsigned(31 downto 0);
    variable note_end   : unsigned(31 downto 0);
    variable d_start    : unsigned(31 downto 0);
    variable d_end      : unsigned(31 downto 0);
    variable prod_h     : unsigned(23 downto 0);
    variable prod_t     : unsigned(23 downto 0);
    variable head_y_i   : integer;
    variable tail_y_i   : integer;
    variable bot_y_i    : integer;
  begin
    if rising_edge(clk_i) then
      if rst_i = '1' then
        prep_active      <= '0';
        prep_idx         <= 0;
        p1_en            <= '0';
        p1_valid         <= '0';
        p1_hold          <= '0';
        p1_head_in_range <= '0';
        p1_head_past     <= '0';
        p1_head_delta    <= (others => '0');
        p1_end_above     <= '0';
        p1_end_past      <= '0';
        p1_end_delta     <= (others => '0');
        note_head_vis    <= (others => (others => '0'));
        note_hold_vis    <= (others => (others => '0'));
      else
        -- Stage 1: mux selected slot + compute clamped 11-bit time deltas
        p1_en <= '0';
        if frame_update_i = '1' then
          prep_active <= '1';
          prep_idx    <= 0;
        elsif prep_active = '1' then
          s0_lane    := prep_idx / NOTES_PER_LANE;
          s0_slot    := prep_idx mod NOTES_PER_LANE;
          note_start := pool_start_ms_i(s0_lane)(s0_slot);
          note_end   := pool_end_ms_i(s0_lane)(s0_slot);

          p1_en    <= '1';
          p1_lane  <= s0_lane;
          p1_slot  <= s0_slot;
          p1_valid <= pool_valid_i(s0_lane)(s0_slot);
          p1_hold  <= pool_hold_i(s0_lane)(s0_slot);

          if note_start >= song_time_ms_i then
            d_start := note_start - song_time_ms_i;
            p1_head_past <= '0';
            if d_start <= to_unsigned(TRAVEL_MS, 32) then
              p1_head_in_range <= '1';
              p1_head_delta    <= d_start(TRAVEL_SHIFT downto 0);
            else
              p1_head_in_range <= '0';
              p1_head_delta    <= (others => '0');
            end if;
          else
            d_start := song_time_ms_i - note_start;
            p1_head_past <= '1';
            if d_start <= to_unsigned(160, 32) then
              p1_head_in_range <= '1';
              p1_head_delta    <= d_start(TRAVEL_SHIFT downto 0);
            else
              p1_head_in_range <= '0';
              p1_head_delta    <= (others => '0');
            end if;
          end if;

          if note_end >= song_time_ms_i then
            d_end := note_end - song_time_ms_i;
            p1_end_past <= '0';
            if d_end >= to_unsigned(TRAVEL_MS, 32) then
              p1_end_above <= '1';
              p1_end_delta <= (others => '0');
            else
              p1_end_above <= '0';
              p1_end_delta <= d_end(TRAVEL_SHIFT downto 0);
            end if;
          else
            p1_end_past  <= '1';
            p1_end_above <= '0';
            p1_end_delta <= (others => '0');
          end if;

          if prep_idx = (NUM_LANES * NOTES_PER_LANE) - 1 then
            prep_active <= '0';
            prep_idx    <= 0;
          else
            prep_idx <= prep_idx + 1;
          end if;
        end if;

        -- Stage 2: multiply registered 11-bit deltas by JUDGE_Y and write slot Y regs
        if p1_en = '1' then
          note_head_vis(p1_lane)(p1_slot) <= '0';
          note_hold_vis(p1_lane)(p1_slot) <= '0';

          if p1_valid = '1' then
            if p1_head_in_range = '1' then
              prod_h := resize(p1_head_delta * to_unsigned(JUDGE_Y, 12), 24);
              if p1_head_past = '0' then
                head_y_i := JUDGE_Y - to_integer(shift_right(prod_h, TRAVEL_SHIFT));
              else
                head_y_i := JUDGE_Y + to_integer(shift_right(prod_h, TRAVEL_SHIFT));
              end if;
            elsif p1_head_past = '0' then
              head_y_i := -100;
            else
              head_y_i := V_ACTIVE + 100;
            end if;

            if head_y_i >= 0 and head_y_i < V_ACTIVE then
              note_head_vis(p1_lane)(p1_slot) <= '1';
              note_head_y(p1_lane)(p1_slot)   <= to_unsigned(head_y_i, 11);
            end if;

            if p1_hold = '1' and head_y_i > 0 then
              if p1_end_past = '1' then
                tail_y_i := JUDGE_Y;
              elsif p1_end_above = '1' then
                tail_y_i := 0;
              else
                prod_t   := resize(p1_end_delta * to_unsigned(JUDGE_Y, 12), 24);
                tail_y_i := JUDGE_Y - to_integer(shift_right(prod_t, TRAVEL_SHIFT));
              end if;

              if head_y_i >= V_ACTIVE then
                bot_y_i := V_ACTIVE - 1;
              else
                bot_y_i := head_y_i;
              end if;

              if tail_y_i < 0 then
                tail_y_i := 0;
              end if;

              if bot_y_i >= tail_y_i then
                note_hold_vis(p1_lane)(p1_slot) <= '1';
                note_tail_y(p1_lane)(p1_slot)   <= to_unsigned(tail_y_i, 11);
                note_bot_y(p1_lane)(p1_slot)    <= to_unsigned(bot_y_i, 11);
              end if;
            end if;
          end if;
        end if;
      end if;
    end if;
  end process;

  -- Stage B (Active Video): Fast comparison-only pixel generator (zero multipliers).
  pixel_proc : process (clk_i)
    variable x_val      : natural;
    variable y_val      : natural;
    variable lane_idx   : natural range 0 to NUM_LANES - 1;
    variable lane_x     : natural;
    variable red        : std_logic_vector(7 downto 0);
    variable green      : std_logic_vector(7 downto 0);
    variable blue       : std_logic_vector(7 downto 0);
    variable hit_head   : boolean;
    variable hit_hold   : boolean;
    variable hy         : natural;
    variable ty         : natural;
    variable by         : natural;
    variable combo_fill : natural;
    variable score_fill : natural;
    variable hud_x      : natural;
  begin
    if rising_edge(clk_i) then
      if rst_i = '1' then
        rgb_r    <= (others => '0');
        hsync_r  <= '0';
        vsync_r  <= '0';
        active_r <= '0';
      else
        hsync_r  <= hsync_i;
        vsync_r  <= vsync_i;
        active_r <= active_video_i;

        red   := x"00";
        green := x"00";
        blue  := x"00";

        x_val := to_integer(x_i);
        y_val := to_integer(y_i);

        if active_video_i = '1' and x_val < H_ACTIVE and y_val < V_ACTIVE then
          red   := x"08";
          green := x"10";
          blue  := x"1E";

          if x_val >= PLAYFIELD_X0 and x_val < PLAYFIELD_X1 then
            if x_val < PLAYFIELD_X0 + LANE_WIDTH then
              lane_idx := 0;
              lane_x   := x_val - PLAYFIELD_X0;
            elsif x_val < PLAYFIELD_X0 + (2 * LANE_WIDTH) then
              lane_idx := 1;
              lane_x   := x_val - (PLAYFIELD_X0 + LANE_WIDTH);
            elsif x_val < PLAYFIELD_X0 + (3 * LANE_WIDTH) then
              lane_idx := 2;
              lane_x   := x_val - (PLAYFIELD_X0 + (2 * LANE_WIDTH));
            else
              lane_idx := 3;
              lane_x   := x_val - (PLAYFIELD_X0 + (3 * LANE_WIDTH));
            end if;

            if lane_x < 2 or lane_x >= LANE_WIDTH - 2 then
              red   := x"28";
              green := x"3C";
              blue  := x"58";
            elsif (lane_idx mod 2) = 1 then
              red   := x"0D";
              green := x"1A";
              blue  := x"2E";
            else
              red   := x"0A";
              green := x"14";
              blue  := x"24";
            end if;

            if y_val >= JUDGE_Y - NOTE_HALF_H and y_val <= JUDGE_Y + NOTE_HALF_H then
              if button_level_i(lane_idx) = '1' then
                red   := x"E0";
                green := x"F8";
                blue  := x"FF";
              elsif y_val >= JUDGE_Y - 2 and y_val <= JUDGE_Y + 2 then
                red   := x"F0";
                green := x"F4";
                blue  := x"FF";
              else
                red   := x"1E";
                green := x"2F";
                blue  := x"48";
              end if;
            end if;

            hit_hold := false;
            hit_head := false;
            for slot in 0 to NOTES_PER_LANE - 1 loop
              if note_hold_vis(lane_idx)(slot) = '1' then
                ty := to_integer(note_tail_y(lane_idx)(slot));
                by := to_integer(note_bot_y(lane_idx)(slot));
                if y_val >= ty and y_val <= by then
                  hit_hold := true;
                end if;
              end if;

              if note_head_vis(lane_idx)(slot) = '1' then
                hy := to_integer(note_head_y(lane_idx)(slot));
                if y_val + NOTE_HALF_H >= hy and y_val <= hy + NOTE_HALF_H then
                  hit_head := true;
                end if;
              end if;
            end loop;

            if hit_hold and lane_x >= HOLD_MARGIN_X and lane_x < LANE_WIDTH - HOLD_MARGIN_X then
              if lane_idx = 0 or lane_idx = 3 then
                red   := x"0E";
                green := x"74";
                blue  := x"90";
              else
                red   := x"9D";
                green := x"17";
                blue  := x"4D";
              end if;
            end if;

            if hit_head and lane_x >= NOTE_MARGIN_X and lane_x < LANE_WIDTH - NOTE_MARGIN_X then
              if lane_idx = 0 or lane_idx = 3 then
                red   := x"22";
                green := x"D3";
                blue  := x"EE";
              else
                red   := x"F4";
                green := x"72";
                blue  := x"B6";
              end if;
            end if;

          elsif x_val >= HUD_X0 and x_val < HUD_X0 + HUD_W then
            hud_x := x_val - HUD_X0;

            if y_val >= 60 and y_val < 100 then
              case game_state_i is
                when STATE_READY   => red := x"38"; green := x"BD"; blue := x"F8";
                when STATE_PLAYING => red := x"22"; green := x"C5"; blue := x"5E";
                when STATE_PAUSED  => red := x"F5"; green := x"9E"; blue := x"0B";
                when STATE_RESULTS => red := x"A8"; green := x"55"; blue := x"F7";
                when others        => red := x"47"; green := x"55"; blue := x"69";
              end case;

            elsif y_val >= 130 and y_val < 170 then
              case last_judgment_i is
                when J_PERFECT => red := x"38"; green := x"BD"; blue := x"F8";
                when J_GREAT   => red := x"4A"; green := x"DE"; blue := x"80";
                when J_GOOD    => red := x"FA"; green := x"CC"; blue := x"15";
                when J_MISS    => red := x"EF"; green := x"44"; blue := x"44";
                when others    => red := x"1E"; green := x"29"; blue := x"3B";
              end case;

            elsif y_val >= 200 and y_val < 224 then
              combo_fill := to_integer(combo_i(7 downto 0)) * 4;
              if combo_i >= to_unsigned(64, 16) or combo_fill > HUD_W then
                combo_fill := HUD_W;
              end if;
              if hud_x < combo_fill then
                red := x"38"; green := x"BD"; blue := x"F8";
              else
                red := x"1E"; green := x"29"; blue := x"3B";
              end if;

            elsif y_val >= 250 and y_val < 274 then
              score_fill := to_integer(score_i(15 downto 8));
              if hud_x < score_fill then
                red := x"A8"; green := x"55"; blue := x"F7";
              else
                red := x"1E"; green := x"29"; blue := x"3B";
              end if;
            end if;
          end if;
        end if;

        rgb_r <= pack_pixel(red, green, blue);
      end if;
    end if;
  end process;

  rgb_o          <= rgb_r;
  hsync_o        <= hsync_r;
  vsync_o        <= vsync_r;
  active_video_o <= active_r;
end architecture;
