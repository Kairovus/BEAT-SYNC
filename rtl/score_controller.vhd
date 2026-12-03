library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.beat_sync_pkg.all;

entity score_controller is
  port (
    clk_i            : in  std_logic;
    rst_i            : in  std_logic;
    lane_judgments_i : in  lane_judgments_t;
    lane_valid_i     : in  std_logic_vector(NUM_LANES - 1 downto 0);
    score_o          : out unsigned(31 downto 0);
    combo_o          : out unsigned(15 downto 0);
    max_combo_o      : out unsigned(15 downto 0)
  );
end entity;

architecture rtl of score_controller is
  constant MAX_COMBO_SAT : unsigned(15 downto 0) := (others => '1');

  signal score     : unsigned(31 downto 0) := (others => '0');
  signal combo     : unsigned(15 downto 0) := (others => '0');
  signal max_combo : unsigned(15 downto 0) := (others => '0');
begin
  process (clk_i)
    variable v_score     : unsigned(31 downto 0);
    variable v_combo     : unsigned(15 downto 0);
    variable v_max_combo : unsigned(15 downto 0);
    variable points      : natural;
  begin
    if rising_edge(clk_i) then
      if rst_i = '1' then
        score     <= (others => '0');
        combo     <= (others => '0');
        max_combo <= (others => '0');
      else
        v_score     := score;
        v_combo     := combo;
        v_max_combo := max_combo;

        -- Process all simultaneously triggered lanes in deterministic lane order 0..3.
        for lane in 0 to NUM_LANES - 1 loop
          if lane_valid_i(lane) = '1' then
            points := 0;
            case lane_judgments_i(lane) is
              when J_PERFECT => points := 300;
              when J_GREAT   => points := 200;
              when J_GOOD    => points := 100;
              when J_MISS    => v_combo := (others => '0');
              when J_NONE    => null;
            end case;

            if lane_judgments_i(lane) /= J_MISS and lane_judgments_i(lane) /= J_NONE then
              v_score := v_score + to_unsigned(points, v_score'length) + resize(v_combo, v_score'length);
              if v_combo < MAX_COMBO_SAT then
                v_combo := v_combo + 1;
              end if;
              if v_combo > v_max_combo then
                v_max_combo := v_combo;
              end if;
            end if;
          end if;
        end loop;

        score     <= v_score;
        combo     <= v_combo;
        max_combo <= v_max_combo;
      end if;
    end if;
  end process;

  score_o     <= score;
  combo_o     <= combo;
  max_combo_o <= max_combo;
end architecture;
