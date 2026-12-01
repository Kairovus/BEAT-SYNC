library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;

entity tb_test_pattern is
end entity;

architecture sim of tb_test_pattern is
  signal pixel_x       : unsigned(11 downto 0) := (others => '0');
  signal pixel_y       : unsigned(10 downto 0) := (others => '0');
  signal hsync_i       : std_logic := '0';
  signal vsync_i       : std_logic := '0';
  signal active_i      : std_logic := '1';
  signal rgb_o         : std_logic_vector(23 downto 0);
  signal hsync_o       : std_logic;
  signal vsync_o       : std_logic;
  signal active_video_o: std_logic;
begin
  dut : entity work.test_pattern
    generic map (
      H_ACTIVE => 80,
      V_ACTIVE => 4,
      BAR_COUNT => 8
    )
    port map (
      pixel_x_i => pixel_x,
      pixel_y_i => pixel_y,
      hsync_i => hsync_i,
      vsync_i => vsync_i,
      active_i => active_i,
      rgb_o => rgb_o,
      hsync_o => hsync_o,
      vsync_o => vsync_o,
      active_video_o => active_video_o
    );

  verify : process
    type color_array_t is array (0 to 7) of std_logic_vector(23 downto 0);
    constant expected_rbg : color_array_t := (
      x"FFFFFF", -- white
      x"FF00FF", -- yellow, packed RBG for RGB2DVI v1.4
      x"00FFFF", -- cyan
      x"0000FF", -- green
      x"FFFF00", -- magenta
      x"FF0000", -- red
      x"00FF00", -- blue
      x"000000"  -- black
    );
  begin
    hsync_i <= '1';
    vsync_i <= '0';
    pixel_y <= to_unsigned(2, pixel_y'length);

    for bar in 0 to 7 loop
      pixel_x <= to_unsigned(bar * 10, pixel_x'length);
      wait for 1 ns;
      assert rgb_o = expected_rbg(bar)
        report "Incorrect RBG color at color-bar boundary " & integer'image(bar)
        severity failure;
      assert hsync_o = hsync_i and vsync_o = vsync_i and active_video_o = active_i
        report "Video timing pass-through is incorrect"
        severity failure;
    end loop;

    pixel_x <= to_unsigned(0, pixel_x'length);
    active_i <= '0';
    wait for 1 ns;
    assert rgb_o = x"000000"
      report "Blanking pixels must be black"
      severity failure;
    assert active_video_o = '0'
      report "Video data-enable must pass through"
      severity failure;

    active_i <= '1';
    pixel_x <= to_unsigned(80, pixel_x'length);
    wait for 1 ns;
    assert rgb_o = x"000000"
      report "Pixels beyond the active width must be black"
      severity failure;

    report "PASS: test_pattern color bars, blanking, and timing pass-through" severity note;
    stop;
    wait;
  end process;
end architecture;
