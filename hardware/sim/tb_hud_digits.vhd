library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;
use work.beat_sync_pkg.all;

entity tb_hud_digits is
end entity;

architecture sim of tb_hud_digits is
  constant CLK_PERIOD : time := 13.468 ns; -- 74.25 MHz

  signal clk_i           : std_logic := '0';
  signal rst_i           : std_logic := '1';
  signal frame_update_i  : std_logic := '0';
  signal x_i             : unsigned(11 downto 0) := (others => '0');
  signal y_i             : unsigned(10 downto 0) := (others => '0');
  signal hsync_i         : std_logic := '0';
  signal vsync_i         : std_logic := '0';
  signal active_video_i  : std_logic := '0';
  signal song_time_ms_i  : unsigned(31 downto 0) := (others => '0');
  signal pool_valid_i    : pool_valid_t := (others => (others => '0'));
  signal pool_start_ms_i : pool_times_t := (others => (others => (others => '0')));
  signal pool_end_ms_i   : pool_times_t := (others => (others => (others => '0')));
  signal pool_hold_i     : pool_hold_t := (others => (others => '0'));
  signal button_level_i  : std_logic_vector(NUM_LANES - 1 downto 0) := (others => '0');
  signal game_state_i    : std_logic_vector(2 downto 0) := STATE_PLAYING;
  signal last_judgment_i : judgment_t := J_PERFECT;
  signal score_i         : unsigned(31 downto 0) := to_unsigned(1510, 32);
  signal combo_i         : unsigned(15 downto 0) := to_unsigned(42, 16);
  signal rgb_o           : std_logic_vector(23 downto 0);
  signal hsync_o         : std_logic;
  signal vsync_o         : std_logic;
  signal active_video_o  : std_logic;
begin
  clk_i <= not clk_i after CLK_PERIOD / 2;

  dut : entity work.graphics_renderer
    generic map (
      PACK_RBG_FOR_RGB2DVI => false
    )
    port map (
      clk_i           => clk_i,
      rst_i           => rst_i,
      frame_update_i  => frame_update_i,
      x_i             => x_i,
      y_i             => y_i,
      hsync_i         => hsync_i,
      vsync_i         => vsync_i,
      active_video_i  => active_video_i,
      song_time_ms_i  => song_time_ms_i,
      pool_valid_i    => pool_valid_i,
      pool_start_ms_i => pool_start_ms_i,
      pool_end_ms_i   => pool_end_ms_i,
      pool_hold_i     => pool_hold_i,
      button_level_i  => button_level_i,
      game_state_i    => game_state_i,
      last_judgment_i => last_judgment_i,
      score_i         => score_i,
      combo_i         => combo_i,
      rgb_o           => rgb_o,
      hsync_o         => hsync_o,
      vsync_o         => vsync_o,
      active_video_o  => active_video_o
    );

  stim : process
    procedure sample_px(px : natural; py : natural; expected : std_logic_vector(23 downto 0); msg : string) is
    begin
      wait until falling_edge(clk_i);
      x_i            <= to_unsigned(px, 12);
      y_i            <= to_unsigned(py, 11);
      active_video_i <= '1';
      wait until rising_edge(clk_i);
      wait for 1 ns;
      assert rgb_o = expected report msg severity failure;
    end procedure;
  begin
    wait for 100 ns;
    rst_i <= '0';
    wait until falling_edge(clk_i);
    frame_update_i <= '1';
    wait until rising_edge(clk_i);
    wait until falling_edge(clk_i);
    frame_update_i <= '0';

    -- Wait for 24-cycle Double-Dabble BCD conversion to finish
    for i in 1 to 32 loop
      wait until rising_edge(clk_i);
    end loop;

    -- SCORE = 0001510:
    -- Digit 3 ('1') is at hud_x = 3*32 .. 3*32+19 -> x = 992 + 96 = 1088, y = 172..199
    -- For '1', col=2 (dx=8), row=0 (dy=0) is LIT (x=1096, y=172 -> white 0xF8FAFC)
    -- col=0 (dx=0), row=0 (dy=0) is DARK (x=1088, y=172 -> card bg 0x111B2E)
    sample_px(1096, 172, x"F8FAFC", "SCORE digit 3 ('1') center pixel must be lit");
    sample_px(1088, 172, x"111B2E", "SCORE digit 3 ('1') top-left pixel must be background");

    -- Digit 4 ('5') is at hud_x = 4*32 = 128 -> x = 1120, y = 172
    -- For '5', col=0 (dx=0), row=0 (dy=0) is LIT (top bar "11111")
    sample_px(1120, 172, x"F8FAFC", "SCORE digit 4 ('5') top-left pixel must be lit");

    -- Digit 6 ('0') is at hud_x = 6*32 = 192 -> x = 1184, y = 172
    -- For '0', col=1 (dx=4), row=0 (dy=0) is LIT ("01110")
    sample_px(1188, 172, x"F8FAFC", "SCORE digit 6 ('0') top pixel must be lit");
    sample_px(1184, 172, x"111B2E", "SCORE digit 6 ('0') corner pixel must be background");

    -- COMBO = 42 ("  42"):
    -- Digit 0 and 1 must be suppressed (blank card bg 0x111B2E)
    sample_px(992 + 16, 316, x"111B2E", "COMBO leading zero digit 0 must be suppressed");
    sample_px(992 + 64 + 16, 316, x"111B2E", "COMBO leading zero digit 1 must be suppressed");
    -- Digit 2 ('4') is at hud_x = 2*64 = 128 -> x = 1120, y = 316..371
    -- For '4', row=4 (dy=32 -> y=348) is full bar "11111" -> col=0 (x=1120) must be cyan 0x38BDF8
    sample_px(1120, 348, x"38BDF8", "COMBO tens digit ('4') horizontal bar must be cyan");
    -- Digit 3 ('2') is at hud_x = 3*64 = 192 -> x = 1184, y = 316..371
    -- For '2', row=6 (dy=48 -> y=364) is full bar "11111" -> col=0 (x=1184) must be cyan 0x38BDF8
    sample_px(1184, 364, x"38BDF8", "COMBO ones digit ('2') bottom bar must be cyan");

    -- JUDGMENT = PERFECT: char 0 ('P') at x=992, y=500 -> col=0, row=0 is LIT cyan 0x38BDF8
    sample_px(992, 500, x"38BDF8", "JUDGMENT 'P' top-left pixel must be cyan");

    report "ALL_HUD_DIGITS_TESTS_PASSED" severity note;
    stop;
    wait;
  end process;
end architecture;
