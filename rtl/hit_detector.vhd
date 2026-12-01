library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.beat_sync_pkg.all;

entity hit_detector is
  generic (
    PERFECT_WINDOW_MS : natural := 25;
    GREAT_WINDOW_MS   : natural := 50;
    GOOD_WINDOW_MS    : natural := 100
  );
  port (
    song_time_ms_i : in  unsigned(31 downto 0);
    note_valid_i   : in  std_logic_vector(3 downto 0);
    note_time_ms_i : in  unsigned(127 downto 0);
    press_i        : in  std_logic_vector(3 downto 0);
    judgment_o     : out judgment_t;
    lane_o         : out unsigned(1 downto 0);
    valid_o        : out std_logic
  );
end entity;

architecture rtl of hit_detector is
begin
  process (all)
    variable selected : boolean;
    variable diff     : integer;
    variable note_ms  : unsigned(31 downto 0);
  begin
    judgment_o <= J_NONE;
    lane_o     <= (others => '0');
    valid_o    <= '0';
    selected   := false;

    for lane in 0 to 3 loop
      note_ms := note_time_ms_i(lane * 32 + 31 downto lane * 32);
      diff := to_integer(song_time_ms_i) - to_integer(note_ms);
      if diff < 0 then diff := -diff; end if;

      if selected = false and press_i(lane) = '1' and note_valid_i(lane) = '1' then
        selected := true;
        lane_o  <= to_unsigned(lane, lane_o'length);
        valid_o <= '1';
        if diff <= PERFECT_WINDOW_MS then
          judgment_o <= J_PERFECT;
        elsif diff <= GREAT_WINDOW_MS then
          judgment_o <= J_GREAT;
        elsif diff <= GOOD_WINDOW_MS then
          judgment_o <= J_GOOD;
        else
          judgment_o <= J_MISS;
        end if;
      end if;
    end loop;
  end process;
end architecture;
