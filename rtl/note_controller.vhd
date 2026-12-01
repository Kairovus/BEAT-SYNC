library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity note_controller is
  generic (
    MISS_TAIL_MS : natural := 120
  );
  port (
    clk_i                 : in  std_logic;
    rst_i                 : in  std_logic;
    song_time_ms_i        : in  unsigned(31 downto 0);
    chart_note_valid_i    : in  std_logic;
    chart_note_start_ms_i : in  unsigned(31 downto 0);
    chart_note_end_ms_i   : in  unsigned(31 downto 0);
    chart_note_lane_i     : in  unsigned(1 downto 0);
    chart_note_kind_i     : in  std_logic;
    chart_note_ready_o    : out std_logic;
    hit_valid_i           : in  std_logic;
    hit_lane_i            : in  unsigned(1 downto 0);
    active_valid_o        : out std_logic_vector(3 downto 0);
    active_start_ms_o     : out unsigned(127 downto 0);
    active_end_ms_o       : out unsigned(127 downto 0);
    active_hold_o         : out std_logic_vector(3 downto 0)
  );
end entity;

architecture rtl of note_controller is
  -- shortcut: one active note per lane, replace with a pooled note store for dense charts.
  type u32_array_t is array (0 to 3) of unsigned(31 downto 0);
  signal valid : std_logic_vector(3 downto 0) := (others => '0');
  signal hold  : std_logic_vector(3 downto 0) := (others => '0');
  signal start_ms : u32_array_t := (others => (others => '0'));
  signal end_ms   : u32_array_t := (others => (others => '0'));
begin
  process (clk_i)
    variable lane : integer;
  begin
    if rising_edge(clk_i) then
      if rst_i = '1' then
        valid <= (others => '0');
        hold  <= (others => '0');
      else
        for index in 0 to 3 loop
          if valid(index) = '1' and song_time_ms_i > end_ms(index) + to_unsigned(MISS_TAIL_MS, 32) then
            valid(index) <= '0';
          end if;
        end loop;

        if hit_valid_i = '1' then
          valid(to_integer(hit_lane_i)) <= '0';
        end if;

        if chart_note_valid_i = '1' and chart_note_ready_o = '1' then
          lane := to_integer(chart_note_lane_i);
          valid(lane)   <= '1';
          hold(lane)    <= chart_note_kind_i;
          start_ms(lane) <= chart_note_start_ms_i;
          end_ms(lane)   <= chart_note_end_ms_i;
        end if;
      end if;
    end if;
  end process;

  chart_note_ready_o <= not valid(to_integer(chart_note_lane_i));
  active_valid_o    <= valid;
  active_hold_o     <= hold;

  output_map : process (all)
  begin
    for index in 0 to 3 loop
      active_start_ms_o(index * 32 + 31 downto index * 32) <= start_ms(index);
      active_end_ms_o(index * 32 + 31 downto index * 32)   <= end_ms(index);
    end loop;
  end process;
end architecture;
