library ieee;
use ieee.std_logic_1164.all;

entity game_fsm is
  port (
    clk_i        : in  std_logic;
    rst_i        : in  std_logic;
    start_i      : in  std_logic;
    pause_i      : in  std_logic;
    resume_i     : in  std_logic;
    song_done_i  : in  std_logic;
    state_o      : out std_logic_vector(2 downto 0)
  );
end entity;

architecture rtl of game_fsm is
  type state_t is (S_MENU, S_READY, S_PLAYING, S_PAUSED, S_RESULTS);
  signal state : state_t := S_MENU;
begin
  process (clk_i)
  begin
    if rising_edge(clk_i) then
      if rst_i = '1' then
        state <= S_MENU;
      else
        case state is
          when S_MENU =>
            if start_i = '1' then state <= S_READY; end if;
          when S_READY =>
            if start_i = '1' then state <= S_PLAYING; end if;
          when S_PLAYING =>
            if song_done_i = '1' then
              state <= S_RESULTS;
            elsif pause_i = '1' then
              state <= S_PAUSED;
            end if;
          when S_PAUSED =>
            if resume_i = '1' then state <= S_PLAYING; end if;
          when S_RESULTS =>
            if start_i = '1' then state <= S_MENU; end if;
        end case;
      end if;
    end if;
  end process;

  with state select state_o <=
    "000" when S_MENU,
    "001" when S_READY,
    "010" when S_PLAYING,
    "011" when S_PAUSED,
    "100" when S_RESULTS;
end architecture;
