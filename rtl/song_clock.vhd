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
    time_us_o         : out unsigned(63 downto 0);
    time_ms_o         : out unsigned(31 downto 0)
  );
end entity;

architecture rtl of song_clock is
  constant US_PER_SAMPLE_BASE : natural := 1_000_000 / SAMPLE_RATE_HZ;
  constant US_PER_SAMPLE_REM  : natural := 1_000_000 mod SAMPLE_RATE_HZ;

  signal running      : std_logic := '0';
  signal sample_count : unsigned(63 downto 0) := (others => '0');
  signal time_us      : unsigned(63 downto 0) := (others => '0');
  signal time_ms      : unsigned(31 downto 0) := (others => '0');
  signal remainder_us : natural range 0 to SAMPLE_RATE_HZ - 1 := 0;
  signal sub_ms_us    : natural range 0 to 999 := 0;
begin
  process (clk_i)
    variable rem_next    : natural;
    variable delta_us    : natural;
    variable next_sub_ms : natural;
  begin
    if rising_edge(clk_i) then
      if rst_i = '1' or stop_i = '1' then
        running      <= '0';
        sample_count <= (others => '0');
        time_us      <= (others => '0');
        time_ms      <= (others => '0');
        remainder_us <= 0;
        sub_ms_us    <= 0;
      else
        if start_i = '1' then
          running <= '1';
        elsif pause_i = '1' then
          running <= '0';
        end if;

        if running = '1' and audio_sample_tick = '1' then
          sample_count <= sample_count + 1;

          rem_next := remainder_us + US_PER_SAMPLE_REM;
          if rem_next >= SAMPLE_RATE_HZ then
            delta_us     := US_PER_SAMPLE_BASE + 1;
            remainder_us <= rem_next - SAMPLE_RATE_HZ;
          else
            delta_us     := US_PER_SAMPLE_BASE;
            remainder_us <= rem_next;
          end if;

          time_us <= time_us + to_unsigned(delta_us, time_us'length);

          -- Track exact milliseconds without a 64-bit hardware divider or 71.6-minute wrap.
          next_sub_ms := sub_ms_us + delta_us;
          if SAMPLE_RATE_HZ >= 1_000 then
            if next_sub_ms >= 1_000 then
              time_ms   <= time_ms + 1;
              sub_ms_us <= next_sub_ms - 1_000;
            else
              sub_ms_us <= next_sub_ms;
            end if;
          else
            time_ms   <= time_ms + to_unsigned(next_sub_ms / 1_000, time_ms'length);
            sub_ms_us <= next_sub_ms mod 1_000;
          end if;
        end if;
      end if;
    end if;
  end process;

  running_o      <= running;
  sample_count_o <= sample_count;
  time_us_o      <= time_us;
  time_ms_o      <= time_ms;
end architecture;
