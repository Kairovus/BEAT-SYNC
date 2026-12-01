library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity video_timing is
  generic (
    H_ACTIVE      : positive := 1280;
    H_TOTAL       : positive := 1650;
    H_SYNC_START  : natural  := 1390;
    H_SYNC_END    : natural  := 1430;
    V_ACTIVE      : positive := 720;
    V_TOTAL       : positive := 750;
    V_SYNC_START  : natural  := 725;
    V_SYNC_END    : natural  := 730
  );
  port (
    pixel_clk_i : in  std_logic;
    rst_i       : in  std_logic;
    pixel_x_o   : out unsigned(11 downto 0);
    pixel_y_o   : out unsigned(10 downto 0);
    hsync_o     : out std_logic;
    hblank_o    : out std_logic;
    vsync_o     : out std_logic;
    vblank_o    : out std_logic;
    active_o    : out std_logic;
    field_o     : out std_logic
  );

  attribute X_INTERFACE_INFO : string;
  attribute X_INTERFACE_PARAMETER : string;
  attribute X_INTERFACE_INFO of pixel_clk_i : signal is
    "xilinx.com:signal:clock:1.0 pixel_clk CLK";
  attribute X_INTERFACE_PARAMETER of pixel_clk_i : signal is
    "XIL_INTERFACENAME pixel_clk, ASSOCIATED_RESET rst_i, FREQ_HZ 74250000";
  attribute X_INTERFACE_INFO of rst_i : signal is
    "xilinx.com:signal:reset:1.0 rst_i RST";
  attribute X_INTERFACE_PARAMETER of rst_i : signal is
    "XIL_INTERFACENAME rst_i, POLARITY ACTIVE_HIGH";
  attribute X_INTERFACE_INFO of hsync_o : signal is
    "xilinx.com:interface:video_timing:2.0 VTC_TIMING HSYNC";
  attribute X_INTERFACE_INFO of hblank_o : signal is
    "xilinx.com:interface:video_timing:2.0 VTC_TIMING HBLANK";
  attribute X_INTERFACE_INFO of vsync_o : signal is
    "xilinx.com:interface:video_timing:2.0 VTC_TIMING VSYNC";
  attribute X_INTERFACE_INFO of vblank_o : signal is
    "xilinx.com:interface:video_timing:2.0 VTC_TIMING VBLANK";
  attribute X_INTERFACE_INFO of active_o : signal is
    "xilinx.com:interface:video_timing:2.0 VTC_TIMING ACTIVE_VIDEO";
  attribute X_INTERFACE_INFO of field_o : signal is
    "xilinx.com:interface:video_timing:2.0 VTC_TIMING FIELD";
end entity;

architecture rtl of video_timing is
  signal h_count : natural range 0 to H_TOTAL - 1 := 0;
  signal v_count : natural range 0 to V_TOTAL - 1 := 0;
begin
  assert H_ACTIVE < H_TOTAL
    report "H_ACTIVE must be less than H_TOTAL"
    severity failure;
  assert V_ACTIVE < V_TOTAL
    report "V_ACTIVE must be less than V_TOTAL"
    severity failure;
  assert H_SYNC_START < H_SYNC_END and H_SYNC_END <= H_TOTAL
    report "Horizontal sync interval is outside the line"
    severity failure;
  assert V_SYNC_START < V_SYNC_END and V_SYNC_END <= V_TOTAL
    report "Vertical sync interval is outside the frame"
    severity failure;

  process (pixel_clk_i)
  begin
    if rising_edge(pixel_clk_i) then
      if rst_i = '1' then
        -- Release into pixel (0,0) on the first clock after reset.
        h_count <= H_TOTAL - 1;
        v_count <= V_TOTAL - 1;
      elsif h_count = H_TOTAL - 1 then
        h_count <= 0;
        if v_count = V_TOTAL - 1 then
          v_count <= 0;
        else
          v_count <= v_count + 1;
        end if;
      else
        h_count <= h_count + 1;
      end if;
    end if;
  end process;

  pixel_x_o <= to_unsigned(h_count, pixel_x_o'length);
  pixel_y_o <= to_unsigned(v_count, pixel_y_o'length);
  hsync_o <= '1' when h_count >= H_SYNC_START and h_count < H_SYNC_END else '0';
  hblank_o <= '1' when h_count >= H_ACTIVE else '0';
  vsync_o <= '1' when v_count >= V_SYNC_START and v_count < V_SYNC_END else '0';
  vblank_o <= '1' when v_count >= V_ACTIVE else '0';
  active_o <= '1' when h_count < H_ACTIVE and v_count < V_ACTIVE else '0';
  field_o <= '0';
end architecture;
