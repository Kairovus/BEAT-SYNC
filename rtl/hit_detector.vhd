library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.beat_sync_pkg.all;

entity hit_detector is
  generic (
    PERFECT_WINDOW_MS : natural := 25;
    GREAT_WINDOW_MS   : natural := 50;
    GOOD_WINDOW_MS    : natural := 100;
    MISS_WINDOW_MS    : natural := 150
  );
  port (
    song_time_ms_i   : in  unsigned(31 downto 0);
    note_valid_i     : in  std_logic_vector(NUM_LANES - 1 downto 0);
    note_time_ms_i   : in  unsigned(NUM_LANES * 32 - 1 downto 0);
    press_i          : in  std_logic_vector(NUM_LANES - 1 downto 0);
    lane_judgments_o : out lane_judgments_t;
    lane_valid_o     : out std_logic_vector(NUM_LANES - 1 downto 0);
    any_valid_o      : out std_logic
  );
end entity;

architecture rtl of hit_detector is
begin
  process (all)
    variable note_ms : unsigned(31 downto 0);
    variable diff_u  : unsigned(31 downto 0);
    variable any_hit : std_logic;
  begin
    lane_judgments_o <= (others => J_NONE);
    lane_valid_o     <= (others => '0');
    any_hit          := '0';

    -- Evaluate all lanes independently so simultaneous chord inputs never drop events.
    for lane in 0 to NUM_LANES - 1 loop
      note_ms := note_time_ms_i(lane * 32 + 31 downto lane * 32);
      if song_time_ms_i >= note_ms then
        diff_u := song_time_ms_i - note_ms;
      else
        diff_u := note_ms - song_time_ms_i;
      end if;

      if press_i(lane) = '1' and note_valid_i(lane) = '1' then
        if diff_u <= to_unsigned(PERFECT_WINDOW_MS, 32) then
          lane_judgments_o(lane) <= J_PERFECT;
          lane_valid_o(lane)     <= '1';
          any_hit                := '1';
        elsif diff_u <= to_unsigned(GREAT_WINDOW_MS, 32) then
          lane_judgments_o(lane) <= J_GREAT;
          lane_valid_o(lane)     <= '1';
          any_hit                := '1';
        elsif diff_u <= to_unsigned(GOOD_WINDOW_MS, 32) then
          lane_judgments_o(lane) <= J_GOOD;
          lane_valid_o(lane)     <= '1';
          any_hit                := '1';
        elsif diff_u <= to_unsigned(MISS_WINDOW_MS, 32) then
          lane_judgments_o(lane) <= J_MISS;
          lane_valid_o(lane)     <= '1';
          any_hit                := '1';
        end if;
      end if;
    end loop;

    any_valid_o <= any_hit;
  end process;
end architecture;
