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
    note_end_ms_i    : in  unsigned(NUM_LANES * 32 - 1 downto 0) := (others => '0');
    holding_i        : in  std_logic_vector(NUM_LANES - 1 downto 0) := (others => '0');
    press_i          : in  std_logic_vector(NUM_LANES - 1 downto 0);
    release_i        : in  std_logic_vector(NUM_LANES - 1 downto 0) := (others => '0');
    lane_judgments_o : out lane_judgments_t;
    lane_valid_o     : out std_logic_vector(NUM_LANES - 1 downto 0);
    any_valid_o      : out std_logic
  );
end entity;

architecture rtl of hit_detector is
begin
  process (all)
    variable target_ms : unsigned(31 downto 0);
    variable diff_u    : unsigned(31 downto 0);
    variable any_hit   : std_logic;
  begin
    lane_judgments_o <= (others => J_NONE);
    lane_valid_o     <= (others => '0');
    any_hit          := '0';

    -- Evaluate all lanes independently so simultaneous chord inputs never drop events.
    for lane in 0 to NUM_LANES - 1 loop
      if holding_i(lane) = '1' then
        target_ms := note_end_ms_i(lane * 32 + 31 downto lane * 32);
      else
        target_ms := note_time_ms_i(lane * 32 + 31 downto lane * 32);
      end if;

      if song_time_ms_i >= target_ms then
        diff_u := song_time_ms_i - target_ms;
      else
        diff_u := target_ms - song_time_ms_i;
      end if;

      if note_valid_i(lane) = '1' then
        if holding_i(lane) = '1' then
          -- Actively held hold note: judge tail release against end_ms.
          -- Releasing outside GOOD_WINDOW_MS (too early or too late) drops the hold as J_MISS.
          if release_i(lane) = '1' then
            lane_valid_o(lane) <= '1';
            any_hit            := '1';
            if diff_u <= to_unsigned(PERFECT_WINDOW_MS, 32) then
              lane_judgments_o(lane) <= J_PERFECT;
            elsif diff_u <= to_unsigned(GREAT_WINDOW_MS, 32) then
              lane_judgments_o(lane) <= J_GREAT;
            elsif diff_u <= to_unsigned(GOOD_WINDOW_MS, 32) then
              lane_judgments_o(lane) <= J_GOOD;
            else
              lane_judgments_o(lane) <= J_MISS;
            end if;
          end if;
        else
          -- Tap note or unstarted hold head: judge press against start_ms.
          if press_i(lane) = '1' then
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
        end if;
      end if;
    end loop;

    any_valid_o <= any_hit;
  end process;
end architecture;
