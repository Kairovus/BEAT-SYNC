library ieee;
use ieee.std_logic_1164.all;
use work.beat_sync_pkg.all;

entity game_fsm is
  port (
    clk_i         : in  std_logic;
    rst_i         : in  std_logic;
    chart_ready_i : in  std_logic := '1';
    load_begin_i  : in  std_logic := '0';
    load_commit_i : in  std_logic := '0';
    start_i       : in  std_logic;
    pause_i       : in  std_logic;
    resume_i      : in  std_logic;
    stop_i        : in  std_logic := '0';
    song_done_i   : in  std_logic;
    state_o       : out std_logic_vector(2 downto 0)
  );
end entity;

architecture rtl of game_fsm is
  type state_t is (S_MENU, S_READY, S_PLAYING, S_PAUSED, S_RESULTS);
  signal state : state_t := S_MENU;
begin
  process (clk_i)
  begin
    if rising_edge(clk_i) then
      if rst_i = '1' or load_begin_i = '1' then
        state <= S_MENU;
      elsif load_commit_i = '1' and chart_ready_i = '1' then
        state <= S_READY;
      else
        case state is
          when S_MENU =>
            if chart_ready_i = '1' and start_i = '1' then
              state <= S_PLAYING;
            end if;

          when S_READY =>
            if stop_i = '1' then
              state <= S_MENU;
            elsif start_i = '1' and chart_ready_i = '1' then
              state <= S_PLAYING;
            end if;

          when S_PLAYING =>
            if stop_i = '1' then
              if chart_ready_i = '1' then
                state <= S_READY;
              else
                state <= S_MENU;
              end if;
            elsif song_done_i = '1' then
              state <= S_RESULTS;
            elsif pause_i = '1' then
              state <= S_PAUSED;
            end if;

          when S_PAUSED =>
            if stop_i = '1' then
              if chart_ready_i = '1' then
                state <= S_READY;
              else
                state <= S_MENU;
              end if;
            elsif resume_i = '1' or start_i = '1' then
              state <= S_PLAYING;
            end if;

          when S_RESULTS =>
            if stop_i = '1' then
              state <= S_MENU;
            elsif start_i = '1' and chart_ready_i = '1' then
              state <= S_PLAYING;
            end if;
        end case;
      end if;
    end if;
  end process;

  with state select state_o <=
    STATE_MENU    when S_MENU,
    STATE_READY   when S_READY,
    STATE_PLAYING when S_PLAYING,
    STATE_PAUSED  when S_PAUSED,
    STATE_RESULTS when S_RESULTS;
end architecture;
