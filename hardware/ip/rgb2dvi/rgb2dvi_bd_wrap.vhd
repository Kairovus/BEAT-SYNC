library ieee;
use ieee.std_logic_1164.all;

-- Self-contained VHDL-93 module-reference wrapper around Digilent rgb2dvi v1.4
-- with the verified Zybo Z7-10 720p configuration (internal PLL, kClkRange=2,
-- active-high aRst).
entity rgb2dvi_bd_wrap is
  port (
    TMDS_Clk_p  : out std_logic;
    TMDS_Clk_n  : out std_logic;
    TMDS_Data_p : out std_logic_vector(2 downto 0);
    TMDS_Data_n : out std_logic_vector(2 downto 0);
    aRst        : in  std_logic;
    vid_pData   : in  std_logic_vector(23 downto 0);
    vid_pVDE    : in  std_logic;
    vid_pHSync  : in  std_logic;
    vid_pVSync  : in  std_logic;
    PixelClk    : in  std_logic
  );
end entity;

architecture rtl of rgb2dvi_bd_wrap is
  component rgb2dvi is
    generic (
      kGenerateSerialClk : boolean;
      kClkPrimitive      : string;
      kRstActiveHigh     : boolean;
      kClkRange          : integer;
      kD0Swap            : boolean;
      kD1Swap            : boolean;
      kD2Swap            : boolean;
      kClkSwap           : boolean
    );
    port (
      TMDS_Clk_p  : out std_logic;
      TMDS_Clk_n  : out std_logic;
      TMDS_Data_p : out std_logic_vector(2 downto 0);
      TMDS_Data_n : out std_logic_vector(2 downto 0);
      aRst        : in  std_logic;
      aRst_n      : in  std_logic;
      vid_pData   : in  std_logic_vector(23 downto 0);
      vid_pVDE    : in  std_logic;
      vid_pHSync  : in  std_logic;
      vid_pVSync  : in  std_logic;
      PixelClk    : in  std_logic;
      SerialClk   : in  std_logic
    );
  end component;
begin
  u_rgb2dvi : rgb2dvi
    generic map (
      kGenerateSerialClk => true,
      kClkPrimitive      => "PLL",
      kRstActiveHigh     => true,
      kClkRange          => 2,
      kD0Swap            => false,
      kD1Swap            => false,
      kD2Swap            => false,
      kClkSwap           => false
    )
    port map (
      TMDS_Clk_p  => TMDS_Clk_p,
      TMDS_Clk_n  => TMDS_Clk_n,
      TMDS_Data_p => TMDS_Data_p,
      TMDS_Data_n => TMDS_Data_n,
      aRst        => aRst,
      aRst_n      => '1',
      vid_pData   => vid_pData,
      vid_pVDE    => vid_pVDE,
      vid_pHSync  => vid_pHSync,
      vid_pVSync  => vid_pVSync,
      PixelClk    => PixelClk,
      SerialClk   => '0'
    );
end architecture;
