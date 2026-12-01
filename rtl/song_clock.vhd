library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity song_clock is
  generic (
    SAMPLE_RATE_HZ : positive := 48_000
  );
  port (
    clk_i             : in  std_logic;
    rst_i             : in  std_logic;
    start_i           : in  std_logic;
    pause_i           : in  std_logic;
    stop_i            : in  std_logic;
    audio_sample_tick : in  std_logic;
    running_o         : out std_logic;
    sample_count_o    : out unsigned(63 downto 0);
    time_us_o         : out unsigned(63 downto 0)
  );
end entity;

architecture rtl of song_clock is
  signal running      : std_logic := '0';
  signal sample_count : unsigned(63 downto 0) := (others => '0');
  signal time_us      : unsigned(63 downto 0) := (others => '0');
  signal remainder_us : unsigned(31 downto 0) := (others => '0');
begin
  process (clk_i)
    variable total_us : natural;
    variable delta_us : natural;
  begin
    if rising_edge(clk_i) then
      if rst_i = '1' then
        running      <= '0';
        sample_count <= (others => '0');
        time_us      <= (others => '0');
        remainder_us <= (others => '0');
      elsif stop_i = '1' then
        running      <= '0';
        sample_count <= (others => '0');
        time_us      <= (others => '0');
        remainder_us <= (others => '0');
      else
        if start_i = '1' then
          running <= '1';
        elsif pause_i = '1' then
          running <= '0';
        end if;

        if running = '1' and audio_sample_tick = '1' then
          sample_count <= sample_count + 1;
          total_us := to_integer(remainder_us) + 1_000_000;
          delta_us := total_us / SAMPLE_RATE_HZ;
          remainder_us <= to_unsigned(total_us mod SAMPLE_RATE_HZ, remainder_us'length);
          time_us <= time_us + to_unsigned(delta_us, time_us'length);
        end if;
      end if;
    end if;
  end process;

  running_o      <= running;
  sample_count_o <= sample_count;
  time_us_o      <= time_us;
end architecture;
