library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;

entity tb_video_timing is
end entity;

architecture sim of tb_video_timing is
  constant H_ACTIVE     : positive := 4;
  constant H_TOTAL      : positive := 8;
  constant H_SYNC_START : natural  := 5;
  constant H_SYNC_END   : natural  := 6;
  constant V_ACTIVE     : positive := 2;
  constant V_TOTAL      : positive := 4;
  constant V_SYNC_START : natural  := 3;
  constant V_SYNC_END   : natural  := 4;

  signal clk            : std_logic := '0';
  signal rst            : std_logic := '1';
  signal source_x       : natural range 0 to H_TOTAL - 1 := H_TOTAL - 1;
  signal source_y       : natural range 0 to V_TOTAL - 1 := V_TOTAL - 1;
  signal hsync_i        : std_logic;
  signal hblank_i       : std_logic;
  signal vsync_i        : std_logic;
  signal vblank_i       : std_logic;
  signal active_video_i : std_logic;
  signal pixel_x        : unsigned(11 downto 0);
  signal pixel_y        : unsigned(10 downto 0);
  signal hsync_o        : std_logic;
  signal hblank_o       : std_logic;
  signal vsync_o        : std_logic;
  signal vblank_o       : std_logic;
  signal active_video_o : std_logic;
  signal field_o        : std_logic;
begin
  clk <= not clk after 5 ns;

  hsync_i <= '1' when source_x >= H_SYNC_START and source_x < H_SYNC_END else '0';
  hblank_i <= '1' when source_x >= H_ACTIVE else '0';
  vsync_i <= '1' when source_y >= V_SYNC_START and source_y < V_SYNC_END else '0';
  vblank_i <= '1' when source_y >= V_ACTIVE else '0';
  active_video_i <= '1' when source_x < H_ACTIVE and source_y < V_ACTIVE else '0';

  source_timing : process (clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then
        source_x <= H_TOTAL - 1;
        source_y <= V_TOTAL - 1;
      elsif source_x = H_TOTAL - 1 then
        source_x <= 0;
        if source_y = V_TOTAL - 1 then
          source_y <= 0;
        else
          source_y <= source_y + 1;
        end if;
      else
        source_x <= source_x + 1;
      end if;
    end if;
  end process;

  dut : entity work.video_timing
    generic map (
      H_ACTIVE => H_ACTIVE,
      H_TOTAL => H_TOTAL,
      H_SYNC_START => H_SYNC_START,
      H_SYNC_END => H_SYNC_END,
      V_ACTIVE => V_ACTIVE,
      V_TOTAL => V_TOTAL,
      V_SYNC_START => V_SYNC_START,
      V_SYNC_END => V_SYNC_END
    )
    port map (
      pixel_clk_i => clk,
      rst_i => rst,
      pixel_x_o => pixel_x,
      pixel_y_o => pixel_y,
      hsync_o => hsync_o,
      hblank_o => hblank_o,
      vsync_o => vsync_o,
      vblank_o => vblank_o,
      active_o => active_video_o,
      field_o => field_o
    );

  verify : process
  begin
    for i in 1 to 3 loop
      wait until rising_edge(clk);
      wait for 1 ns;
      assert active_video_o = '0' and hblank_o = '1' and vblank_o = '1'
        report "Reset must hold the raster in blanking"
        severity failure;
    end loop;

    wait until falling_edge(clk);
    rst <= '0';

    for i in 0 to H_TOTAL * V_TOTAL * 2 - 1 loop
      wait until rising_edge(clk);
      wait for 1 ns;
      assert pixel_x = to_unsigned(source_x, pixel_x'length)
        report "Horizontal counter does not match the pixel position"
        severity failure;
      assert pixel_y = to_unsigned(source_y, pixel_y'length)
        report "Vertical counter does not match the line position"
        severity failure;
      assert hsync_o = hsync_i and hblank_o = hblank_i
        report "Horizontal timing output is incorrect"
        severity failure;
      assert vsync_o = vsync_i and vblank_o = vblank_i
        report "Vertical timing output is incorrect"
        severity failure;
      assert active_video_o = active_video_i
        report "Active-video region is incorrect"
        severity failure;
      assert field_o = '0'
        report "Progressive timing must keep the field flag low"
        severity failure;
    end loop;

    report "PASS: video_timing counters, blanking, sync, and reset" severity note;
    stop;
    wait;
  end process;
end architecture;
