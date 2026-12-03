library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity fclk_heartbeat is
  port (
    clk_i : in  std_logic;
    led_o : out std_logic
  );
end entity;

architecture rtl of fclk_heartbeat is
  signal counter : unsigned(25 downto 0) := (others => '0');
begin
  process (clk_i)
  begin
    if rising_edge(clk_i) then
      counter <= counter + 1;
    end if;
  end process;

  led_o <= counter(25);
end architecture;
