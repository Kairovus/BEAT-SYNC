library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.beat_sync_pkg.all;

-- AXI4-Lite control/status register block matching software/include/beat_sync_regs.h:
--   0x00 CONTROL           (W pulse): [0] START, [1] PAUSE, [2] STOP, [3] LOAD_BEGIN, [4] LOAD_COMMIT
--   0x04 STATUS            (R):       [2:0] game_state, [3] CHART_READY, [4] LOAD_BUSY, [5] LOAD_ERROR
--   0x08 SONG_TIME_LO      (R):       lower 32 bits of song_time_us (latches HI snapshot on read)
--   0x0C SONG_TIME_HI      (R):       upper 32 bits of latched song_time_us snapshot
--   0x10 CHART_COUNT       (RW):      note count written by PS prior to LOAD_COMMIT
--   0x14 AUDIO_LEVEL       (R):       diagnostic audio level
--   0x18 SCORE             (R):       live 32-bit score
--   0x1C COMBO_INFO        (R):       [31:16] max_combo, [15:0] combo
--   0x20 AUDIO_FIFO_DATA   (W):       packed stereo 16-bit PCM ([31:16]=R, [15:0]=L)
--   0x24 AUDIO_FIFO_STATUS (R):       [15:0] count, [16] full, [17] empty, [18] init_done, [19] init_err
--   0x28 KBD_LANES         (RW):      [3:0] USB HID lane mask, [4] USB keyboard connected
--   0x2C HW_INPUTS         (R/W1C):   [3:0] BTN level, [7:4] SW level, [11:8] BTN press latch (W1C), [15:12] merged lane level
--   0x30 MENU_CTRL         (RW):      [2:0] ui_mode, [7:4] selected_idx, [15:8] song_count, [19:16] error_code
--   0x34 MENU_TIME_INFO    (RW):      [15:12] min_tens, [11:8] min_ones, [7:4] sec_tens, [3:0] sec_ones
--   0x40..0x5C MENU_TITLE  (RW):      32 ASCII bytes packed LE (8 words)
--   0x60..0x7C MENU_ARTIST (RW):      32 ASCII bytes packed LE (8 words)
--   0x80..0x8C MENU_DIFF   (RW):      16 ASCII bytes packed LE (4 words)
entity beat_sync_axi_regs is
  generic (
    C_S_AXI_ADDR_WIDTH : positive := 8;
    MAX_NOTES          : positive := MAX_CHART_NOTES
  );
  port (
    s_axi_aclk    : in  std_logic;
    s_axi_aresetn : in  std_logic;

    s_axi_awaddr  : in  std_logic_vector(C_S_AXI_ADDR_WIDTH - 1 downto 0);
    s_axi_awvalid : in  std_logic;
    s_axi_awready : out std_logic;

    s_axi_wdata   : in  std_logic_vector(31 downto 0);
    s_axi_wstrb   : in  std_logic_vector(3 downto 0);
    s_axi_wvalid  : in  std_logic;
    s_axi_wready  : out std_logic;

    s_axi_bresp   : out std_logic_vector(1 downto 0);
    s_axi_bvalid  : out std_logic;
    s_axi_bready  : in  std_logic;

    s_axi_araddr  : in  std_logic_vector(C_S_AXI_ADDR_WIDTH - 1 downto 0);
    s_axi_arvalid : in  std_logic;
    s_axi_arready : out std_logic;

    s_axi_rdata   : out std_logic_vector(31 downto 0);
    s_axi_rresp   : out std_logic_vector(1 downto 0);
    s_axi_rvalid  : out std_logic;
    s_axi_rready  : in  std_logic;

    -- Live PL status inputs
    game_state_i        : in  std_logic_vector(2 downto 0);
    load_busy_i         : in  std_logic;
    song_time_us_i      : in  unsigned(63 downto 0);
    audio_level_i       : in  std_logic_vector(31 downto 0);
    score_i             : in  unsigned(31 downto 0);
    combo_i             : in  unsigned(15 downto 0);
    max_combo_i         : in  unsigned(15 downto 0);
    audio_fifo_status_i : in  std_logic_vector(31 downto 0) := (others => '0');
    btn_level_i         : in  std_logic_vector(3 downto 0)  := (others => '0');
    btn_press_i         : in  std_logic_vector(3 downto 0)  := (others => '0');
    sw_level_i          : in  std_logic_vector(3 downto 0)  := (others => '0');
    lane_level_i        : in  std_logic_vector(3 downto 0)  := (others => '0');

    -- Control outputs to PL core
    start_pulse_o       : out std_logic;
    pause_pulse_o       : out std_logic;
    stop_pulse_o        : out std_logic;
    load_begin_pulse_o  : out std_logic;
    load_commit_pulse_o : out std_logic;
    chart_ready_o       : out std_logic;
    chart_count_o       : out unsigned(31 downto 0);
    audio_fifo_wr_en_o  : out std_logic;
    audio_fifo_wdata_o  : out std_logic_vector(31 downto 0);
    kbd_lanes_o         : out std_logic_vector(3 downto 0);
    kbd_connected_o     : out std_logic;
    ui_mode_o           : out std_logic_vector(2 downto 0);
    menu_selected_o     : out unsigned(3 downto 0);
    menu_count_o        : out unsigned(7 downto 0);
    menu_error_o        : out unsigned(3 downto 0);
    menu_time_bcd_o     : out std_logic_vector(15 downto 0);
    menu_title_o        : out menu_title_t;
    menu_artist_o       : out menu_artist_t;
    menu_diff_o         : out menu_diff_t
  );
end entity;

architecture rtl of beat_sync_axi_regs is
  signal aw_seen    : std_logic := '0';
  signal w_seen     : std_logic := '0';
  signal aw_addr_r  : std_logic_vector(C_S_AXI_ADDR_WIDTH - 1 downto 0) := (others => '0');
  signal w_data_r   : std_logic_vector(31 downto 0) := (others => '0');
  signal w_strb_r   : std_logic_vector(3 downto 0) := (others => '0');
  signal bvalid_r   : std_logic := '0';

  signal rvalid_r   : std_logic := '0';
  signal rdata_r    : std_logic_vector(31 downto 0) := (others => '0');

  signal chart_count_r      : unsigned(31 downto 0) := (others => '0');
  signal chart_ready_r      : std_logic := '0';
  signal load_error_r       : std_logic := '0';
  signal song_time_hi_snap  : unsigned(31 downto 0) := (others => '0');

  signal start_pulse_r       : std_logic := '0';
  signal pause_pulse_r       : std_logic := '0';
  signal stop_pulse_r        : std_logic := '0';
  signal load_begin_pulse_r  : std_logic := '0';
  signal load_commit_pulse_r : std_logic := '0';
  signal audio_fifo_wr_en_r  : std_logic := '0';
  signal audio_fifo_wdata_r  : std_logic_vector(31 downto 0) := (others => '0');

  signal kbd_lanes_r         : std_logic_vector(3 downto 0) := (others => '0');
  signal kbd_connected_r     : std_logic := '0';
  signal btn_press_latch_r   : std_logic_vector(3 downto 0) := (others => '0');
  signal menu_ctrl_r         : std_logic_vector(31 downto 0) := (others => '0');
  signal menu_time_info_r    : std_logic_vector(31 downto 0) := (others => '0');
  signal menu_title_r        : menu_title_t  := MENU_TITLE_BLANK;
  signal menu_artist_r       : menu_artist_t := MENU_ARTIST_BLANK;
  signal menu_diff_r         : menu_diff_t   := MENU_DIFF_BLANK;

  signal awready_s : std_logic;
  signal wready_s  : std_logic;
  signal arready_s : std_logic;
begin
  awready_s <= '1' when (aw_seen = '0' and bvalid_r = '0') else '0';
  wready_s  <= '1' when (w_seen = '0' and bvalid_r = '0') else '0';
  arready_s <= '1' when (rvalid_r = '0') else '0';

  s_axi_awready <= awready_s;
  s_axi_wready  <= wready_s;
  s_axi_bresp   <= "00";
  s_axi_bvalid  <= bvalid_r;

  s_axi_arready <= arready_s;
  s_axi_rdata   <= rdata_r;
  s_axi_rresp   <= "00";
  s_axi_rvalid  <= rvalid_r;

  process (s_axi_aclk)
    variable next_aw_seen : std_logic;
    variable next_w_seen  : std_logic;
    variable wr_addr      : std_logic_vector(C_S_AXI_ADDR_WIDTH - 1 downto 0);
    variable wr_data      : std_logic_vector(31 downto 0);
    variable wr_strb      : std_logic_vector(3 downto 0);
    variable masked_word  : std_logic_vector(31 downto 0);
    variable status_word  : std_logic_vector(31 downto 0);
    variable rd_word_idx  : natural range 0 to 63;
    variable wr_word_idx  : natural range 0 to 63;
    variable str_idx      : natural;
    variable latch_next   : std_logic_vector(3 downto 0);
  begin
    if rising_edge(s_axi_aclk) then
      if s_axi_aresetn = '0' then
        aw_seen             <= '0';
        w_seen              <= '0';
        aw_addr_r           <= (others => '0');
        w_data_r            <= (others => '0');
        w_strb_r            <= (others => '0');
        bvalid_r            <= '0';
        rvalid_r            <= '0';
        rdata_r             <= (others => '0');
        chart_count_r       <= (others => '0');
        chart_ready_r       <= '0';
        load_error_r        <= '0';
        song_time_hi_snap   <= (others => '0');
        start_pulse_r       <= '0';
        pause_pulse_r       <= '0';
        stop_pulse_r        <= '0';
        load_begin_pulse_r  <= '0';
        load_commit_pulse_r <= '0';
        audio_fifo_wr_en_r  <= '0';
        audio_fifo_wdata_r  <= (others => '0');
        kbd_lanes_r         <= (others => '0');
        kbd_connected_r     <= '0';
        btn_press_latch_r   <= (others => '0');
        menu_ctrl_r         <= (others => '0');
        menu_time_info_r    <= (others => '0');
        menu_title_r        <= MENU_TITLE_BLANK;
        menu_artist_r       <= MENU_ARTIST_BLANK;
        menu_diff_r         <= MENU_DIFF_BLANK;
      else
        -- Default one-cycle control pulses low.
        start_pulse_r       <= '0';
        pause_pulse_r       <= '0';
        stop_pulse_r        <= '0';
        load_begin_pulse_r  <= '0';
        load_commit_pulse_r <= '0';
        audio_fifo_wr_en_r  <= '0';

        latch_next := btn_press_latch_r or btn_press_i;

        -- Write response handshake completion.
        if bvalid_r = '1' and s_axi_bready = '1' then
          bvalid_r <= '0';
        end if;

        next_aw_seen := aw_seen;
        next_w_seen  := w_seen;
        wr_addr      := aw_addr_r;
        wr_data      := w_data_r;
        wr_strb      := w_strb_r;

        if s_axi_awvalid = '1' and awready_s = '1' then
          next_aw_seen := '1';
          wr_addr      := s_axi_awaddr;
          aw_addr_r    <= s_axi_awaddr;
        end if;

        if s_axi_wvalid = '1' and wready_s = '1' then
          next_w_seen := '1';
          wr_data     := s_axi_wdata;
          wr_strb     := s_axi_wstrb;
          w_data_r    <= s_axi_wdata;
          w_strb_r    <= s_axi_wstrb;
        end if;

        -- Execute write once both AW and W channels have arrived.
        if next_aw_seen = '1' and next_w_seen = '1' then
          wr_word_idx := to_integer(unsigned(wr_addr(C_S_AXI_ADDR_WIDTH - 1 downto 2)));
          case wr_word_idx is
            when 0 => -- 0x00 CONTROL
              if wr_strb(0) = '1' then
                if wr_data(0) = '1' then
                  start_pulse_r <= '1';
                end if;
                if wr_data(1) = '1' then
                  pause_pulse_r <= '1';
                end if;
                if wr_data(2) = '1' then
                  stop_pulse_r <= '1';
                end if;
                if wr_data(3) = '1' then
                  load_begin_pulse_r <= '1';
                  chart_ready_r      <= '0';
                  load_error_r       <= '0';
                end if;
                if wr_data(4) = '1' then
                  if chart_count_r <= to_unsigned(MAX_NOTES, 32) then
                    load_commit_pulse_r <= '1';
                    chart_ready_r       <= '1';
                    load_error_r        <= '0';
                  else
                    chart_ready_r <= '0';
                    load_error_r  <= '1';
                  end if;
                end if;
              end if;

            when 4 => -- 0x10 CHART_COUNT
              masked_word := std_logic_vector(chart_count_r);
              for b in 0 to 3 loop
                if wr_strb(b) = '1' then
                  masked_word(b * 8 + 7 downto b * 8) := wr_data(b * 8 + 7 downto b * 8);
                end if;
              end loop;
              chart_count_r <= unsigned(masked_word);

            when 8 => -- 0x20 AUDIO_FIFO_DATA
              audio_fifo_wr_en_r <= '1';
              audio_fifo_wdata_r <= wr_data;

            when 10 => -- 0x28 KBD_LANES
              if wr_strb(0) = '1' then
                kbd_lanes_r     <= wr_data(3 downto 0);
                kbd_connected_r <= wr_data(4);
              end if;

            when 11 => -- 0x2C HW_INPUTS (W1C for bits [11:8] button press latches)
              if wr_strb(1) = '1' then
                latch_next := (btn_press_latch_r and not wr_data(11 downto 8)) or btn_press_i;
              end if;

            when 12 => -- 0x30 MENU_CTRL
              masked_word := menu_ctrl_r;
              for b in 0 to 3 loop
                if wr_strb(b) = '1' then
                  masked_word(b * 8 + 7 downto b * 8) := wr_data(b * 8 + 7 downto b * 8);
                end if;
              end loop;
              menu_ctrl_r <= masked_word;

            when 13 => -- 0x34 MENU_TIME_INFO
              masked_word := menu_time_info_r;
              for b in 0 to 3 loop
                if wr_strb(b) = '1' then
                  masked_word(b * 8 + 7 downto b * 8) := wr_data(b * 8 + 7 downto b * 8);
                end if;
              end loop;
              menu_time_info_r <= masked_word;

            when 16 to 23 => -- 0x40..0x5C MENU_TITLE (32 ASCII bytes)
              str_idx := (wr_word_idx - 16) * 4;
              for b in 0 to 3 loop
                if wr_strb(b) = '1' then
                  menu_title_r(str_idx + b) <= wr_data(b * 8 + 7 downto b * 8);
                end if;
              end loop;

            when 24 to 31 => -- 0x60..0x7C MENU_ARTIST (32 ASCII bytes)
              str_idx := (wr_word_idx - 24) * 4;
              for b in 0 to 3 loop
                if wr_strb(b) = '1' then
                  menu_artist_r(str_idx + b) <= wr_data(b * 8 + 7 downto b * 8);
                end if;
              end loop;

            when 32 to 35 => -- 0x80..0x8C MENU_DIFF (16 ASCII bytes)
              str_idx := (wr_word_idx - 32) * 4;
              for b in 0 to 3 loop
                if wr_strb(b) = '1' then
                  menu_diff_r(str_idx + b) <= wr_data(b * 8 + 7 downto b * 8);
                end if;
              end loop;

            when others =>
              null;
          end case;

          aw_seen  <= '0';
          w_seen   <= '0';
          bvalid_r <= '1';
        else
          aw_seen <= next_aw_seen;
          w_seen  <= next_w_seen;
        end if;

        btn_press_latch_r <= latch_next;

        -- Read channel handshake.
        if rvalid_r = '1' and s_axi_rready = '1' then
          rvalid_r <= '0';
        elsif s_axi_arvalid = '1' and arready_s = '1' then
          rd_word_idx := to_integer(unsigned(s_axi_araddr(C_S_AXI_ADDR_WIDTH - 1 downto 2)));
          status_word := (others => '0');
          status_word(2 downto 0) := game_state_i;
          status_word(3)          := chart_ready_r;
          status_word(4)          := load_busy_i;
          status_word(5)          := load_error_r;

          case rd_word_idx is
            when 1 => -- 0x04 STATUS
              rdata_r <= status_word;
            when 2 => -- 0x08 SONG_TIME_LO (atomically latches HI snapshot)
              rdata_r           <= std_logic_vector(song_time_us_i(31 downto 0));
              song_time_hi_snap <= song_time_us_i(63 downto 32);
            when 3 => -- 0x0C SONG_TIME_HI
              rdata_r <= std_logic_vector(song_time_hi_snap);
            when 4 => -- 0x10 CHART_COUNT
              rdata_r <= std_logic_vector(chart_count_r);
            when 5 => -- 0x14 AUDIO_LEVEL
              rdata_r <= audio_level_i;
            when 6 => -- 0x18 SCORE
              rdata_r <= std_logic_vector(score_i);
            when 7 => -- 0x1C COMBO_INFO
              rdata_r <= std_logic_vector(max_combo_i) & std_logic_vector(combo_i);
            when 9 => -- 0x24 AUDIO_FIFO_STATUS
              rdata_r <= audio_fifo_status_i;
            when 10 => -- 0x28 KBD_LANES
              rdata_r <= (31 downto 5 => '0') & kbd_connected_r & kbd_lanes_r;
            when 11 => -- 0x2C HW_INPUTS
              rdata_r <= x"0000" & lane_level_i & btn_press_latch_r & sw_level_i & btn_level_i;
            when 12 => -- 0x30 MENU_CTRL
              rdata_r <= menu_ctrl_r;
            when 13 => -- 0x34 MENU_TIME_INFO
              rdata_r <= menu_time_info_r;
            when 16 to 23 => -- 0x40..0x5C MENU_TITLE
              str_idx := (rd_word_idx - 16) * 4;
              rdata_r <= menu_title_r(str_idx + 3) & menu_title_r(str_idx + 2) &
                         menu_title_r(str_idx + 1) & menu_title_r(str_idx + 0);
            when 24 to 31 => -- 0x60..0x7C MENU_ARTIST
              str_idx := (rd_word_idx - 24) * 4;
              rdata_r <= menu_artist_r(str_idx + 3) & menu_artist_r(str_idx + 2) &
                         menu_artist_r(str_idx + 1) & menu_artist_r(str_idx + 0);
            when 32 to 35 => -- 0x80..0x8C MENU_DIFF
              str_idx := (rd_word_idx - 32) * 4;
              rdata_r <= menu_diff_r(str_idx + 3) & menu_diff_r(str_idx + 2) &
                         menu_diff_r(str_idx + 1) & menu_diff_r(str_idx + 0);
            when others =>
              rdata_r <= (others => '0');
          end case;
          rvalid_r <= '1';
        end if;
      end if;
    end if;
  end process;

  start_pulse_o       <= start_pulse_r;
  pause_pulse_o       <= pause_pulse_r;
  stop_pulse_o        <= stop_pulse_r;
  load_begin_pulse_o  <= load_begin_pulse_r;
  load_commit_pulse_o <= load_commit_pulse_r;
  chart_ready_o       <= chart_ready_r;
  chart_count_o       <= chart_count_r;
  audio_fifo_wr_en_o  <= audio_fifo_wr_en_r;
  audio_fifo_wdata_o  <= audio_fifo_wdata_r;
  kbd_lanes_o         <= kbd_lanes_r;
  kbd_connected_o     <= kbd_connected_r;
  ui_mode_o           <= menu_ctrl_r(2 downto 0);
  menu_selected_o     <= unsigned(menu_ctrl_r(7 downto 4));
  menu_count_o        <= unsigned(menu_ctrl_r(15 downto 8));
  menu_error_o        <= unsigned(menu_ctrl_r(19 downto 16));
  menu_time_bcd_o     <= menu_time_info_r(15 downto 0);
  menu_title_o        <= menu_title_r;
  menu_artist_o       <= menu_artist_r;
  menu_diff_o         <= menu_diff_r;
end architecture;
