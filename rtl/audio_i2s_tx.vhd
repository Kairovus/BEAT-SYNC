library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- Master I2S transmitter for the Digilent Zybo Z7-10 SSM2603 audio codec.
-- Derives MCLK (CLK_HZ / MCLK_DIV = 12.5 MHz @ 50 MHz), BCLK (MCLK / 4 = 3.125 MHz),
-- and PBLRC (BCLK / 64 = 48.828 kHz) synchronously from clk_i, and shifts 16-bit
-- signed stereo PCM samples MSB-first in standard I2S format (1-BCLK delay after
-- PBLRC transition, data updated on BCLK falling edge).
entity audio_i2s_tx is
  generic (
    MCLK_DIV : positive := 4  -- 50 MHz / 4 = 12.5 MHz MCLK
  );
  port (
    clk_i         : in  std_logic;
    rst_i         : in  std_logic;
    enable_i      : in  std_logic := '1';
    pcm_left_i    : in  signed(15 downto 0);
    pcm_right_i   : in  signed(15 downto 0);
    sample_tick_o : out std_logic;
    ac_mclk_o     : out std_logic;
    ac_bclk_o     : out std_logic;
    ac_pblrc_o    : out std_logic;
    ac_pbdat_o    : out std_logic;
    ac_muten_o    : out std_logic
  );
end entity;

architecture rtl of audio_i2s_tx is
  constant MCLK_HALF : positive := MCLK_DIV / 2;

  signal mclk_cnt    : natural range 0 to MCLK_HALF - 1 := 0;
  signal mclk_r      : std_logic := '0';
  signal bclk_div    : natural range 0 to 3 := 0; -- 2 MCLK cycles per BCLK half-period (MCLK / 4)
  signal bclk_r      : std_logic := '0';
  signal bit_idx     : natural range 0 to 63 := 0; -- 0..31 Left (LRC=0), 32..63 Right (LRC=1)
  signal shift_l     : std_logic_vector(15 downto 0) := (others => '0');
  signal shift_r     : std_logic_vector(15 downto 0) := (others => '0');
  signal pblrc_r     : std_logic := '0';
  signal pbdat_r     : std_logic := '0';
  signal tick_r      : std_logic := '0';
begin
  process (clk_i)
    variable next_bit : natural range 0 to 63;
  begin
    if rising_edge(clk_i) then
      tick_r <= '0';

      if rst_i = '1' then
        mclk_cnt <= 0;
        mclk_r   <= '0';
        bclk_div <= 0;
        bclk_r   <= '0';
        bit_idx  <= 0;
        shift_l  <= (others => '0');
        shift_r  <= (others => '0');
        pblrc_r  <= '0';
        pbdat_r  <= '0';
      else
        if mclk_cnt = MCLK_HALF - 1 then
          mclk_cnt <= 0;
          mclk_r   <= not mclk_r;

          -- Advance BCLK on MCLK rising edge (mclk_r transitioning 0 -> 1)
          if mclk_r = '0' then
            if bclk_div = 1 then
              bclk_div <= 0;
              bclk_r   <= not bclk_r;

              -- Update I2S outputs on BCLK falling edge (bclk_r transitioning 1 -> 0)
              if bclk_r = '1' then
                if bit_idx = 63 then
                  next_bit := 0;
                  shift_l  <= std_logic_vector(pcm_left_i);
                  shift_r  <= std_logic_vector(pcm_right_i);
                  tick_r   <= enable_i;
                else
                  next_bit := bit_idx + 1;
                end if;
                bit_idx <= next_bit;

                if next_bit < 32 then
                  pblrc_r <= '0';
                  -- Standard I2S: bit 0 is dummy 1-BCLK delay; bits 1..16 carry MSB..LSB
                  if enable_i = '1' and next_bit >= 1 and next_bit <= 16 then
                    pbdat_r <= shift_l(16 - next_bit);
                  else
                    pbdat_r <= '0';
                  end if;
                else
                  pblrc_r <= '1';
                  if enable_i = '1' and next_bit >= 33 and next_bit <= 48 then
                    pbdat_r <= shift_r(48 - next_bit);
                  else
                    pbdat_r <= '0';
                  end if;
                end if;
              end if;
            else
              bclk_div <= bclk_div + 1;
            end if;
          end if;
        else
          mclk_cnt <= mclk_cnt + 1;
        end if;
      end if;
    end if;
  end process;

  sample_tick_o <= tick_r;
  ac_mclk_o     <= mclk_r;
  ac_bclk_o     <= bclk_r;
  ac_pblrc_o    <= pblrc_r;
  ac_pbdat_o    <= pbdat_r;
  ac_muten_o    <= enable_i;
end architecture;
