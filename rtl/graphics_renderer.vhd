library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity graphics_renderer is
  generic (
    H_ACTIVE  : positive := 1280;
    V_ACTIVE  : positive := 720;
    JUDGE_Y   : positive := 620;
    TRAVEL_MS : positive := 2_000
  );
  port (
    x_i               : in  unsigned(11 downto 0);
    y_i               : in  unsigned(10 downto 0);
    active_video_i    : in  std_logic;
    song_time_ms_i    : in  unsigned(31 downto 0);
    active_valid_i    : in  std_logic_vector(3 downto 0);
    active_start_ms_i : in  unsigned(127 downto 0);
    rgb_o             : out std_logic_vector(23 downto 0)
  );
end entity;

architecture rtl of graphics_renderer is
begin
  -- shortcut: hold-note bodies are not drawn yet; add end-time geometry with the active-note pool.
  process (all)
    variable pixel       : std_logic_vector(23 downto 0);
    variable x_value     : integer;
    variable y_value     : integer;
    variable lane        : integer;
    variable delta_ms    : integer;
    variable note_y      : integer;
    variable note_start  : unsigned(31 downto 0);
  begin
    pixel := x"08111F";
    x_value := to_integer(x_i);
    y_value := to_integer(y_i);
    lane := x_value / (H_ACTIVE / 4);

    if active_video_i = '1' then
      if (x_value mod (H_ACTIVE / 4)) < 2 then
        pixel := x"23344D";
      elsif (y_value >= JUDGE_Y - 2) and (y_value <= JUDGE_Y + 2) then
        pixel := x"FFFFFF";
      elsif (lane mod 2) = 1 then
        pixel := x"0C1A2B";
      end if;

      for index in 0 to 3 loop
        note_start := active_start_ms_i(index * 32 + 31 downto index * 32);
        delta_ms := to_integer(note_start) - to_integer(song_time_ms_i);
        if active_valid_i(index) = '1' and delta_ms >= 0 and delta_ms <= TRAVEL_MS then
          note_y := JUDGE_Y - (delta_ms * JUDGE_Y) / TRAVEL_MS;
          if lane = index and y_value >= note_y - 10 and y_value <= note_y + 10 then
            pixel := x"35B4FF";
          end if;
        end if;
      end loop;
    else
      pixel := x"000000";
    end if;

    rgb_o <= pixel;
  end process;
end architecture;
