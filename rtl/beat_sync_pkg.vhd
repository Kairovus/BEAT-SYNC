library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

package beat_sync_pkg is
  constant NUM_LANES       : positive := 4;
  constant NOTES_PER_LANE  : positive := 8;
  constant MAX_CHART_NOTES : positive := 4096;

  constant STATE_MENU    : std_logic_vector(2 downto 0) := "000";
  constant STATE_READY   : std_logic_vector(2 downto 0) := "001";
  constant STATE_PLAYING : std_logic_vector(2 downto 0) := "010";
  constant STATE_PAUSED  : std_logic_vector(2 downto 0) := "011";
  constant STATE_RESULTS : std_logic_vector(2 downto 0) := "100";

  -- HDMI UI overlay modes controlled by PS MENU_CTRL[2:0]
  constant UI_MODE_GAMEPLAY : std_logic_vector(2 downto 0) := "000";
  constant UI_MODE_MENU     : std_logic_vector(2 downto 0) := "001";
  constant UI_MODE_LOADING  : std_logic_vector(2 downto 0) := "010";
  constant UI_MODE_ERROR    : std_logic_vector(2 downto 0) := "011";

  -- PS-to-PL menu metadata dimensions
  constant MENU_TITLE_CHARS  : positive := 32;
  constant MENU_ARTIST_CHARS : positive := 32;
  constant MENU_DIFF_CHARS   : positive := 16;

  subtype ascii_char_t is std_logic_vector(7 downto 0);
  type menu_title_t  is array (0 to MENU_TITLE_CHARS - 1) of ascii_char_t;
  type menu_artist_t is array (0 to MENU_ARTIST_CHARS - 1) of ascii_char_t;
  type menu_diff_t   is array (0 to MENU_DIFF_CHARS - 1) of ascii_char_t;

  constant MENU_TITLE_BLANK  : menu_title_t  := (others => x"20");
  constant MENU_ARTIST_BLANK : menu_artist_t := (others => x"20");
  constant MENU_DIFF_BLANK   : menu_diff_t   := (others => x"20");

  type judgment_t is (J_NONE, J_MISS, J_GOOD, J_GREAT, J_PERFECT);
  type judgment_array_t is array (natural range <>) of judgment_t;
  subtype lane_judgments_t is judgment_array_t(0 to NUM_LANES - 1);

  type u32_array_t is array (natural range <>) of unsigned(31 downto 0);
  subtype lane_note_times_t is u32_array_t(0 to NOTES_PER_LANE - 1);
  type pool_valid_t is array (0 to NUM_LANES - 1) of std_logic_vector(NOTES_PER_LANE - 1 downto 0);
  type pool_times_t is array (0 to NUM_LANES - 1) of lane_note_times_t;
  type pool_hold_t is array (0 to NUM_LANES - 1) of std_logic_vector(NOTES_PER_LANE - 1 downto 0);

  function judgment_code(value : judgment_t) return std_logic_vector;
  function pack_lane_judgments(values : lane_judgments_t) return std_logic_vector;
  function summary_judgment(
    values : lane_judgments_t;
    valid  : std_logic_vector(NUM_LANES - 1 downto 0)
  ) return judgment_t;
end package;

package body beat_sync_pkg is
  function judgment_code(value : judgment_t) return std_logic_vector is
  begin
    case value is
      when J_NONE    => return "000";
      when J_MISS    => return "001";
      when J_GOOD    => return "010";
      when J_GREAT   => return "011";
      when J_PERFECT => return "100";
    end case;
  end function;

  function pack_lane_judgments(values : lane_judgments_t) return std_logic_vector is
    variable packed : std_logic_vector(NUM_LANES * 3 - 1 downto 0);
  begin
    for lane in 0 to NUM_LANES - 1 loop
      packed(lane * 3 + 2 downto lane * 3) := judgment_code(values(lane));
    end loop;
    return packed;
  end function;

  function summary_judgment(
    values : lane_judgments_t;
    valid  : std_logic_vector(NUM_LANES - 1 downto 0)
  ) return judgment_t is
  begin
    for lane in 0 to NUM_LANES - 1 loop
      if valid(lane) = '1' then
        return values(lane);
      end if;
    end loop;
    return J_NONE;
  end function;
end package body;
