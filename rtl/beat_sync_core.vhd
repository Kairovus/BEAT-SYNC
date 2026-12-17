library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.beat_sync_pkg.all;

-- Complete playable BEAT//SYNC PL core with clean dual-clock CDC between:
--   - clk_i       (50 MHz PS AXI / gameplay domain)
--   - pixel_clk_i (74.25 MHz HDMI pixel domain)
-- A VSYNC-edge request/ack snapshot bridge transfers coherent frame state across
-- the clock boundary with zero tearing and no asynchronous multi-bit timing paths.
entity beat_sync_core is
  generic (
    CLK_HZ               : positive := 50_000_000;
    SAMPLE_RATE_HZ       : positive := 48_000;
    DEBOUNCE_MS          : positive := 5;
    USE_INTERNAL_TICK    : boolean  := true;
    PACK_RBG_FOR_RGB2DVI : boolean  := true;
    DUAL_CLOCK_VIDEO     : boolean  := true
  );
  port (
    clk_i                 : in  std_logic;
    rst_i                 : in  std_logic;
    pixel_clk_i           : in  std_logic;
    pixel_rst_i           : in  std_logic;

    -- AXI4-Lite control/status slave (matches software/include/beat_sync_regs.h)
    s_axi_awaddr          : in  std_logic_vector(7 downto 0);
    s_axi_awvalid         : in  std_logic;
    s_axi_awready         : out std_logic;
    s_axi_wdata           : in  std_logic_vector(31 downto 0);
    s_axi_wstrb           : in  std_logic_vector(3 downto 0);
    s_axi_wvalid          : in  std_logic;
    s_axi_wready          : out std_logic;
    s_axi_bresp           : out std_logic_vector(1 downto 0);
    s_axi_bvalid          : out std_logic;
    s_axi_bready          : in  std_logic;
    s_axi_araddr          : in  std_logic_vector(7 downto 0);
    s_axi_arvalid         : in  std_logic;
    s_axi_arready         : out std_logic;
    s_axi_rdata           : out std_logic_vector(31 downto 0);
    s_axi_rresp           : out std_logic_vector(1 downto 0);
    s_axi_rvalid          : out std_logic;
    s_axi_rready          : in  std_logic;

    -- Synchronous Chart BRAM Port-B read interface (16-byte BSYN records, 32-bit word address)
    chart_bram_addr_o     : out unsigned(13 downto 0);
    chart_bram_en_o       : out std_logic;
    chart_bram_dout_i     : in  std_logic_vector(31 downto 0);

    -- Player buttons, switches & optional external audio sample tick/level/FIFO status
    button_i              : in  std_logic_vector(3 downto 0);
    sw_i                  : in  std_logic_vector(3 downto 0) := (others => '0');
    audio_sample_tick_i   : in  std_logic := '0';
    audio_level_i         : in  std_logic_vector(31 downto 0) := (others => '0');
    audio_fifo_status_i   : in  std_logic_vector(31 downto 0) := (others => '0');

    -- 720p video raster input and 1-cycle-aligned video output (pixel_clk_i domain)
    pixel_x_i             : in  unsigned(11 downto 0);
    pixel_y_i             : in  unsigned(10 downto 0);
    hsync_i               : in  std_logic := '0';
    vsync_i               : in  std_logic := '0';
    active_video_i        : in  std_logic;
    rgb_o                 : out std_logic_vector(23 downto 0);
    hsync_o               : out std_logic;
    vsync_o               : out std_logic;
    active_video_o        : out std_logic;

    -- Live gameplay telemetry outputs (clk_i domain)
    game_state_o          : out std_logic_vector(2 downto 0);
    chart_ready_o         : out std_logic;
    judgment_code_o       : out std_logic_vector(2 downto 0);
    judgment_valid_o      : out std_logic;
    lane_judgment_codes_o : out std_logic_vector(11 downto 0);
    lane_judgment_valid_o : out std_logic_vector(3 downto 0);
    score_o               : out unsigned(31 downto 0);
    combo_o               : out unsigned(15 downto 0);
    max_combo_o           : out unsigned(15 downto 0);
    song_time_us_o        : out unsigned(63 downto 0);
    song_time_ms_o        : out unsigned(31 downto 0);
    audio_fifo_wr_en_o    : out std_logic;
    audio_fifo_wdata_o    : out std_logic_vector(31 downto 0);
    audio_fifo_clear_o    : out std_logic;
    is_playing_o          : out std_logic
  );
end entity;

architecture rtl of beat_sync_core is
  attribute ASYNC_REG : string;

  signal axi_aresetn       : std_logic;
  signal start_pulse       : std_logic;
  signal pause_pulse       : std_logic;
  signal stop_pulse        : std_logic;
  signal load_begin_pulse  : std_logic;
  signal load_commit_pulse : std_logic;
  signal chart_ready       : std_logic;
  signal chart_count       : unsigned(31 downto 0);

  signal game_state        : std_logic_vector(2 downto 0);
  signal is_playing        : std_logic;
  signal song_done         : std_logic;

  signal clock_start       : std_logic;
  signal clock_pause       : std_logic;
  signal clock_stop        : std_logic;
  signal internal_tick     : std_logic := '0';
  signal effective_tick    : std_logic;
  signal tick_acc          : natural range 0 to CLK_HZ - 1 := 0;

  signal sample_count      : unsigned(63 downto 0);
  signal song_time_us      : unsigned(63 downto 0);
  signal song_time_ms      : unsigned(31 downto 0);

  signal reader_restart    : std_logic;
  signal chart_note_valid  : std_logic;
  signal chart_note_ready  : std_logic;
  signal chart_note_start  : unsigned(31 downto 0);
  signal chart_note_end    : unsigned(31 downto 0);
  signal chart_note_lane   : unsigned(1 downto 0);
  signal chart_note_kind   : std_logic;
  signal chart_done        : std_logic;

  signal notes_clear       : std_logic;
  signal front_valid       : std_logic_vector(3 downto 0);
  signal front_start_ms    : unsigned(127 downto 0);
  signal front_end_ms      : unsigned(127 downto 0);
  signal front_hold        : std_logic_vector(3 downto 0);
  signal front_holding     : std_logic_vector(3 downto 0);
  signal miss_valid        : std_logic_vector(3 downto 0);
  signal pool_valid        : pool_valid_t;
  signal pool_start_ms     : pool_times_t;
  signal pool_end_ms       : pool_times_t;
  signal pool_hold         : pool_hold_t;
  signal pool_holding      : pool_hold_t;
  signal pool_all_empty    : std_logic;

  signal button_level      : std_logic_vector(3 downto 0);
  signal button_press      : std_logic_vector(3 downto 0);
  signal button_release    : std_logic_vector(3 downto 0);
  signal sw_level          : std_logic_vector(3 downto 0);
  signal kbd_lanes         : std_logic_vector(3 downto 0);
  signal kbd_connected     : std_logic;
  signal lane_level        : std_logic_vector(3 downto 0);
  signal lane_level_d      : std_logic_vector(3 downto 0) := (others => '0');
  signal lane_press        : std_logic_vector(3 downto 0);
  signal lane_release      : std_logic_vector(3 downto 0);
  signal active_press      : std_logic_vector(3 downto 0);
  signal active_release    : std_logic_vector(3 downto 0);

  signal ui_mode           : std_logic_vector(2 downto 0);
  signal menu_selected     : unsigned(3 downto 0);
  signal menu_count        : unsigned(7 downto 0);
  signal menu_error        : unsigned(3 downto 0);
  signal menu_time_bcd     : std_logic_vector(15 downto 0);
  signal menu_title        : menu_title_t;
  signal menu_artist       : menu_artist_t;
  signal menu_diff         : menu_diff_t;

  signal hit_judgments     : lane_judgments_t;
  signal hit_valid         : std_logic_vector(3 downto 0);
  signal hit_miss          : std_logic_vector(3 downto 0);
  signal hit_any_valid     : std_logic;

  signal score_judgments   : lane_judgments_t;
  signal score_valid       : std_logic_vector(3 downto 0);
  signal score_any_valid   : std_logic;
  signal score_judgments_r : lane_judgments_t := (others => J_NONE);
  signal score_valid_r     : std_logic_vector(3 downto 0) := (others => '0');
  signal score_any_valid_r : std_logic := '0';
  signal score_rst         : std_logic;
  signal score_val         : unsigned(31 downto 0);
  signal combo_val         : unsigned(15 downto 0);
  signal max_combo_val     : unsigned(15 downto 0);
  signal last_judgment_r   : judgment_t := J_NONE;

  -- VSYNC-triggered CDC snapshot signals (clk_i -> pixel_clk_i)
  signal vsync_d           : std_logic := '0';
  signal req_tog_pix       : std_logic := '0';
  signal req_sync1_sys     : std_logic := '0';
  signal req_sync2_sys     : std_logic := '0';
  signal req_prev_sys      : std_logic := '0';
  signal ack_tog_sys       : std_logic := '0';
  signal ack_sync1_pix     : std_logic := '0';
  signal ack_sync2_pix     : std_logic := '0';
  signal ack_prev_pix      : std_logic := '0';
  signal cdc_busy_pix      : std_logic := '0';

  attribute ASYNC_REG of req_sync1_sys : signal is "TRUE";
  attribute ASYNC_REG of req_sync2_sys : signal is "TRUE";
  attribute ASYNC_REG of ack_sync1_pix : signal is "TRUE";
  attribute ASYNC_REG of ack_sync2_pix : signal is "TRUE";

  -- Stable snapshot held in clk_i domain while ack propagates to pixel_clk_i
  signal snap_song_time_ms  : unsigned(31 downto 0) := (others => '0');
  signal snap_pool_valid    : pool_valid_t := (others => (others => '0'));
  signal snap_pool_start_ms : pool_times_t := (others => (others => (others => '0')));
  signal snap_pool_end_ms   : pool_times_t := (others => (others => (others => '0')));
  signal snap_pool_hold     : pool_hold_t  := (others => (others => '0'));
  signal snap_pool_holding  : pool_hold_t  := (others => (others => '0'));
  signal snap_button_level  : std_logic_vector(3 downto 0) := (others => '0');
  signal snap_game_state    : std_logic_vector(2 downto 0) := STATE_MENU;
  signal snap_last_judgment : judgment_t := J_NONE;
  signal snap_score         : unsigned(31 downto 0) := (others => '0');
  signal snap_combo         : unsigned(15 downto 0) := (others => '0');
  signal snap_ui_mode       : std_logic_vector(2 downto 0) := UI_MODE_GAMEPLAY;
  signal snap_menu_selected : unsigned(3 downto 0) := (others => '0');
  signal snap_menu_count    : unsigned(7 downto 0) := (others => '0');
  signal snap_menu_error    : unsigned(3 downto 0) := (others => '0');
  signal snap_kbd_connected : std_logic := '0';
  signal snap_menu_time_bcd : std_logic_vector(15 downto 0) := (others => '0');
  signal snap_menu_title    : menu_title_t  := MENU_TITLE_BLANK;
  signal snap_menu_artist   : menu_artist_t := MENU_ARTIST_BLANK;
  signal snap_menu_diff     : menu_diff_t   := MENU_DIFF_BLANK;

  -- Latched video-domain frame state fed into graphics_renderer
  signal pix_song_time_ms  : unsigned(31 downto 0) := (others => '0');
  signal pix_pool_valid    : pool_valid_t := (others => (others => '0'));
  signal pix_pool_start_ms : pool_times_t := (others => (others => (others => '0')));
  signal pix_pool_end_ms   : pool_times_t := (others => (others => (others => '0')));
  signal pix_pool_hold     : pool_hold_t  := (others => (others => '0'));
  signal pix_pool_holding  : pool_hold_t  := (others => (others => '0'));
  signal pix_button_level  : std_logic_vector(3 downto 0) := (others => '0');
  signal pix_game_state    : std_logic_vector(2 downto 0) := STATE_MENU;
  signal pix_last_judgment : judgment_t := J_NONE;
  signal pix_score         : unsigned(31 downto 0) := (others => '0');
  signal pix_combo         : unsigned(15 downto 0) := (others => '0');
  signal pix_ui_mode       : std_logic_vector(2 downto 0) := UI_MODE_GAMEPLAY;
  signal pix_menu_selected : unsigned(3 downto 0) := (others => '0');
  signal pix_menu_count    : unsigned(7 downto 0) := (others => '0');
  signal pix_menu_error    : unsigned(3 downto 0) := (others => '0');
  signal pix_kbd_connected : std_logic := '0';
  signal pix_menu_time_bcd : std_logic_vector(15 downto 0) := (others => '0');
  signal pix_menu_title    : menu_title_t  := MENU_TITLE_BLANK;
  signal pix_menu_artist   : menu_artist_t := MENU_ARTIST_BLANK;
  signal pix_menu_diff     : menu_diff_t   := MENU_DIFF_BLANK;
  signal pix_frame_update  : std_logic := '0';
begin
  axi_aresetn <= not rst_i;

  u_axi_regs : entity work.beat_sync_axi_regs
    port map (
      s_axi_aclk          => clk_i,
      s_axi_aresetn       => axi_aresetn,
      s_axi_awaddr        => s_axi_awaddr,
      s_axi_awvalid       => s_axi_awvalid,
      s_axi_awready       => s_axi_awready,
      s_axi_wdata         => s_axi_wdata,
      s_axi_wstrb         => s_axi_wstrb,
      s_axi_wvalid        => s_axi_wvalid,
      s_axi_wready        => s_axi_wready,
      s_axi_bresp         => s_axi_bresp,
      s_axi_bvalid        => s_axi_bvalid,
      s_axi_bready        => s_axi_bready,
      s_axi_araddr        => s_axi_araddr,
      s_axi_arvalid       => s_axi_arvalid,
      s_axi_arready       => s_axi_arready,
      s_axi_rdata         => s_axi_rdata,
      s_axi_rresp         => s_axi_rresp,
      s_axi_rvalid        => s_axi_rvalid,
      s_axi_rready        => s_axi_rready,
      game_state_i        => game_state,
      load_busy_i         => '0',
      song_time_us_i      => song_time_us,
      audio_level_i       => audio_level_i,
      score_i             => score_val,
      combo_i             => combo_val,
      max_combo_i         => max_combo_val,
      audio_fifo_status_i => audio_fifo_status_i,
      btn_level_i         => button_level,
      btn_press_i         => button_press,
      sw_level_i          => sw_level,
      lane_level_i        => lane_level,
      start_pulse_o       => start_pulse,
      pause_pulse_o       => pause_pulse,
      stop_pulse_o        => stop_pulse,
      load_begin_pulse_o  => load_begin_pulse,
      load_commit_pulse_o => load_commit_pulse,
      chart_ready_o       => chart_ready,
      chart_count_o       => chart_count,
      audio_fifo_wr_en_o  => audio_fifo_wr_en_o,
      audio_fifo_wdata_o  => audio_fifo_wdata_o,
      kbd_lanes_o         => kbd_lanes,
      kbd_connected_o     => kbd_connected,
      ui_mode_o           => ui_mode,
      menu_selected_o     => menu_selected,
      menu_count_o        => menu_count,
      menu_error_o        => menu_error,
      menu_time_bcd_o     => menu_time_bcd,
      menu_title_o        => menu_title,
      menu_artist_o       => menu_artist,
      menu_diff_o         => menu_diff
    );

  is_playing <= '1' when game_state = STATE_PLAYING else '0';
  song_done  <= '1' when (is_playing = '1' and chart_done = '1' and pool_all_empty = '1') else '0';

  u_fsm : entity work.game_fsm
    port map (
      clk_i         => clk_i,
      rst_i         => rst_i,
      chart_ready_i => chart_ready,
      load_begin_i  => load_begin_pulse,
      load_commit_i => load_commit_pulse,
      start_i       => start_pulse,
      pause_i       => pause_pulse,
      resume_i      => start_pulse,
      stop_i        => stop_pulse,
      song_done_i   => song_done,
      state_o       => game_state
    );

  gen_internal_tick : if USE_INTERNAL_TICK generate
    process (clk_i)
      variable next_acc : natural;
    begin
      if rising_edge(clk_i) then
        if rst_i = '1' then
          tick_acc      <= 0;
          internal_tick <= '0';
        else
          next_acc := tick_acc + SAMPLE_RATE_HZ;
          if next_acc >= CLK_HZ then
            tick_acc      <= next_acc - CLK_HZ;
            internal_tick <= '1';
          else
            tick_acc      <= next_acc;
            internal_tick <= '0';
          end if;
        end if;
      end if;
    end process;
    effective_tick <= internal_tick;
  else generate
    effective_tick <= audio_sample_tick_i;
  end generate;

  clock_start <= '1' when (start_pulse = '1' and chart_ready = '1' and
                           (game_state = STATE_READY or game_state = STATE_PAUSED or game_state = STATE_MENU))
                     else '0';
  clock_pause <= pause_pulse or song_done;
  clock_stop  <= stop_pulse or load_begin_pulse or load_commit_pulse;

  u_clock : entity work.song_clock
    generic map (
      SAMPLE_RATE_HZ => SAMPLE_RATE_HZ
    )
    port map (
      clk_i             => clk_i,
      rst_i             => rst_i,
      start_i           => clock_start,
      pause_i           => clock_pause,
      stop_i            => clock_stop,
      audio_sample_tick => effective_tick,
      running_o         => open,
      sample_count_o    => sample_count,
      time_us_o         => song_time_us,
      time_ms_o         => song_time_ms
    );

  reader_restart <= load_commit_pulse or stop_pulse;

  u_reader : entity work.chart_reader
    generic map (
      LOOKAHEAD_MS => 1024
    )
    port map (
      clk_i           => clk_i,
      rst_i           => rst_i,
      clear_i         => load_begin_pulse,
      enable_i        => is_playing,
      restart_i       => reader_restart,
      chart_count_i   => chart_count,
      song_time_ms_i  => song_time_ms,
      bram_addr_o     => chart_bram_addr_o,
      bram_en_o       => chart_bram_en_o,
      bram_dout_i     => chart_bram_dout_i,
      note_valid_o    => chart_note_valid,
      note_ready_i    => chart_note_ready,
      note_start_ms_o => chart_note_start,
      note_end_ms_o   => chart_note_end,
      note_lane_o     => chart_note_lane,
      note_kind_o     => chart_note_kind,
      chart_done_o    => chart_done
    );

  u_input : entity work.input_controller
    generic map (
      CLOCK_HZ    => CLK_HZ,
      DEBOUNCE_MS => DEBOUNCE_MS
    )
    port map (
      clk_i          => clk_i,
      rst_i          => rst_i,
      button_i       => button_i,
      button_level_o => button_level,
      press_o        => button_press,
      release_o      => button_release
    );

  u_switches : entity work.input_controller
    generic map (
      CLOCK_HZ    => CLK_HZ,
      DEBOUNCE_MS => DEBOUNCE_MS
    )
    port map (
      clk_i          => clk_i,
      rst_i          => rst_i,
      button_i       => sw_i,
      button_level_o => sw_level,
      press_o        => open,
      release_o      => open
    );

  -- Combine debounced physical buttons (BTN0..3) and synchronous USB HID keyboard lanes (D/F/J/K).
  -- Inactive keyboard (0x0) leaves physical buttons completely unaffected; both can form chords.
  lane_level <= button_level or kbd_lanes;

  process (clk_i)
  begin
    if rising_edge(clk_i) then
      if rst_i = '1' then
        lane_level_d <= (others => '0');
      else
        lane_level_d <= lane_level;
      end if;
    end if;
  end process;

  lane_press     <= lane_level and not lane_level_d;
  lane_release   <= (not lane_level) and lane_level_d;
  active_press   <= lane_press when is_playing = '1' else (others => '0');
  active_release <= (lane_release or (front_holding and not lane_level))
                    when is_playing = '1' else (others => '0');
  notes_clear    <= stop_pulse or load_begin_pulse or load_commit_pulse;

  u_notes : entity work.note_controller
    generic map (
      MISS_TAIL_MS => 120
    )
    port map (
      clk_i                 => clk_i,
      rst_i                 => rst_i,
      clear_i               => notes_clear,
      song_time_ms_i        => song_time_ms,
      chart_note_valid_i    => chart_note_valid,
      chart_note_start_ms_i => chart_note_start,
      chart_note_end_ms_i   => chart_note_end,
      chart_note_lane_i     => chart_note_lane,
      chart_note_kind_i     => chart_note_kind,
      chart_note_ready_o    => chart_note_ready,
      hit_valid_i           => hit_valid,
      hit_miss_i            => hit_miss,
      miss_valid_o          => miss_valid,
      active_valid_o        => front_valid,
      active_start_ms_o     => front_start_ms,
      active_end_ms_o       => front_end_ms,
      active_hold_o         => front_hold,
      active_holding_o      => front_holding,
      pool_valid_o          => pool_valid,
      pool_start_ms_o       => pool_start_ms,
      pool_end_ms_o         => pool_end_ms,
      pool_hold_o           => pool_hold,
      pool_holding_o        => pool_holding,
      all_empty_o           => pool_all_empty
    );

  u_hit : entity work.hit_detector
    port map (
      song_time_ms_i   => song_time_ms,
      note_valid_i     => front_valid,
      note_time_ms_i   => front_start_ms,
      note_end_ms_i    => front_end_ms,
      holding_i        => front_holding,
      press_i          => active_press,
      release_i        => active_release,
      lane_judgments_o => hit_judgments,
      lane_valid_o     => hit_valid,
      any_valid_o      => hit_any_valid
    );

  process (all)
  begin
    for lane in 0 to NUM_LANES - 1 loop
      if hit_judgments(lane) = J_MISS then
        hit_miss(lane) <= '1';
      else
        hit_miss(lane) <= '0';
      end if;
    end loop;
  end process;

  process (all)
    variable any_evt : std_logic;
  begin
    any_evt := '0';
    for lane in 0 to NUM_LANES - 1 loop
      if hit_valid(lane) = '1' then
        score_judgments(lane) <= hit_judgments(lane);
        score_valid(lane)     <= '1';
        any_evt               := '1';
      elsif miss_valid(lane) = '1' then
        score_judgments(lane) <= J_MISS;
        score_valid(lane)     <= '1';
        any_evt               := '1';
      else
        score_judgments(lane) <= J_NONE;
        score_valid(lane)     <= '0';
      end if;
    end loop;
    score_any_valid <= any_evt;
  end process;

  score_rst <= rst_i or stop_pulse or load_begin_pulse or load_commit_pulse;

  -- Register judgment events before score_controller to break the 41-level
  -- note_controller -> hit_detector -> score_controller combinational path.
  process (clk_i)
  begin
    if rising_edge(clk_i) then
      if score_rst = '1' then
        score_judgments_r <= (others => J_NONE);
        score_valid_r     <= (others => '0');
        score_any_valid_r <= '0';
      else
        score_judgments_r <= score_judgments;
        score_valid_r     <= score_valid;
        score_any_valid_r <= score_any_valid;
      end if;
    end if;
  end process;

  u_score : entity work.score_controller
    port map (
      clk_i            => clk_i,
      rst_i            => score_rst,
      lane_judgments_i => score_judgments_r,
      lane_valid_i     => score_valid_r,
      score_o          => score_val,
      combo_o          => combo_val,
      max_combo_o      => max_combo_val
    );

  process (clk_i)
  begin
    if rising_edge(clk_i) then
      if score_rst = '1' then
        last_judgment_r <= J_NONE;
      elsif score_any_valid_r = '1' then
        last_judgment_r <= summary_judgment(score_judgments_r, score_valid_r);
      end if;
    end if;
  end process;

  -- Frame-coherent CDC bridge (50 MHz gameplay -> 74.25 MHz pixel domain).
  gen_dual_clk_cdc : if DUAL_CLOCK_VIDEO generate
    -- Gameplay clock side: capture coherent snapshot on synchronized VSYNC toggle.
    cdc_sys_proc : process (clk_i)
    begin
      if rising_edge(clk_i) then
        if rst_i = '1' then
          req_sync1_sys      <= '0';
          req_sync2_sys      <= '0';
          req_prev_sys       <= '0';
          ack_tog_sys        <= '0';
          snap_song_time_ms  <= (others => '0');
          snap_pool_valid    <= (others => (others => '0'));
          snap_pool_start_ms <= (others => (others => (others => '0')));
          snap_pool_end_ms   <= (others => (others => (others => '0')));
          snap_pool_hold     <= (others => (others => '0'));
          snap_pool_holding  <= (others => (others => '0'));
          snap_button_level  <= (others => '0');
          snap_game_state    <= STATE_MENU;
          snap_last_judgment <= J_NONE;
          snap_score         <= (others => '0');
          snap_combo         <= (others => '0');
          snap_ui_mode       <= UI_MODE_GAMEPLAY;
          snap_menu_selected <= (others => '0');
          snap_menu_count    <= (others => '0');
          snap_menu_error    <= (others => '0');
          snap_kbd_connected <= '0';
          snap_menu_time_bcd <= (others => '0');
          snap_menu_title    <= MENU_TITLE_BLANK;
          snap_menu_artist   <= MENU_ARTIST_BLANK;
          snap_menu_diff     <= MENU_DIFF_BLANK;
        else
          req_sync1_sys <= req_tog_pix;
          req_sync2_sys <= req_sync1_sys;
          req_prev_sys  <= req_sync2_sys;

          if req_sync2_sys /= req_prev_sys then
            snap_song_time_ms  <= song_time_ms;
            snap_pool_valid    <= pool_valid;
            snap_pool_start_ms <= pool_start_ms;
            snap_pool_end_ms   <= pool_end_ms;
            snap_pool_hold     <= pool_hold;
            snap_pool_holding  <= pool_holding;
            snap_button_level  <= lane_level;
            snap_game_state    <= game_state;
            snap_last_judgment <= last_judgment_r;
            snap_score         <= score_val;
            snap_combo         <= combo_val;
            snap_ui_mode       <= ui_mode;
            snap_menu_selected <= menu_selected;
            snap_menu_count    <= menu_count;
            snap_menu_error    <= menu_error;
            snap_kbd_connected <= kbd_connected;
            snap_menu_time_bcd <= menu_time_bcd;
            snap_menu_title    <= menu_title;
            snap_menu_artist   <= menu_artist;
            snap_menu_diff     <= menu_diff;
            ack_tog_sys        <= not ack_tog_sys;
          end if;
        end if;
      end if;
    end process;

    -- Pixel clock side: request snapshot on VSYNC rising edge, latch on synchronized ack.
    cdc_pix_proc : process (pixel_clk_i)
    begin
      if rising_edge(pixel_clk_i) then
        if pixel_rst_i = '1' then
          vsync_d           <= '0';
          req_tog_pix       <= '0';
          ack_sync1_pix     <= '0';
          ack_sync2_pix     <= '0';
          ack_prev_pix      <= '0';
          cdc_busy_pix      <= '0';
          pix_song_time_ms  <= (others => '0');
          pix_pool_valid    <= (others => (others => '0'));
          pix_pool_start_ms <= (others => (others => (others => '0')));
          pix_pool_end_ms   <= (others => (others => (others => '0')));
          pix_pool_hold     <= (others => (others => '0'));
          pix_pool_holding  <= (others => (others => '0'));
          pix_button_level  <= (others => '0');
          pix_game_state    <= STATE_MENU;
          pix_last_judgment <= J_NONE;
          pix_score         <= (others => '0');
          pix_combo         <= (others => '0');
          pix_ui_mode       <= UI_MODE_GAMEPLAY;
          pix_menu_selected <= (others => '0');
          pix_menu_count    <= (others => '0');
          pix_menu_error    <= (others => '0');
          pix_kbd_connected <= '0';
          pix_menu_time_bcd <= (others => '0');
          pix_menu_title    <= MENU_TITLE_BLANK;
          pix_menu_artist   <= MENU_ARTIST_BLANK;
          pix_menu_diff     <= MENU_DIFF_BLANK;
          pix_frame_update  <= '0';
        else
          vsync_d          <= vsync_i;
          ack_sync1_pix    <= ack_tog_sys;
          ack_sync2_pix    <= ack_sync1_pix;
          ack_prev_pix     <= ack_sync2_pix;
          pix_frame_update <= '0';

          if ack_sync2_pix /= ack_prev_pix then
            pix_song_time_ms  <= snap_song_time_ms;
            pix_pool_valid    <= snap_pool_valid;
            pix_pool_start_ms <= snap_pool_start_ms;
            pix_pool_end_ms   <= snap_pool_end_ms;
            pix_pool_hold     <= snap_pool_hold;
            pix_pool_holding  <= snap_pool_holding;
            pix_button_level  <= snap_button_level;
            pix_game_state    <= snap_game_state;
            pix_last_judgment <= snap_last_judgment;
            pix_score         <= snap_score;
            pix_combo         <= snap_combo;
            pix_ui_mode       <= snap_ui_mode;
            pix_menu_selected <= snap_menu_selected;
            pix_menu_count    <= snap_menu_count;
            pix_menu_error    <= snap_menu_error;
            pix_kbd_connected <= snap_kbd_connected;
            pix_menu_time_bcd <= snap_menu_time_bcd;
            pix_menu_title    <= snap_menu_title;
            pix_menu_artist   <= snap_menu_artist;
            pix_menu_diff     <= snap_menu_diff;
            cdc_busy_pix      <= '0';
            pix_frame_update  <= '1';
          elsif vsync_i = '1' and vsync_d = '0' and cdc_busy_pix = '0' then
            req_tog_pix  <= not req_tog_pix;
            cdc_busy_pix <= '1';
          end if;
        end if;
      end if;
    end process;
  else generate
    pix_song_time_ms  <= song_time_ms;
    pix_pool_valid    <= pool_valid;
    pix_pool_start_ms <= pool_start_ms;
    pix_pool_end_ms   <= pool_end_ms;
    pix_pool_hold     <= pool_hold;
    pix_pool_holding  <= pool_holding;
    pix_button_level  <= lane_level;
    pix_game_state    <= game_state;
    pix_last_judgment <= last_judgment_r;
    pix_score         <= score_val;
    pix_combo         <= combo_val;
    pix_ui_mode       <= ui_mode;
    pix_menu_selected <= menu_selected;
    pix_menu_count    <= menu_count;
    pix_menu_error    <= menu_error;
    pix_kbd_connected <= kbd_connected;
    pix_menu_time_bcd <= menu_time_bcd;
    pix_menu_title    <= menu_title;
    pix_menu_artist   <= menu_artist;
    pix_menu_diff     <= menu_diff;
    pix_frame_update  <= vsync_i;
  end generate;

  u_renderer : entity work.graphics_renderer
    generic map (
      PACK_RBG_FOR_RGB2DVI => PACK_RBG_FOR_RGB2DVI
    )
    port map (
      clk_i           => pixel_clk_i,
      rst_i           => pixel_rst_i,
      frame_update_i  => pix_frame_update,
      x_i             => pixel_x_i,
      y_i             => pixel_y_i,
      hsync_i         => hsync_i,
      vsync_i         => vsync_i,
      active_video_i  => active_video_i,
      song_time_ms_i  => pix_song_time_ms,
      pool_valid_i    => pix_pool_valid,
      pool_start_ms_i => pix_pool_start_ms,
      pool_end_ms_i   => pix_pool_end_ms,
      pool_hold_i     => pix_pool_hold,
      pool_holding_i  => pix_pool_holding,
      button_level_i  => pix_button_level,
      game_state_i    => pix_game_state,
      last_judgment_i => pix_last_judgment,
      score_i         => pix_score,
      combo_i         => pix_combo,
      ui_mode_i       => pix_ui_mode,
      menu_selected_i => pix_menu_selected,
      menu_count_i    => pix_menu_count,
      menu_error_i    => pix_menu_error,
      kbd_connected_i => pix_kbd_connected,
      menu_time_bcd_i => pix_menu_time_bcd,
      menu_title_i    => pix_menu_title,
      menu_artist_i   => pix_menu_artist,
      menu_diff_i     => pix_menu_diff,
      rgb_o           => rgb_o,
      hsync_o         => hsync_o,
      vsync_o         => vsync_o,
      active_video_o  => active_video_o
    );

  game_state_o          <= game_state;
  chart_ready_o         <= chart_ready;
  judgment_code_o       <= judgment_code(summary_judgment(score_judgments, score_valid));
  judgment_valid_o      <= score_any_valid;
  lane_judgment_codes_o <= pack_lane_judgments(score_judgments);
  lane_judgment_valid_o <= score_valid;
  score_o               <= score_val;
  combo_o               <= combo_val;
  max_combo_o           <= max_combo_val;
  song_time_us_o        <= song_time_us;
  song_time_ms_o        <= song_time_ms;
  audio_fifo_clear_o    <= stop_pulse or load_begin_pulse or load_commit_pulse;
  is_playing_o          <= is_playing;
end architecture;
