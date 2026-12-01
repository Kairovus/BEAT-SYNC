library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity input_controller is
  generic (
    CLOCK_HZ    : positive := 100_000_000;
    DEBOUNCE_MS : positive := 5
  );
  port (
    clk_i           : in  std_logic;
    rst_i           : in  std_logic;
    button_i        : in  std_logic_vector(3 downto 0);
    button_level_o  : out std_logic_vector(3 downto 0);
    press_o         : out std_logic_vector(3 downto 0);
    release_o       : out std_logic_vector(3 downto 0)
  );
end entity;

architecture rtl of input_controller is
  function clog2(value : positive) return positive is
    variable result : positive := 1;
    variable n      : natural := value - 1;
  begin
    while n > 1 loop
      result := result + 1;
      n := n / 2;
    end loop;
    return result;
  end function;

  constant DEBOUNCE_CYCLES : positive := (CLOCK_HZ / 1_000) * DEBOUNCE_MS;
  constant COUNTER_BITS    : positive := clog2(DEBOUNCE_CYCLES + 1);

  type counter_array_t is array (0 to 3) of unsigned(COUNTER_BITS - 1 downto 0);
  signal sync_ff1 : std_logic_vector(3 downto 0) := (others => '0');
  signal sync_ff2 : std_logic_vector(3 downto 0) := (others => '0');
  signal stable   : std_logic_vector(3 downto 0) := (others => '0');
  signal stable_d : std_logic_vector(3 downto 0) := (others => '0');
  signal count    : counter_array_t := (others => (others => '0'));
begin
  process (clk_i)
  begin
    if rising_edge(clk_i) then
      if rst_i = '1' then
        sync_ff1 <= (others => '0');
        sync_ff2 <= (others => '0');
        stable   <= (others => '0');
        stable_d <= (others => '0');
        count    <= (others => (others => '0'));
      else
        sync_ff1 <= button_i;
        sync_ff2 <= sync_ff1;
        stable_d <= stable;

        for lane in 0 to 3 loop
          if sync_ff2(lane) = stable(lane) then
            count(lane) <= (others => '0');
          elsif count(lane) >= to_unsigned(DEBOUNCE_CYCLES - 1, COUNTER_BITS) then
            stable(lane) <= sync_ff2(lane);
            count(lane)  <= (others => '0');
          else
            count(lane) <= count(lane) + 1;
          end if;
        end loop;
      end if;
    end if;
  end process;

  button_level_o <= stable;
  press_o        <= stable and not stable_d;
  release_o      <= (not stable) and stable_d;
end architecture;
