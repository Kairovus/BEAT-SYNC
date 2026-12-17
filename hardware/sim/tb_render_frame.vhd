library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;
use std.env.all;
use work.beat_sync_pkg.all;

-- Renders two exact 1280x720 frames directly from the synthesizable VHDL
-- graphics_renderer (1: Standalone Menu screen, 2: Gameplay screen with notes,
-- active hold note clamped at JUDGE_Y, and HUD) as ASCII PPM images.
entity tb_render_frame is
end entity;

architecture sim of tb_render_frame is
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
  signal pool_hold_i     : pool_hold_t  := (others => (others => '0'));
  signal pool_holding_i  : pool_hold_t  := (others => (others => '0'));
  signal button_level_i  : std_logic_vector(3 downto 0) := (others => '0');
  signal game_state_i    : std_logic_vector(2 downto 0) := STATE_MENU;
  signal last_judgment_i : judgment_t := J_NONE;
  signal score_i         : unsigned(31 downto 0) := (others => '0');
  signal combo_i         : unsigned(15 downto 0) := (others => '0');
  signal ui_mode_i       : std_logic_vector(2 downto 0) := UI_MODE_MENU;
  signal menu_selected_i : unsigned(3 downto 0) := to_unsigned(1, 4);
  signal menu_count_i    : unsigned(7 downto 0) := to_unsigned(2, 8);
  signal menu_error_i    : unsigned(3 downto 0) := (others => '0');
  signal kbd_connected_i : std_logic := '1';
  signal menu_time_bcd_i : std_logic_vector(15 downto 0) := x"0217"; -- 02:17
  signal menu_title_i    : menu_title_t  := MENU_TITLE_BLANK;
  signal menu_artist_i   : menu_artist_t := MENU_ARTIST_BLANK;
  signal menu_diff_i     : menu_diff_t   := MENU_DIFF_BLANK;

  signal rgb_o           : std_logic_vector(23 downto 0);
  signal hsync_o         : std_logic;
  signal vsync_o         : std_logic;
  signal active_video_o  : std_logic;

  function str_to_title(s : string) return menu_title_t is
    variable res : menu_title_t := MENU_TITLE_BLANK;
  begin
    for i in s'range loop
      if (i - s'low) < MENU_TITLE_CHARS then
        res(i - s'low) := std_logic_vector(to_unsigned(character'pos(s(i)), 8));
      end if;
    end loop;
    return res;
  end function;

  function str_to_artist(s : string) return menu_artist_t is
    variable res : menu_artist_t := MENU_ARTIST_BLANK;
  begin
    for i in s'range loop
      if (i - s'low) < MENU_ARTIST_CHARS then
        res(i - s'low) := std_logic_vector(to_unsigned(character'pos(s(i)), 8));
      end if;
    end loop;
    return res;
  end function;

  function str_to_diff(s : string) return menu_diff_t is
    variable res : menu_diff_t := MENU_DIFF_BLANK;
  begin
    for i in s'range loop
      if (i - s'low) < MENU_DIFF_CHARS then
        res(i - s'low) := std_logic_vector(to_unsigned(character'pos(s(i)), 8));
      end if;
    end loop;
    return res;
  end function;
begin
  clk_i <= not clk_i after CLK_PERIOD / 2;

  dut : entity work.graphics_renderer
    generic map (
      PACK_RBG_FOR_RGB2DVI => false -- Standard RGB888 for direct PPM dump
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
      pool_holding_i  => pool_holding_i,
      button_level_i  => button_level_i,
      game_state_i    => game_state_i,
      last_judgment_i => last_judgment_i,
      score_i         => score_i,
      combo_i         => combo_i,
      ui_mode_i       => ui_mode_i,
      menu_selected_i => menu_selected_i,
      menu_count_i    => menu_count_i,
      menu_error_i    => menu_error_i,
      kbd_connected_i => kbd_connected_i,
      menu_time_bcd_i => menu_time_bcd_i,
      menu_title_i    => menu_title_i,
      menu_artist_i   => menu_artist_i,
      menu_diff_i     => menu_diff_i,
      rgb_o           => rgb_o,
      hsync_o         => hsync_o,
      vsync_o         => vsync_o,
      active_video_o  => active_video_o
    );

  render : process
    procedure dump_frame(filename : string) is
      file f     : text open write_mode is filename;
      variable l : line;
      variable r, g, b : integer;
    begin
      -- Trigger VBLANK precompute (35 cycles)
      wait until falling_edge(clk_i);
      frame_update_i <= '1';
      wait until rising_edge(clk_i);
      wait until falling_edge(clk_i);
      frame_update_i <= '0';
      for i in 1 to 40 loop
        wait until rising_edge(clk_i);
      end loop;

      write(l, string'("P3"));
      writeline(f, l);
      write(l, string'("1280 720"));
      writeline(f, l);
      write(l, string'("255"));
      writeline(f, l);

      active_video_i <= '1';
      for py in 0 to 719 loop
        y_i <= to_unsigned(py, 11);
        for px in 0 to 1279 loop
          x_i <= to_unsigned(px, 12);
          wait until rising_edge(clk_i);
          wait for 1 ns;
          r := to_integer(unsigned(rgb_o(23 downto 16)));
          g := to_integer(unsigned(rgb_o(15 downto 8)));
          b := to_integer(unsigned(rgb_o(7 downto 0)));
          write(l, r);
          write(l, ' ');
          write(l, g);
          write(l, ' ');
          write(l, b);
          if (px mod 8) = 7 or px = 1279 then
            writeline(f, l);
          else
            write(l, ' ');
          end if;
        end loop;
      end loop;
      active_video_i <= '0';
      file_close(f);
      report "Wrote exact RTL frame: " & filename severity note;
    end procedure;
  begin
    wait for 100 ns;
    rst_i <= '0';

    -- Frame 1: Standalone HDMI Menu Overlay
    ui_mode_i       <= UI_MODE_MENU;
    menu_title_i    <= str_to_title("TOUT EST BIEN");
    menu_artist_i   <= str_to_artist("SAMPLE TRACK");
    menu_diff_i     <= str_to_diff("EASY");
    menu_selected_i <= to_unsigned(1, 4);
    menu_count_i    <= to_unsigned(2, 8);
    menu_time_bcd_i <= x"0217";
    kbd_connected_i <= '1';
    dump_frame("rtl_frame_menu.ppm");

    -- Frame 2: Live Gameplay with Tap Notes, Incoming Hold, and Actively-Held Hold Clamped at JUDGE_Y
    ui_mode_i       <= UI_MODE_GAMEPLAY;
    game_state_i    <= STATE_PLAYING;
    song_time_ms_i  <= to_unsigned(1000, 32);
    score_i         <= to_unsigned(18450, 32);
    combo_i         <= to_unsigned(42, 16);
    last_judgment_i <= J_PERFECT;
    button_level_i  <= "0010"; -- Lane 1 held down!

    -- Lane 0: two upcoming tap notes
    pool_valid_i(0)(0)    <= '1';
    pool_start_ms_i(0)(0) <= to_unsigned(1220, 32);
    pool_valid_i(0)(1)    <= '1';
    pool_start_ms_i(0)(1) <= to_unsigned(1650, 32);

    -- Lane 1: actively held hold note (started at 800, ends at 1420 -> clamped at JUDGE_Y!)
    pool_valid_i(1)(0)    <= '1';
    pool_hold_i(1)(0)     <= '1';
    pool_holding_i(1)(0)  <= '1';
    pool_start_ms_i(1)(0) <= to_unsigned(800, 32);
    pool_end_ms_i(1)(0)   <= to_unsigned(1420, 32);

    -- Lane 2: incoming hold note (1350..1850)
    pool_valid_i(2)(0)    <= '1';
    pool_hold_i(2)(0)     <= '1';
    pool_start_ms_i(2)(0) <= to_unsigned(1350, 32);
    pool_end_ms_i(2)(0)   <= to_unsigned(1850, 32);

    -- Lane 3: tap note approaching receptor
    pool_valid_i(3)(0)    <= '1';
    pool_start_ms_i(3)(0) <= to_unsigned(1100, 32);

    dump_frame("rtl_frame_gameplay.ppm");

    report "PASS: RTL exact 1280x720 HDMI frames rendered" severity note;
    stop;
    wait;
  end process;
end architecture;
