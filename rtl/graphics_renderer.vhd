library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.beat_sync_pkg.all;

-- Timing-clean 1280x720 4-lane rhythm renderer for 74.25 MHz pixel clock.
-- Precomputes all 32 pooled note Y-coordinates and decimal BCD digits for SCORE
-- (7 digits) and COMBO (4 digits) once per frame during VBLANK, so active-video
-- pixel generation performs only fast bit-sliced comparisons and 5x7 font ROM
-- lookups (~4 ns critical path, zero per-pixel DSPs or dividers).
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
    pool_holding_i  : in  pool_hold_t := (others => (others => '0'));
    button_level_i  : in  std_logic_vector(NUM_LANES - 1 downto 0);
    game_state_i    : in  std_logic_vector(2 downto 0);
    last_judgment_i : in  judgment_t;
    score_i         : in  unsigned(31 downto 0);
    combo_i         : in  unsigned(15 downto 0);
    ui_mode_i       : in  std_logic_vector(2 downto 0) := UI_MODE_GAMEPLAY;
    menu_selected_i : in  unsigned(3 downto 0) := (others => '0');
    menu_count_i    : in  unsigned(7 downto 0) := (others => '0');
    menu_error_i    : in  unsigned(3 downto 0) := (others => '0');
    kbd_connected_i : in  std_logic := '0';
    menu_time_bcd_i : in  std_logic_vector(15 downto 0) := (others => '0');
    menu_title_i    : in  menu_title_t  := MENU_TITLE_BLANK;
    menu_artist_i   : in  menu_artist_t := MENU_ARTIST_BLANK;
    menu_diff_i     : in  menu_diff_t   := MENU_DIFF_BLANK;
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

  -- Compact glyph codes for 5x7 HUD & Menu font (full 0-9, A-Z, punctuation)
  constant G_0     : natural := 0;
  constant G_1     : natural := 1;
  constant G_2     : natural := 2;
  constant G_3     : natural := 3;
  constant G_4     : natural := 4;
  constant G_5     : natural := 5;
  constant G_6     : natural := 6;
  constant G_7     : natural := 7;
  constant G_8     : natural := 8;
  constant G_9     : natural := 9;
  constant G_A     : natural := 10;
  constant G_B     : natural := 11;
  constant G_C     : natural := 12;
  constant G_D     : natural := 13;
  constant G_E     : natural := 14;
  constant G_F     : natural := 15;
  constant G_G     : natural := 16;
  constant G_H     : natural := 17;
  constant G_I     : natural := 18;
  constant G_J     : natural := 19;
  constant G_K     : natural := 20;
  constant G_L     : natural := 21;
  constant G_M     : natural := 22;
  constant G_N     : natural := 23;
  constant G_O     : natural := 24;
  constant G_P     : natural := 25;
  constant G_Q     : natural := 26;
  constant G_R     : natural := 27;
  constant G_S     : natural := 28;
  constant G_T     : natural := 29;
  constant G_U     : natural := 30;
  constant G_V     : natural := 31;
  constant G_W     : natural := 32;
  constant G_X     : natural := 33;
  constant G_Y     : natural := 34;
  constant G_Z     : natural := 35;
  constant G_DASH  : natural := 36;
  constant G_SLASH : natural := 37;
  constant G_COLON : natural := 38;
  constant G_DOT   : natural := 39;
  constant G_LPAR  : natural := 40;
  constant G_RPAR  : natural := 41;
  constant G_EXCL  : natural := 42;
  constant G_SPACE : natural := 63;

  function ascii_to_glyph(ch : ascii_char_t) return natural is
    variable c : natural;
  begin
    c := to_integer(unsigned(ch));
    if c >= 48 and c <= 57 then       -- '0'..'9'
      return c - 48;
    elsif c >= 65 and c <= 90 then    -- 'A'..'Z'
      return G_A + (c - 65);
    elsif c >= 97 and c <= 122 then   -- 'a'..'z' -> uppercase
      return G_A + (c - 97);
    elsif c = 45 or c = 95 then       -- '-' or '_'
      return G_DASH;
    elsif c = 47 then                 -- '/'
      return G_SLASH;
    elsif c = 58 then                 -- ':'
      return G_COLON;
    elsif c = 46 then                 -- '.'
      return G_DOT;
    elsif c = 40 then                 -- '('
      return G_LPAR;
    elsif c = 41 then                 -- ')'
      return G_RPAR;
    elsif c = 33 then                 -- '!'
      return G_EXCL;
    else
      return G_SPACE;
    end if;
  end function;

  type bcd7_t is array (0 to 6) of unsigned(3 downto 0);
  type bcd4_t is array (0 to 3) of unsigned(3 downto 0);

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

  function font_row(code : natural; row : natural) return std_logic_vector is
  begin
    case code is
      when G_0 =>
        case row is
          when 0 | 6 => return "01110";
          when 1 | 5 => return "10001";
          when 2     => return "10011";
          when 3     => return "10101";
          when 4     => return "11001";
          when others => return "00000";
        end case;
      when G_1 =>
        case row is
          when 0 | 2 | 3 | 4 | 5 => return "00100";
          when 1                 => return "01100";
          when 6                 => return "01110";
          when others            => return "00000";
        end case;
      when G_2 =>
        case row is
          when 0 => return "01110";
          when 1 => return "10001";
          when 2 => return "00001";
          when 3 => return "00110";
          when 4 => return "01000";
          when 5 => return "10000";
          when 6 => return "11111";
          when others => return "00000";
        end case;
      when G_3 =>
        case row is
          when 0 | 6 => return "01110";
          when 1 | 5 => return "10001";
          when 2 | 4 => return "00001";
          when 3     => return "00110";
          when others => return "00000";
        end case;
      when G_4 =>
        case row is
          when 0     => return "00010";
          when 1     => return "00110";
          when 2     => return "01010";
          when 3     => return "10010";
          when 4     => return "11111";
          when 5 | 6 => return "00010";
          when others => return "00000";
        end case;
      when G_5 =>
        case row is
          when 0     => return "11111";
          when 1     => return "10000";
          when 2     => return "11110";
          when 3 | 4 => return "00001";
          when 5     => return "10001";
          when 6     => return "01110";
          when others => return "00000";
        end case;
      when G_6 =>
        case row is
          when 0 | 6     => return "01110";
          when 1         => return "10000";
          when 2         => return "11110";
          when 3 | 4 | 5 => return "10001";
          when others    => return "00000";
        end case;
      when G_7 =>
        case row is
          when 0         => return "11111";
          when 1         => return "00001";
          when 2         => return "00010";
          when 3         => return "00100";
          when 4 | 5 | 6 => return "01000";
          when others    => return "00000";
        end case;
      when G_8 =>
        case row is
          when 0 | 3 | 6     => return "01110";
          when 1 | 2 | 4 | 5 => return "10001";
          when others        => return "00000";
        end case;
      when G_9 =>
        case row is
          when 0 | 6 => return "01110";
          when 1 | 2 => return "10001";
          when 3     => return "01111";
          when 4 | 5 => return "00001";
          when others => return "00000";
        end case;
      when G_A =>
        case row is
          when 0                 => return "01110";
          when 3                 => return "11111";
          when 1 | 2 | 4 | 5 | 6 => return "10001";
          when others            => return "00000";
        end case;
      when G_B =>
        case row is
          when 0 | 3 | 6     => return "11110";
          when 1 | 2 | 4 | 5 => return "10001";
          when others        => return "00000";
        end case;
      when G_C =>
        case row is
          when 0 | 6     => return "01110";
          when 1 | 5     => return "10001";
          when 2 | 3 | 4 => return "10000";
          when others    => return "00000";
        end case;
      when G_D =>
        case row is
          when 0 | 6     => return "11100";
          when 1 | 5     => return "10010";
          when 2 | 3 | 4 => return "10001";
          when others    => return "00000";
        end case;
      when G_E =>
        case row is
          when 0 | 6     => return "11111";
          when 3         => return "11110";
          when 1 | 2 | 4 | 5 => return "10000";
          when others    => return "00000";
        end case;
      when G_F =>
        case row is
          when 0             => return "11111";
          when 3             => return "11110";
          when 1 | 2 | 4 | 5 | 6 => return "10000";
          when others        => return "00000";
        end case;
      when G_G =>
        case row is
          when 0 | 6 => return "01110";
          when 1 | 4 | 5 => return "10001";
          when 2     => return "10000";
          when 3     => return "10111";
          when others => return "00000";
        end case;
      when G_H =>
        case row is
          when 3                 => return "11111";
          when 0 | 1 | 2 | 4 | 5 | 6 => return "10001";
          when others            => return "00000";
        end case;
      when G_I =>
        case row is
          when 0 | 6         => return "01110";
          when 1 | 2 | 3 | 4 | 5 => return "00100";
          when others        => return "00000";
        end case;
      when G_J =>
        case row is
          when 0         => return "00111";
          when 1 | 2 | 3 => return "00010";
          when 4 | 5     => return "10010";
          when 6         => return "01100";
          when others    => return "00000";
        end case;
      when G_K =>
        case row is
          when 0 | 6 => return "10001";
          when 1 | 5 => return "10010";
          when 2 | 4 => return "10100";
          when 3     => return "11000";
          when others => return "00000";
        end case;
      when G_L =>
        case row is
          when 6 => return "11111";
          when 0 | 1 | 2 | 3 | 4 | 5 => return "10000";
          when others => return "00000";
        end case;
      when G_M =>
        case row is
          when 0 | 4 | 5 | 6 => return "10001";
          when 1             => return "11011";
          when 2 | 3         => return "10101";
          when others        => return "00000";
        end case;
      when G_N =>
        case row is
          when 0 | 4 | 5 | 6 => return "10001";
          when 1             => return "11001";
          when 2             => return "10101";
          when 3             => return "10011";
          when others        => return "00000";
        end case;
      when G_O =>
        case row is
          when 0 | 6             => return "01110";
          when 1 | 2 | 3 | 4 | 5 => return "10001";
          when others            => return "00000";
        end case;
      when G_P =>
        case row is
          when 0 | 3     => return "11110";
          when 1 | 2     => return "10001";
          when 4 | 5 | 6 => return "10000";
          when others    => return "00000";
        end case;
      when G_Q =>
        case row is
          when 0         => return "01110";
          when 1 | 2 | 3 => return "10001";
          when 4         => return "10101";
          when 5         => return "10010";
          when 6         => return "01101";
          when others    => return "00000";
        end case;
      when G_R =>
        case row is
          when 0 | 3 => return "11110";
          when 1 | 2 | 6 => return "10001";
          when 4     => return "10100";
          when 5     => return "10010";
          when others => return "00000";
        end case;
      when G_S =>
        case row is
          when 0     => return "01111";
          when 1 | 2 => return "10000";
          when 3     => return "01110";
          when 4 | 5 => return "00001";
          when 6     => return "11110";
          when others => return "00000";
        end case;
      when G_T =>
        case row is
          when 0                 => return "11111";
          when 1 | 2 | 3 | 4 | 5 | 6 => return "00100";
          when others            => return "00000";
        end case;
      when G_U =>
        case row is
          when 6                 => return "01110";
          when 0 | 1 | 2 | 3 | 4 | 5 => return "10001";
          when others            => return "00000";
        end case;
      when G_V =>
        case row is
          when 0 | 1 | 2 | 3 => return "10001";
          when 4             => return "10001";
          when 5             => return "01010";
          when 6             => return "00100";
          when others        => return "00000";
        end case;
      when G_W =>
        case row is
          when 0 | 1 | 2 => return "10001";
          when 3 | 4 | 5 => return "10101";
          when 6         => return "01010";
          when others    => return "00000";
        end case;
      when G_X =>
        case row is
          when 0 | 6 => return "10001";
          when 1 | 5 => return "01010";
          when 2 | 4 => return "01010";
          when 3     => return "00100";
          when others => return "00000";
        end case;
      when G_Y =>
        case row is
          when 0 | 1     => return "10001";
          when 2         => return "01010";
          when 3 | 4 | 5 | 6 => return "00100";
          when others    => return "00000";
        end case;
      when G_Z =>
        case row is
          when 0 | 6 => return "11111";
          when 1     => return "00001";
          when 2     => return "00010";
          when 3     => return "00100";
          when 4     => return "01000";
          when 5     => return "10000";
          when others => return "00000";
        end case;
      when G_DASH =>
        if row = 3 then return "11111"; else return "00000"; end if;
      when G_SLASH =>
        case row is
          when 0 | 1 => return "00001";
          when 2     => return "00010";
          when 3     => return "00100";
          when 4     => return "01000";
          when 5 | 6 => return "10000";
          when others => return "00000";
        end case;
      when G_COLON =>
        if row = 2 or row = 4 then return "00100"; else return "00000"; end if;
      when G_DOT =>
        if row = 6 then return "00100"; else return "00000"; end if;
      when G_LPAR =>
        case row is
          when 0 | 6 => return "00010";
          when 1 | 5 => return "00100";
          when 2 | 3 | 4 => return "01000";
          when others => return "00000";
        end case;
      when G_RPAR =>
        case row is
          when 0 | 6 => return "01000";
          when 1 | 5 => return "00100";
          when 2 | 3 | 4 => return "00010";
          when others => return "00000";
        end case;
      when G_EXCL =>
        case row is
          when 0 | 1 | 2 | 3 | 4 => return "00100";
          when 6                 => return "00100";
          when others            => return "00000";
        end case;
      when others =>
        return "00000";
    end case;
  end function;

  function font_pixel(code : natural; col : natural; row : natural) return boolean is
    variable bits : std_logic_vector(4 downto 0);
  begin
    if col > 4 or row > 6 then
      return false;
    end if;
    bits := font_row(code, row);
    return bits(4 - col) = '1';
  end function;

  -- Precomputed per-frame note screen coordinates (2-stage pipeline, 33 clocks on VBLANK)
  signal prep_active       : std_logic := '0';
  signal prep_idx          : natural range 0 to (NUM_LANES * NOTES_PER_LANE) - 1 := 0;

  -- Pipeline stage 1 registers (mux + 32-bit time deltas; stage 2 runs DSP48 + write)
  signal p1_en             : std_logic := '0';
  signal p1_lane           : natural range 0 to NUM_LANES - 1 := 0;
  signal p1_slot           : natural range 0 to NOTES_PER_LANE - 1 := 0;
  signal p1_valid          : std_logic := '0';
  signal p1_hold           : std_logic := '0';
  signal p1_holding        : std_logic := '0';
  signal p1_head_in_range  : std_logic := '0';
  signal p1_head_past      : std_logic := '0';
  signal p1_head_delta     : unsigned(TRAVEL_SHIFT downto 0) := (others => '0');
  signal p1_end_above      : std_logic := '0';
  signal p1_end_past       : std_logic := '0';
  signal p1_end_delta      : unsigned(TRAVEL_SHIFT downto 0) := (others => '0');

  signal note_head_vis     : pool_valid_t := (others => (others => '0'));
  signal note_hold_vis     : pool_valid_t := (others => (others => '0'));
  signal note_head_y       : y_pool_arr_t := (others => (others => (others => '0')));
  signal note_tail_y       : y_pool_arr_t := (others => (others => (others => '0')));
  signal note_bot_y        : y_pool_arr_t := (others => (others => (others => '0')));

  -- Serial Double-Dabble BCD converter (24 clocks during VBLANK, zero dividers)
  signal bcd_active        : std_logic := '0';
  signal bcd_step          : natural range 0 to 23 := 0;
  signal bcd_score_bin     : unsigned(23 downto 0) := (others => '0');
  signal bcd_score_shift   : unsigned(27 downto 0) := (others => '0'); -- 7 x 4-bit BCD
  signal bcd_combo_bin     : unsigned(15 downto 0) := (others => '0');
  signal bcd_combo_shift   : unsigned(15 downto 0) := (others => '0'); -- 4 x 4-bit BCD
  signal score_bcd         : bcd7_t := (others => (others => '0'));    -- index 0 = MSD (10^6)
  signal combo_bcd         : bcd4_t := (others => (others => '0'));    -- index 0 = MSD (10^3)
  signal menu_sel_tens     : unsigned(3 downto 0) := (others => '0');
  signal menu_sel_ones     : unsigned(3 downto 0) := (others => '0');
  signal menu_cnt_tens     : unsigned(3 downto 0) := (others => '0');
  signal menu_cnt_ones     : unsigned(3 downto 0) := (others => '0');

  signal rgb_r    : std_logic_vector(23 downto 0) := (others => '0');
  signal hsync_r  : std_logic := '0';
  signal vsync_r  : std_logic := '0';
  signal active_r : std_logic := '0';
begin
  -- Stage A (VBLANK): 2-stage pipelined precompute of Y positions + Double-Dabble BCD digits.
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
    variable sc_bcd     : unsigned(27 downto 0);
    variable cb_bcd     : unsigned(15 downto 0);
    variable nib        : unsigned(3 downto 0);
    variable sel_num    : natural range 0 to 16;
    variable cnt_num    : natural range 0 to 99;
    variable cnt_t      : natural range 0 to 9;
  begin
    if rising_edge(clk_i) then
      if rst_i = '1' then
        prep_active      <= '0';
        prep_idx         <= 0;
        p1_en            <= '0';
        p1_valid         <= '0';
        p1_hold          <= '0';
        p1_holding       <= '0';
        p1_head_in_range <= '0';
        p1_head_past     <= '0';
        p1_head_delta    <= (others => '0');
        p1_end_above     <= '0';
        p1_end_past      <= '0';
        p1_end_delta     <= (others => '0');
        note_head_vis    <= (others => (others => '0'));
        note_hold_vis    <= (others => (others => '0'));
        bcd_active       <= '0';
        bcd_step         <= 0;
        bcd_score_bin    <= (others => '0');
        bcd_score_shift  <= (others => '0');
        bcd_combo_bin    <= (others => '0');
        bcd_combo_shift  <= (others => '0');
        score_bcd        <= (others => (others => '0'));
        combo_bcd        <= (others => (others => '0'));
        menu_sel_tens    <= (others => '0');
        menu_sel_ones    <= (others => '0');
        menu_cnt_tens    <= (others => '0');
        menu_cnt_ones    <= (others => '0');
      else
        -- Serial Double-Dabble BCD conversion for SCORE (7 digits) & COMBO (4 digits)
        if frame_update_i = '1' then
          -- 2-digit BCD for menu level index (1..16) and song count (0..99)
          sel_num := to_integer(menu_selected_i) + 1;
          if sel_num >= 10 then
            menu_sel_tens <= to_unsigned(1, 4);
            menu_sel_ones <= to_unsigned(sel_num - 10, 4);
          else
            menu_sel_tens <= to_unsigned(0, 4);
            menu_sel_ones <= to_unsigned(sel_num, 4);
          end if;

          if menu_count_i > to_unsigned(99, 8) then
            cnt_num := 99;
          else
            cnt_num := to_integer(menu_count_i);
          end if;
          cnt_t := 0;
          for k in 1 to 9 loop
            if cnt_num >= 10 then
              cnt_num := cnt_num - 10;
              cnt_t   := cnt_t + 1;
            end if;
          end loop;
          menu_cnt_tens <= to_unsigned(cnt_t, 4);
          menu_cnt_ones <= to_unsigned(cnt_num, 4);
          bcd_active      <= '1';
          bcd_step        <= 0;
          bcd_score_shift <= (others => '0');
          bcd_combo_shift <= (others => '0');
          if score_i > to_unsigned(9_999_999, 32) then
            bcd_score_bin <= to_unsigned(9_999_999, 24);
          else
            bcd_score_bin <= score_i(23 downto 0);
          end if;
          if combo_i > to_unsigned(9_999, 16) then
            bcd_combo_bin <= to_unsigned(9_999, 16);
          else
            bcd_combo_bin <= combo_i;
          end if;
        elsif bcd_active = '1' then
          sc_bcd := bcd_score_shift;
          for d in 0 to 6 loop
            nib := sc_bcd(d * 4 + 3 downto d * 4);
            if nib >= 5 then
              sc_bcd(d * 4 + 3 downto d * 4) := nib + 3;
            end if;
          end loop;
          sc_bcd := sc_bcd(26 downto 0) & bcd_score_bin(23 - bcd_step);
          bcd_score_shift <= sc_bcd;

          cb_bcd := bcd_combo_shift;
          if bcd_step < 16 then
            for d in 0 to 3 loop
              nib := cb_bcd(d * 4 + 3 downto d * 4);
              if nib >= 5 then
                cb_bcd(d * 4 + 3 downto d * 4) := nib + 3;
              end if;
            end loop;
            cb_bcd := cb_bcd(14 downto 0) & bcd_combo_bin(15 - bcd_step);
            bcd_combo_shift <= cb_bcd;
          end if;

          if bcd_step = 23 then
            bcd_active <= '0';
            bcd_step   <= 0;
            for d in 0 to 6 loop
              score_bcd(6 - d) <= sc_bcd(d * 4 + 3 downto d * 4);
            end loop;
            for d in 0 to 3 loop
              combo_bcd(3 - d) <= cb_bcd(d * 4 + 3 downto d * 4);
            end loop;
          else
            bcd_step <= bcd_step + 1;
          end if;
        end if;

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
          p1_valid   <= pool_valid_i(s0_lane)(s0_slot);
          p1_hold    <= pool_hold_i(s0_lane)(s0_slot);
          p1_holding <= pool_holding_i(s0_lane)(s0_slot);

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
            if p1_holding = '1' then
              -- Actively held note stays anchored at JUDGE_Y while its tail shrinks down.
              head_y_i := JUDGE_Y;
            elsif p1_head_in_range = '1' then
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

  -- Stage B (Active Video): Fast comparison-only pixel generator + bitmap text HUD.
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
    variable hud_xu     : unsigned(7 downto 0);
    variable y_off      : unsigned(6 downto 0);
    variable ch_idx     : natural range 0 to 31;
    variable g_col      : natural range 0 to 7;
    variable g_row      : natural range 0 to 7;
    variable g_code     : natural range 0 to 63;
    variable j_r        : std_logic_vector(7 downto 0);
    variable j_g        : std_logic_vector(7 downto 0);
    variable j_b        : std_logic_vector(7 downto 0);
    variable st_r       : std_logic_vector(7 downto 0);
    variable st_g       : std_logic_vector(7 downto 0);
    variable st_b       : std_logic_vector(7 downto 0);
    variable show_digit : boolean;
    variable key_x_off  : unsigned(7 downto 0);
    variable menu_xu    : unsigned(9 downto 0);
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

          if ui_mode_i /= UI_MODE_GAMEPLAY then
            -- ================================================================
            -- Standalone 720p Menu / Loading / SD-Error Overlay (x = 128..1151)
            -- ================================================================
            if x_val >= 128 and x_val < 1152 then
              menu_xu := to_unsigned(x_val - 128, 10);

              -- Top Title Banner: "  BEAT//SYNC" (8x scale, y = 56..111)
              if y_val >= 56 and y_val < 112 then
                y_off  := to_unsigned(y_val - 56, 7);
                ch_idx := to_integer(menu_xu(9 downto 6));
                g_col  := to_integer(menu_xu(5 downto 3));
                g_row  := to_integer(y_off(5 downto 3));
                g_code := G_SPACE;
                case ch_idx is
                  when 2  => g_code := G_B;
                  when 3  => g_code := G_E;
                  when 4  => g_code := G_A;
                  when 5  => g_code := G_T;
                  when 6  => g_code := G_SLASH;
                  when 7  => g_code := G_SLASH;
                  when 8  => g_code := G_S;
                  when 9  => g_code := G_Y;
                  when 10 => g_code := G_N;
                  when 11 => g_code := G_C;
                  when others => g_code := G_SPACE;
                end case;
                if font_pixel(g_code, g_col, g_row) then
                  if ch_idx = 6 or ch_idx = 7 then
                    red := x"F4"; green := x"72"; blue := x"B6";
                  else
                    red := x"38"; green := x"BD"; blue := x"F8";
                  end if;
                end if;

              -- Status Strip (y = 132..180)
              elsif y_val >= 132 and y_val < 180 then
                red := x"11"; green := x"1B"; blue := x"2E";
                if ui_mode_i = UI_MODE_LOADING then
                  st_r := x"F5"; st_g := x"9E"; st_b := x"0B";
                elsif ui_mode_i = UI_MODE_ERROR then
                  st_r := x"EF"; st_g := x"44"; st_b := x"44";
                else
                  st_r := x"38"; st_g := x"BD"; st_b := x"F8";
                end if;

                if y_val < 136 then
                  red := st_r; green := st_g; blue := st_b;
                elsif y_val >= 144 and y_val < 172 then
                  y_off  := to_unsigned(y_val - 144, 7);
                  ch_idx := to_integer(menu_xu(9 downto 5));
                  g_col  := to_integer(menu_xu(4 downto 2));
                  g_row  := to_integer(y_off(4 downto 2));
                  g_code := G_SPACE;
                  if ui_mode_i = UI_MODE_LOADING then
                    case ch_idx is
                      when 1 => g_code := G_L;
                      when 2 => g_code := G_O;
                      when 3 => g_code := G_A;
                      when 4 => g_code := G_D;
                      when 5 => g_code := G_I;
                      when 6 => g_code := G_N;
                      when 7 => g_code := G_G;
                      when 9 => g_code := G_S;
                      when 10 => g_code := G_O;
                      when 11 => g_code := G_N;
                      when 12 => g_code := G_G;
                      when 13 | 14 | 15 => g_code := G_DOT;
                      when others => g_code := G_SPACE;
                    end case;
                  elsif ui_mode_i = UI_MODE_ERROR then
                    case ch_idx is
                      when 1 => g_code := G_E;
                      when 2 => g_code := G_R;
                      when 3 => g_code := G_R;
                      when 4 => g_code := G_COLON;
                      when others => g_code := G_SPACE;
                    end case;
                    case to_integer(menu_error_i) is
                      when 1 => -- NO SD CARD
                        case ch_idx is
                          when 6 => g_code := G_N; when 7 => g_code := G_O;
                          when 9 => g_code := G_S; when 10 => g_code := G_D;
                          when 12 => g_code := G_C; when 13 => g_code := G_A;
                          when 14 => g_code := G_R; when 15 => g_code := G_D;
                          when others => null;
                        end case;
                      when 2 => -- NO MANIFEST
                        case ch_idx is
                          when 6 => g_code := G_N; when 7 => g_code := G_O;
                          when 9 => g_code := G_M; when 10 => g_code := G_A;
                          when 11 => g_code := G_N; when 12 => g_code := G_I;
                          when 13 => g_code := G_F; when 14 => g_code := G_E;
                          when 15 => g_code := G_S; when 16 => g_code := G_T;
                          when others => null;
                        end case;
                      when 3 => -- BAD CHART
                        case ch_idx is
                          when 6 => g_code := G_B; when 7 => g_code := G_A; when 8 => g_code := G_D;
                          when 10 => g_code := G_C; when 11 => g_code := G_H; when 12 => g_code := G_A;
                          when 13 => g_code := G_R; when 14 => g_code := G_T;
                          when others => null;
                        end case;
                      when 4 => -- NO AUDIO
                        case ch_idx is
                          when 6 => g_code := G_N; when 7 => g_code := G_O;
                          when 9 => g_code := G_A; when 10 => g_code := G_U;
                          when 11 => g_code := G_D; when 12 => g_code := G_I; when 13 => g_code := G_O;
                          when others => null;
                        end case;
                      when 5 => -- SD READ ERR
                        case ch_idx is
                          when 6 => g_code := G_S; when 7 => g_code := G_D;
                          when 9 => g_code := G_R; when 10 => g_code := G_E;
                          when 11 => g_code := G_A; when 12 => g_code := G_D;
                          when others => null;
                        end case;
                      when 6 => -- FIFO UNDERRUN
                        case ch_idx is
                          when 6 => g_code := G_F; when 7 => g_code := G_I;
                          when 8 => g_code := G_F; when 9 => g_code := G_O;
                          when 11 => g_code := G_U; when 12 => g_code := G_N;
                          when 13 => g_code := G_D; when 14 => g_code := G_E;
                          when 15 => g_code := G_R; when 16 => g_code := G_R;
                          when 17 => g_code := G_U; when 18 => g_code := G_N;
                          when others => null;
                        end case;
                      when others => null;
                    end case;
                  else
                    -- "SELECT LEVEL"
                    case ch_idx is
                      when 1 => g_code := G_S; when 2 => g_code := G_E; when 3 => g_code := G_L;
                      when 4 => g_code := G_E; when 5 => g_code := G_C; when 6 => g_code := G_T;
                      when 8 => g_code := G_L; when 9 => g_code := G_E; when 10 => g_code := G_V;
                      when 11 => g_code := G_E; when 12 => g_code := G_L;
                      when others => g_code := G_SPACE;
                    end case;
                  end if;
                  if font_pixel(g_code, g_col, g_row) then
                    red := st_r; green := st_g; blue := st_b;
                  end if;
                end if;

              -- Main Song Metadata Card (y = 200..536)
              elsif y_val >= 200 and y_val < 536 then
                red := x"11"; green := x"1B"; blue := x"2E";
                if y_val < 204 then
                  red := x"A8"; green := x"55"; blue := x"F7";

                -- Row 1 (y = 224..252): "LVL XX/YY    TIME MM:SS"
                elsif y_val >= 224 and y_val < 252 then
                  y_off  := to_unsigned(y_val - 224, 7);
                  ch_idx := to_integer(menu_xu(9 downto 5));
                  g_col  := to_integer(menu_xu(4 downto 2));
                  g_row  := to_integer(y_off(4 downto 2));
                  g_code := G_SPACE;
                  case ch_idx is
                    when 1  => g_code := G_L;
                    when 2  => g_code := G_V;
                    when 3  => g_code := G_L;
                    when 5  => g_code := to_integer(menu_sel_tens);
                    when 6  => g_code := to_integer(menu_sel_ones);
                    when 7  => g_code := G_SLASH;
                    when 8  => g_code := to_integer(menu_cnt_tens);
                    when 9  => g_code := to_integer(menu_cnt_ones);
                    when 14 => g_code := G_T;
                    when 15 => g_code := G_I;
                    when 16 => g_code := G_M;
                    when 17 => g_code := G_E;
                    when 19 => g_code := to_integer(unsigned(menu_time_bcd_i(15 downto 12)));
                    when 20 => g_code := to_integer(unsigned(menu_time_bcd_i(11 downto 8)));
                    when 21 => g_code := G_COLON;
                    when 22 => g_code := to_integer(unsigned(menu_time_bcd_i(7 downto 4)));
                    when 23 => g_code := to_integer(unsigned(menu_time_bcd_i(3 downto 0)));
                    when others => g_code := G_SPACE;
                  end case;
                  if font_pixel(g_code, g_col, g_row) then
                    red := x"C0"; green := x"84"; blue := x"FC";
                  end if;

                -- Row 2 (y = 280..308): Song Title (32 chars)
                elsif y_val >= 280 and y_val < 308 then
                  y_off  := to_unsigned(y_val - 280, 7);
                  ch_idx := to_integer(menu_xu(9 downto 5));
                  g_col  := to_integer(menu_xu(4 downto 2));
                  g_row  := to_integer(y_off(4 downto 2));
                  g_code := ascii_to_glyph(menu_title_i(ch_idx));
                  if font_pixel(g_code, g_col, g_row) then
                    red := x"F8"; green := x"FA"; blue := x"FC";
                  end if;

                -- Row 3 (y = 336..364): Artist (32 chars)
                elsif y_val >= 336 and y_val < 364 then
                  y_off  := to_unsigned(y_val - 336, 7);
                  ch_idx := to_integer(menu_xu(9 downto 5));
                  g_col  := to_integer(menu_xu(4 downto 2));
                  g_row  := to_integer(y_off(4 downto 2));
                  g_code := ascii_to_glyph(menu_artist_i(ch_idx));
                  if font_pixel(g_code, g_col, g_row) then
                    red := x"7D"; green := x"D3"; blue := x"FC";
                  end if;

                -- Row 4 (y = 392..420): "DIFF: " + Difficulty (16 chars)
                elsif y_val >= 392 and y_val < 420 then
                  y_off  := to_unsigned(y_val - 392, 7);
                  ch_idx := to_integer(menu_xu(9 downto 5));
                  g_col  := to_integer(menu_xu(4 downto 2));
                  g_row  := to_integer(y_off(4 downto 2));
                  g_code := G_SPACE;
                  case ch_idx is
                    when 1 => g_code := G_D;
                    when 2 => g_code := G_I;
                    when 3 => g_code := G_F;
                    when 4 => g_code := G_F;
                    when 5 => g_code := G_COLON;
                    when 7 to 22 => g_code := ascii_to_glyph(menu_diff_i(ch_idx - 7));
                    when others => g_code := G_SPACE;
                  end case;
                  if font_pixel(g_code, g_col, g_row) then
                    red := x"FA"; green := x"CC"; blue := x"15";
                  end if;

                -- Row 5 (y = 460..488): Input status (USB KBD vs BUTTONS)
                elsif y_val >= 460 and y_val < 488 then
                  y_off  := to_unsigned(y_val - 460, 7);
                  ch_idx := to_integer(menu_xu(9 downto 5));
                  g_col  := to_integer(menu_xu(4 downto 2));
                  g_row  := to_integer(y_off(4 downto 2));
                  g_code := G_SPACE;
                  if kbd_connected_i = '1' then
                    -- "INPUT: USB KBD (DFJK)"
                    case ch_idx is
                      when 1 => g_code := G_I; when 2 => g_code := G_N; when 3 => g_code := G_P;
                      when 4 => g_code := G_U; when 5 => g_code := G_T; when 6 => g_code := G_COLON;
                      when 8 => g_code := G_U; when 9 => g_code := G_S; when 10 => g_code := G_B;
                      when 12 => g_code := G_K; when 13 => g_code := G_B; when 14 => g_code := G_D;
                      when 16 => g_code := G_LPAR; when 17 => g_code := G_D; when 18 => g_code := G_F;
                      when 19 => g_code := G_J; when 20 => g_code := G_K; when 21 => g_code := G_RPAR;
                      when others => g_code := G_SPACE;
                    end case;
                    if font_pixel(g_code, g_col, g_row) then
                      red := x"4A"; green := x"DE"; blue := x"80";
                    end if;
                  else
                    -- "INPUT: BTN0-3"
                    case ch_idx is
                      when 1 => g_code := G_I; when 2 => g_code := G_N; when 3 => g_code := G_P;
                      when 4 => g_code := G_U; when 5 => g_code := G_T; when 6 => g_code := G_COLON;
                      when 8 => g_code := G_B; when 9 => g_code := G_T; when 10 => g_code := G_N;
                      when 11 => g_code := G_0; when 12 => g_code := G_DASH; when 13 => g_code := G_3;
                      when others => g_code := G_SPACE;
                    end case;
                    if font_pixel(g_code, g_col, g_row) then
                      red := x"94"; green := x"A3"; blue := x"B8";
                    end if;
                  end if;
                end if;

              -- Footer controls hint (y = 568..596): "SW0-3:LEVEL  BTN0:PLAY"
              elsif y_val >= 568 and y_val < 596 then
                y_off  := to_unsigned(y_val - 568, 7);
                ch_idx := to_integer(menu_xu(9 downto 5));
                g_col  := to_integer(menu_xu(4 downto 2));
                g_row  := to_integer(y_off(4 downto 2));
                g_code := G_SPACE;
                case ch_idx is
                  when 1 => g_code := G_S; when 2 => g_code := G_W; when 3 => g_code := G_0;
                  when 4 => g_code := G_DASH; when 5 => g_code := G_3; when 6 => g_code := G_COLON;
                  when 7 => g_code := G_L; when 8 => g_code := G_E; when 9 => g_code := G_V;
                  when 10 => g_code := G_E; when 11 => g_code := G_L;
                  when 14 => g_code := G_B; when 15 => g_code := G_T; when 16 => g_code := G_N;
                  when 17 => g_code := G_0; when 18 => g_code := G_COLON;
                  when 19 => g_code := G_P; when 20 => g_code := G_L; when 21 => g_code := G_A;
                  when 22 => g_code := G_Y;
                  when others => g_code := G_SPACE;
                end case;
                if font_pixel(g_code, g_col, g_row) then
                  red := x"94"; green := x"A3"; blue := x"B8";
                end if;
              end if;
            end if;

          elsif x_val >= PLAYFIELD_X0 and x_val < PLAYFIELD_X1 then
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

            -- Subtle lane button indicator ("B0".."B3") below the judgment line
            if y_val >= 636 and y_val < 664 and lane_x >= 48 and lane_x < 112 then
              key_x_off := to_unsigned(lane_x - 48, 8);
              y_off     := to_unsigned(y_val - 636, 7);
              ch_idx    := to_integer(key_x_off(7 downto 5));
              g_col     := to_integer(key_x_off(4 downto 2));
              g_row     := to_integer(y_off(4 downto 2));
              if ch_idx = 0 then
                g_code := G_B;
              else
                g_code := lane_idx;
              end if;
              if font_pixel(g_code, g_col, g_row) then
                if button_level_i(lane_idx) = '1' then
                  red := x"38"; green := x"BD"; blue := x"F8";
                else
                  red := x"47"; green := x"55"; blue := x"69";
                end if;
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
            hud_x  := x_val - HUD_X0;
            hud_xu := to_unsigned(hud_x, 8);

            -- --------------------------------------------------------------
            -- Card 1: STATUS (y = 48..111)
            -- --------------------------------------------------------------
            if y_val >= 48 and y_val < 112 then
              red := x"11"; green := x"1B"; blue := x"2E";
              case game_state_i is
                when STATE_READY   => st_r := x"38"; st_g := x"BD"; st_b := x"F8";
                when STATE_PLAYING => st_r := x"22"; st_g := x"C5"; st_b := x"5E";
                when STATE_PAUSED  => st_r := x"F5"; st_g := x"9E"; st_b := x"0B";
                when STATE_RESULTS => st_r := x"A8"; st_g := x"55"; st_b := x"F7";
                when others        => st_r := x"94"; st_g := x"A3"; st_b := x"B8";
              end case;

              if y_val < 52 then
                red := st_r; green := st_g; blue := st_b;
              elsif y_val >= 56 and y_val < 70 then
                -- Small 2x label: "STATUS"
                y_off  := to_unsigned(y_val - 56, 7);
                ch_idx := to_integer(hud_xu(7 downto 4));
                g_col  := to_integer(hud_xu(3 downto 1));
                g_row  := to_integer(y_off(3 downto 1));
                case ch_idx is
                  when 1 => g_code := G_S;
                  when 2 => g_code := G_T;
                  when 3 => g_code := G_A;
                  when 4 => g_code := G_T;
                  when 5 => g_code := G_U;
                  when 6 => g_code := G_S;
                  when others => g_code := G_SPACE;
                end case;
                if font_pixel(g_code, g_col, g_row) then
                  red := x"94"; green := x"A3"; blue := x"B8";
                end if;
              elsif y_val >= 76 and y_val < 104 then
                -- Medium 4x state word: READY / PLAYING / PAUSED / RESULTS / MENU
                y_off  := to_unsigned(y_val - 76, 7);
                ch_idx := to_integer(hud_xu(7 downto 5));
                g_col  := to_integer(hud_xu(4 downto 2));
                g_row  := to_integer(y_off(4 downto 2));
                g_code := G_SPACE;
                case game_state_i is
                  when STATE_READY =>
                    case ch_idx is
                      when 1 => g_code := G_R;
                      when 2 => g_code := G_E;
                      when 3 => g_code := G_A;
                      when 4 => g_code := G_D;
                      when 5 => g_code := G_Y;
                      when others => g_code := G_SPACE;
                    end case;
                  when STATE_PLAYING =>
                    case ch_idx is
                      when 0 => g_code := G_P;
                      when 1 => g_code := G_L;
                      when 2 => g_code := G_A;
                      when 3 => g_code := G_Y;
                      when 4 => g_code := G_I;
                      when 5 => g_code := G_N;
                      when 6 => g_code := G_G;
                      when others => g_code := G_SPACE;
                    end case;
                  when STATE_PAUSED =>
                    case ch_idx is
                      when 1 => g_code := G_P;
                      when 2 => g_code := G_A;
                      when 3 => g_code := G_U;
                      when 4 => g_code := G_S;
                      when 5 => g_code := G_E;
                      when 6 => g_code := G_D;
                      when others => g_code := G_SPACE;
                    end case;
                  when STATE_RESULTS =>
                    case ch_idx is
                      when 0 => g_code := G_R;
                      when 1 => g_code := G_E;
                      when 2 => g_code := G_S;
                      when 3 => g_code := G_U;
                      when 4 => g_code := G_L;
                      when 5 => g_code := G_T;
                      when 6 => g_code := G_S;
                      when others => g_code := G_SPACE;
                    end case;
                  when others =>
                    case ch_idx is
                      when 2 => g_code := G_M;
                      when 3 => g_code := G_E;
                      when 4 => g_code := G_N;
                      when 5 => g_code := G_U;
                      when others => g_code := G_SPACE;
                    end case;
                end case;
                if font_pixel(g_code, g_col, g_row) then
                  red := st_r; green := st_g; blue := st_b;
                end if;
              end if;

            -- --------------------------------------------------------------
            -- Card 2: SCORE (y = 136..247) - 7-digit decimal score + bar
            -- --------------------------------------------------------------
            elsif y_val >= 136 and y_val < 248 then
              red := x"11"; green := x"1B"; blue := x"2E";
              if y_val < 140 then
                red := x"A8"; green := x"55"; blue := x"F7";
              elsif y_val >= 148 and y_val < 162 then
                -- Small 2x label: "SCORE"
                y_off  := to_unsigned(y_val - 148, 7);
                ch_idx := to_integer(hud_xu(7 downto 4));
                g_col  := to_integer(hud_xu(3 downto 1));
                g_row  := to_integer(y_off(3 downto 1));
                case ch_idx is
                  when 1 => g_code := G_S;
                  when 2 => g_code := G_C;
                  when 3 => g_code := G_O;
                  when 4 => g_code := G_R;
                  when 5 => g_code := G_E;
                  when others => g_code := G_SPACE;
                end case;
                if font_pixel(g_code, g_col, g_row) then
                  red := x"C0"; green := x"84"; blue := x"FC";
                end if;
              elsif y_val >= 172 and y_val < 200 then
                -- Medium 4x 7-digit decimal score (chars 0..6 -> 7 digits, zero-padded)
                y_off  := to_unsigned(y_val - 172, 7);
                ch_idx := to_integer(hud_xu(7 downto 5));
                g_col  := to_integer(hud_xu(4 downto 2));
                g_row  := to_integer(y_off(4 downto 2));
                if ch_idx <= 6 then
                  g_code := to_integer(score_bcd(ch_idx));
                else
                  g_code := G_SPACE;
                end if;
                if font_pixel(g_code, g_col, g_row) then
                  red := x"F8"; green := x"FA"; blue := x"FC";
                end if;
              elsif y_val >= 216 and y_val < 234 then
                score_fill := to_integer(score_i(15 downto 8));
                if hud_x < score_fill then
                  red := x"A8"; green := x"55"; blue := x"F7";
                else
                  red := x"1E"; green := x"29"; blue := x"3B";
                end if;
              end if;

            -- --------------------------------------------------------------
            -- Card 3: COMBO (y = 272..431) - BIG 8x 4-digit decimal combo + bar
            -- --------------------------------------------------------------
            elsif y_val >= 272 and y_val < 432 then
              red := x"11"; green := x"1B"; blue := x"2E";
              if y_val < 276 then
                red := x"38"; green := x"BD"; blue := x"F8";
              elsif y_val >= 284 and y_val < 298 then
                -- Small 2x label: "COMBO"
                y_off  := to_unsigned(y_val - 284, 7);
                ch_idx := to_integer(hud_xu(7 downto 4));
                g_col  := to_integer(hud_xu(3 downto 1));
                g_row  := to_integer(y_off(3 downto 1));
                case ch_idx is
                  when 1 => g_code := G_C;
                  when 2 => g_code := G_O;
                  when 3 => g_code := G_M;
                  when 4 => g_code := G_B;
                  when 5 => g_code := G_O;
                  when others => g_code := G_SPACE;
                end case;
                if font_pixel(g_code, g_col, g_row) then
                  red := x"7D"; green := x"D3"; blue := x"FC";
                end if;
              elsif y_val >= 316 and y_val < 372 then
                -- Large 8x 4-digit decimal combo (leading zeros suppressed except ones digit)
                y_off  := to_unsigned(y_val - 316, 7);
                ch_idx := to_integer(hud_xu(7 downto 6));
                g_col  := to_integer(hud_xu(5 downto 3));
                g_row  := to_integer(y_off(5 downto 3));
                show_digit := false;
                if ch_idx = 3 then
                  show_digit := true;
                elsif ch_idx = 2 and (combo_bcd(0) /= 0 or combo_bcd(1) /= 0 or combo_bcd(2) /= 0) then
                  show_digit := true;
                elsif ch_idx = 1 and (combo_bcd(0) /= 0 or combo_bcd(1) /= 0) then
                  show_digit := true;
                elsif ch_idx = 0 and combo_bcd(0) /= 0 then
                  show_digit := true;
                end if;
                if show_digit then
                  g_code := to_integer(combo_bcd(ch_idx));
                else
                  g_code := G_SPACE;
                end if;
                if font_pixel(g_code, g_col, g_row) then
                  red := x"38"; green := x"BD"; blue := x"F8";
                end if;
              elsif y_val >= 396 and y_val < 414 then
                combo_fill := to_integer(combo_i(7 downto 0)) * 4;
                if combo_i >= to_unsigned(64, 16) or combo_fill > HUD_W then
                  combo_fill := HUD_W;
                end if;
                if hud_x < combo_fill then
                  red := x"38"; green := x"BD"; blue := x"F8";
                else
                  red := x"1E"; green := x"29"; blue := x"3B";
                end if;
              end if;

            -- --------------------------------------------------------------
            -- Card 4: JUDGMENT (y = 456..559) - PERFECT / GREAT / GOOD / MISS
            -- --------------------------------------------------------------
            elsif y_val >= 456 and y_val < 560 then
              red := x"11"; green := x"1B"; blue := x"2E";
              case last_judgment_i is
                when J_PERFECT => j_r := x"38"; j_g := x"BD"; j_b := x"F8";
                when J_GREAT   => j_r := x"4A"; j_g := x"DE"; j_b := x"80";
                when J_GOOD    => j_r := x"FA"; j_g := x"CC"; j_b := x"15";
                when J_MISS    => j_r := x"EF"; j_g := x"44"; j_b := x"44";
                when others    => j_r := x"47"; j_g := x"55"; j_b := x"69";
              end case;

              if y_val < 460 then
                red := j_r; green := j_g; blue := j_b;
              elsif y_val >= 468 and y_val < 482 then
                -- Small 2x label: "JUDGE"
                y_off  := to_unsigned(y_val - 468, 7);
                ch_idx := to_integer(hud_xu(7 downto 4));
                g_col  := to_integer(hud_xu(3 downto 1));
                g_row  := to_integer(y_off(3 downto 1));
                case ch_idx is
                  when 1 => g_code := G_J;
                  when 2 => g_code := G_U;
                  when 3 => g_code := G_D;
                  when 4 => g_code := G_G;
                  when 5 => g_code := G_E;
                  when others => g_code := G_SPACE;
                end case;
                if font_pixel(g_code, g_col, g_row) then
                  red := x"94"; green := x"A3"; blue := x"B8";
                end if;
              elsif y_val >= 500 and y_val < 528 then
                -- Medium 4x judgment text
                y_off  := to_unsigned(y_val - 500, 7);
                ch_idx := to_integer(hud_xu(7 downto 5));
                g_col  := to_integer(hud_xu(4 downto 2));
                g_row  := to_integer(y_off(4 downto 2));
                g_code := G_SPACE;
                case last_judgment_i is
                  when J_PERFECT =>
                    case ch_idx is
                      when 0 => g_code := G_P;
                      when 1 => g_code := G_E;
                      when 2 => g_code := G_R;
                      when 3 => g_code := G_F;
                      when 4 => g_code := G_E;
                      when 5 => g_code := G_C;
                      when 6 => g_code := G_T;
                      when others => g_code := G_SPACE;
                    end case;
                  when J_GREAT =>
                    case ch_idx is
                      when 1 => g_code := G_G;
                      when 2 => g_code := G_R;
                      when 3 => g_code := G_E;
                      when 4 => g_code := G_A;
                      when 5 => g_code := G_T;
                      when others => g_code := G_SPACE;
                    end case;
                  when J_GOOD =>
                    case ch_idx is
                      when 2 => g_code := G_G;
                      when 3 => g_code := G_O;
                      when 4 => g_code := G_O;
                      when 5 => g_code := G_D;
                      when others => g_code := G_SPACE;
                    end case;
                  when J_MISS =>
                    case ch_idx is
                      when 2 => g_code := G_M;
                      when 3 => g_code := G_I;
                      when 4 => g_code := G_S;
                      when 5 => g_code := G_S;
                      when others => g_code := G_SPACE;
                    end case;
                  when others =>
                    case ch_idx is
                      when 2 | 3 | 4 => g_code := G_DASH;
                      when others    => g_code := G_SPACE;
                    end case;
                end case;
                if font_pixel(g_code, g_col, g_row) then
                  red := j_r; green := j_g; blue := j_b;
                end if;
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
