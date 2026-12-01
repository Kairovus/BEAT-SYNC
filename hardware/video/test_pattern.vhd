library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity test_pattern is
  generic (
    H_ACTIVE : positive := 1280;
    V_ACTIVE : positive := 720;
    BAR_COUNT : positive := 8
  );
  port (
    pixel_x_i    : in  unsigned(11 downto 0);
    pixel_y_i    : in  unsigned(10 downto 0);
    hsync_i      : in  std_logic;
    vsync_i      : in  std_logic;
    active_i     : in  std_logic;
    rgb_o        : out std_logic_vector(23 downto 0);
    hsync_o      : out std_logic;
    vsync_o      : out std_logic;
    active_video_o : out std_logic
  );

  attribute X_INTERFACE_INFO : string;
  attribute X_INTERFACE_INFO of rgb_o : signal is
    "xilinx.com:interface:vid_io:1.0 RGB DATA";
  attribute X_INTERFACE_INFO of active_video_o : signal is
    "xilinx.com:interface:vid_io:1.0 RGB ACTIVE_VIDEO";
  attribute X_INTERFACE_INFO of hsync_o : signal is
    "xilinx.com:interface:vid_io:1.0 RGB HSYNC";
  attribute X_INTERFACE_INFO of vsync_o : signal is
    "xilinx.com:interface:vid_io:1.0 RGB VSYNC";
end entity;

architecture rtl of test_pattern is
begin
  assert H_ACTIVE mod BAR_COUNT = 0
    report "H_ACTIVE must divide evenly into BAR_COUNT color bars"
    severity failure;

  hsync_o <= hsync_i;
  vsync_o <= vsync_i;
  active_video_o <= active_i;

  process (all)
    variable x_value   : natural;
    variable y_value   : natural;
    variable bar_index : natural;
    variable red       : std_logic_vector(7 downto 0);
    variable green     : std_logic_vector(7 downto 0);
    variable blue      : std_logic_vector(7 downto 0);
  begin
    red := x"00";
    green := x"00";
    blue := x"00";
    x_value := to_integer(pixel_x_i);
    y_value := to_integer(pixel_y_i);

    if active_i = '1' and x_value < H_ACTIVE and y_value < V_ACTIVE then
      bar_index := x_value / (H_ACTIVE / BAR_COUNT);
      case bar_index is
        when 0 => red := x"FF"; green := x"FF"; blue := x"FF"; -- white
        when 1 => red := x"FF"; green := x"FF"; blue := x"00"; -- yellow
        when 2 => red := x"00"; green := x"FF"; blue := x"FF"; -- cyan
        when 3 => red := x"00"; green := x"FF"; blue := x"00"; -- green
        when 4 => red := x"FF"; green := x"00"; blue := x"FF"; -- magenta
        when 5 => red := x"FF"; green := x"00"; blue := x"00"; -- red
        when 6 => red := x"00"; green := x"00"; blue := x"FF"; -- blue
        when others => null; -- black
      end case;
    end if;

    -- Digilent RGB2DVI v1.4 expects the byte order R,B,G on vid_pData.
    rgb_o <= red & blue & green;
  end process;
end architecture;
