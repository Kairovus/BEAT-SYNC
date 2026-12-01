library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.beat_sync_pkg.all;

entity score_controller is
  port (
    clk_i             : in  std_logic;
    rst_i             : in  std_logic;
    judgment_i        : in  judgment_t;
    judgment_valid_i  : in  std_logic;
    score_o           : out unsigned(31 downto 0);
    combo_o           : out unsigned(15 downto 0);
    max_combo_o       : out unsigned(15 downto 0)
  );
end entity;

architecture rtl of score_controller is
  signal score     : unsigned(31 downto 0) := (others => '0');
  signal combo     : unsigned(15 downto 0) := (others => '0');
  signal max_combo : unsigned(15 downto 0) := (others => '0');
begin
  process (clk_i)
    variable points : natural;
  begin
    if rising_edge(clk_i) then
      if rst_i = '1' then
        score     <= (others => '0');
        combo     <= (others => '0');
        max_combo <= (others => '0');
      elsif judgment_valid_i = '1' then
        points := 0;
        case judgment_i is
          when J_PERFECT => points := 300;
          when J_GREAT   => points := 200;
          when J_GOOD    => points := 100;
          when J_MISS    => combo <= (others => '0');
          when others    => null;
        end case;

        if judgment_i /= J_MISS and judgment_i /= J_NONE then
          score <= score + to_unsigned(points, score'length) + resize(combo, score'length);
          combo <= combo + 1;
          if combo + 1 > max_combo then max_combo <= combo + 1; end if;
        end if;
      end if;
    end if;
  end process;

  score_o     <= score;
  combo_o     <= combo;
  max_combo_o <= max_combo;
end architecture;
