library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.beat_sync_pkg.all;

entity beat_sync_core is
  port (
    clk_i              : in  std_logic;
    rst_i              : in  std_logic;
    button_i           : in  std_logic_vector(3 downto 0);
    start_i            : in  std_logic;
    pause_i            : in  std_logic;
    resume_i           : in  std_logic;
    stop_i             : in  std_logic;
    audio_sample_tick  : in  std_logic;
    song_done_i        : in  std_logic;
    note_valid_i       : in  std_logic_vector(3 downto 0);
    note_time_ms_i     : in  unsigned(127 downto 0);
    pixel_x_i          : in  unsigned(11 downto 0);
    pixel_y_i          : in  unsigned(10 downto 0);
    active_video_i     : in  std_logic;
    active_start_ms_i  : in  unsigned(127 downto 0);
    rgb_o              : out std_logic_vector(23 downto 0);
    game_state_o       : out std_logic_vector(2 downto 0);
    judgment_code_o    : out std_logic_vector(2 downto 0);
    judgment_valid_o   : out std_logic;
    score_o            : out unsigned(31 downto 0);
    combo_o            : out unsigned(15 downto 0);
    max_combo_o        : out unsigned(15 downto 0);
    song_time_us_o     : out unsigned(63 downto 0)
  );
end entity;

architecture rtl of beat_sync_core is
  signal button_level : std_logic_vector(3 downto 0);
  signal button_press : std_logic_vector(3 downto 0);
  signal button_release : std_logic_vector(3 downto 0);
  signal sample_count : unsigned(63 downto 0);
  signal song_time_us : unsigned(63 downto 0);
  signal song_time_ms : unsigned(31 downto 0);
  signal judgment : judgment_t;
  signal judgment_lane : unsigned(1 downto 0);
  signal judgment_valid : std_logic;
begin
  input : entity work.input_controller
    port map (clk_i, rst_i, button_i, button_level, button_press, button_release);

  clock : entity work.song_clock
    port map (clk_i, rst_i, start_i, pause_i, stop_i, audio_sample_tick, open, sample_count, song_time_us);

  fsm : entity work.game_fsm
    port map (clk_i, rst_i, start_i, pause_i, resume_i, song_done_i, game_state_o);

  hit : entity work.hit_detector
    port map (song_time_ms, note_valid_i, note_time_ms_i, button_press, judgment, judgment_lane, judgment_valid);

  score : entity work.score_controller
    port map (clk_i, rst_i, judgment, judgment_valid, score_o, combo_o, max_combo_o);

  renderer : entity work.graphics_renderer
    port map (pixel_x_i, pixel_y_i, active_video_i, song_time_ms, note_valid_i, active_start_ms_i, rgb_o);

  song_time_ms <= song_time_us(31 downto 0) / to_unsigned(1_000, 32);
  judgment_code_o  <= judgment_code(judgment);
  judgment_valid_o <= judgment_valid;
  song_time_us_o   <= song_time_us;
end architecture;
