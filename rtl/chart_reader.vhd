library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.beat_sync_pkg.all;

-- Reads tightly packed 16-byte BSYN v1 note records (4 x 32-bit little-endian words)
-- from a synchronous 1-cycle-latency chart BRAM and dispatches each note to the
-- scheduler once song_time_ms + LOOKAHEAD_MS >= note.start_ms.
entity chart_reader is
  generic (
    LOOKAHEAD_MS    : positive := 1024;
    BRAM_ADDR_WIDTH : positive := 14 -- 16384 x 32-bit words = 4096 x 16-byte notes
  );
  port (
    clk_i           : in  std_logic;
    rst_i           : in  std_logic;
    clear_i         : in  std_logic := '0'; -- returns reader idle (used on LOAD_BEGIN)
    enable_i        : in  std_logic; -- '1' while playing (schedules notes on time)
    restart_i       : in  std_logic; -- pulse to rewind to note 0 (on STOP or LOAD_COMMIT)
    chart_count_i   : in  unsigned(31 downto 0);
    song_time_ms_i  : in  unsigned(31 downto 0);

    -- Synchronous single-port BRAM read interface (32-bit word address)
    bram_addr_o     : out unsigned(BRAM_ADDR_WIDTH - 1 downto 0);
    bram_en_o       : out std_logic;
    bram_dout_i     : in  std_logic_vector(31 downto 0);

    -- Stream output to note_controller
    note_valid_o    : out std_logic;
    note_ready_i    : in  std_logic;
    note_start_ms_o : out unsigned(31 downto 0);
    note_end_ms_o   : out unsigned(31 downto 0);
    note_lane_o     : out unsigned(1 downto 0);
    note_kind_o     : out std_logic;

    chart_done_o    : out std_logic
  );
end entity;

architecture rtl of chart_reader is
  type state_t is (
    CR_IDLE,
    CR_WAIT_BRAM,
    CR_CAPTURE,
    CR_WAIT_WINDOW,
    CR_DONE
  );

  signal state         : state_t := CR_IDLE;
  signal note_index    : unsigned(31 downto 0) := (others => '0');
  signal total_notes   : unsigned(31 downto 0) := (others => '0');
  signal word_sel      : unsigned(1 downto 0) := (others => '0');

  signal bram_addr_r   : unsigned(BRAM_ADDR_WIDTH - 1 downto 0) := (others => '0');
  signal bram_en_r     : std_logic := '0';

  signal cur_start_ms  : unsigned(31 downto 0) := (others => '0');
  signal cur_end_ms    : unsigned(31 downto 0) := (others => '0');
  signal cur_lane      : unsigned(1 downto 0) := (others => '0');
  signal cur_kind      : std_logic := '0';

  signal in_window     : std_logic;
begin
  -- 33-bit lookahead sum avoids unsigned wraparound near 2^32.
  process (all)
    variable lookahead_limit : unsigned(32 downto 0);
    variable note_start_ext  : unsigned(32 downto 0);
  begin
    lookahead_limit := ('0' & song_time_ms_i) + to_unsigned(LOOKAHEAD_MS, 33);
    note_start_ext  := '0' & cur_start_ms;
    if enable_i = '1' and lookahead_limit >= note_start_ext then
      in_window <= '1';
    else
      in_window <= '0';
    end if;
  end process;

  process (clk_i)
    variable next_note_idx : unsigned(31 downto 0);
  begin
    if rising_edge(clk_i) then
      if rst_i = '1' or clear_i = '1' then
        state        <= CR_IDLE;
        note_index   <= (others => '0');
        total_notes  <= (others => '0');
        word_sel     <= (others => '0');
        bram_addr_r  <= (others => '0');
        bram_en_r    <= '0';
        cur_start_ms <= (others => '0');
        cur_end_ms   <= (others => '0');
        cur_lane     <= (others => '0');
        cur_kind     <= '0';
      elsif restart_i = '1' then
        note_index  <= (others => '0');
        total_notes <= chart_count_i;
        word_sel    <= (others => '0');
        bram_en_r   <= '0';
        if chart_count_i = 0 then
          state <= CR_DONE;
        else
          bram_addr_r <= (others => '0');
          bram_en_r   <= '1';
          state       <= CR_WAIT_BRAM;
        end if;
      else
        bram_en_r <= '0';

        case state is
          when CR_IDLE =>
            if enable_i = '1' then
              total_notes <= chart_count_i;
              note_index  <= (others => '0');
              word_sel    <= (others => '0');
              if chart_count_i = 0 then
                state <= CR_DONE;
              else
                bram_addr_r <= (others => '0');
                bram_en_r   <= '1';
                state       <= CR_WAIT_BRAM;
              end if;
            end if;

          when CR_WAIT_BRAM =>
            -- BRAM registered bram_addr_r on this clock edge; data ready next clock.
            state <= CR_CAPTURE;

          when CR_CAPTURE =>
            case word_sel is
              when "00" =>
                cur_start_ms <= unsigned(bram_dout_i);
                word_sel     <= "01";
                bram_addr_r  <= note_index(BRAM_ADDR_WIDTH - 3 downto 0) & "01";
                bram_en_r    <= '1';
                state        <= CR_WAIT_BRAM;
              when "01" =>
                cur_end_ms  <= unsigned(bram_dout_i);
                word_sel    <= "10";
                bram_addr_r <= note_index(BRAM_ADDR_WIDTH - 3 downto 0) & "10";
                bram_en_r   <= '1';
                state       <= CR_WAIT_BRAM;
              when "10" =>
                cur_lane    <= unsigned(bram_dout_i(1 downto 0));
                cur_kind    <= bram_dout_i(8);
                word_sel    <= "11";
                bram_addr_r <= note_index(BRAM_ADDR_WIDTH - 3 downto 0) & "11";
                bram_en_r   <= '1';
                state       <= CR_WAIT_BRAM;
              when others => -- "11" (note_id read completes the 16-byte record)
                word_sel <= "00";
                state    <= CR_WAIT_WINDOW;
            end case;

          when CR_WAIT_WINDOW =>
            if in_window = '1' and note_ready_i = '1' then
              next_note_idx := note_index + 1;
              note_index    <= next_note_idx;
              if next_note_idx >= total_notes then
                state <= CR_DONE;
              else
                word_sel    <= "00";
                bram_addr_r <= next_note_idx(BRAM_ADDR_WIDTH - 3 downto 0) & "00";
                bram_en_r   <= '1';
                state       <= CR_WAIT_BRAM;
              end if;
            end if;

          when CR_DONE =>
            null;
        end case;
      end if;
    end if;
  end process;

  bram_addr_o     <= bram_addr_r;
  bram_en_o       <= bram_en_r;
  note_valid_o    <= '1' when (state = CR_WAIT_WINDOW and in_window = '1') else '0';
  note_start_ms_o <= cur_start_ms;
  note_end_ms_o   <= cur_end_ms;
  note_lane_o     <= cur_lane;
  note_kind_o     <= cur_kind;
  chart_done_o    <= '1' when state = CR_DONE else '0';
end architecture;
