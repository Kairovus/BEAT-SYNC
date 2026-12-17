library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;
use work.beat_sync_pkg.all;

-- End-to-end behavioral testbench for the full playable beat_sync_core:
--   AXI4-Lite chart load handshake (valid + over-capacity error) ->
--   BRAM chart_reader -> pooled note_controller -> input_controller debounce ->
--   parallel hit_detector (single + 2-lane chords + hold) -> score_controller ->
--   auto-miss combo reset -> STATE_RESULTS -> RBG-packed graphics_renderer check.
entity tb_beat_sync_core is
end entity;

architecture sim of tb_beat_sync_core is
  signal clk       : std_logic := '0';
  signal rst       : std_logic := '1';
  signal pixel_clk : std_logic := '0';
  signal pixel_rst : std_logic := '1';

  -- AXI4-Lite signals
  signal awaddr  : std_logic_vector(7 downto 0) := (others => '0');
  signal awvalid : std_logic := '0';
  signal awready : std_logic;
  signal wdata   : std_logic_vector(31 downto 0) := (others => '0');
  signal wstrb   : std_logic_vector(3 downto 0) := (others => '1');
  signal wvalid  : std_logic := '0';
  signal wready  : std_logic;
  signal bresp   : std_logic_vector(1 downto 0);
  signal bvalid  : std_logic;
  signal bready  : std_logic := '0';
  signal araddr  : std_logic_vector(7 downto 0) := (others => '0');
  signal arvalid : std_logic := '0';
  signal arready : std_logic;
  signal rdata   : std_logic_vector(31 downto 0);
  signal rresp   : std_logic_vector(1 downto 0);
  signal rvalid  : std_logic;
  signal rready  : std_logic := '0';

  -- Behavioral chart BRAM (1-cycle synchronous read latency)
  type bram_mem_t is array (0 to 255) of std_logic_vector(31 downto 0);
  signal bram_mem  : bram_mem_t := (others => (others => '0'));
  signal bram_addr : unsigned(13 downto 0);
  signal bram_en   : std_logic;
  signal bram_dout : std_logic_vector(31 downto 0) := (others => '0');

  -- Inputs & video raster
  signal button_i     : std_logic_vector(3 downto 0) := (others => '0');
  signal sw_i         : std_logic_vector(3 downto 0) := (others => '0');
  signal sample_tick  : std_logic := '0';
  signal pixel_x      : unsigned(11 downto 0) := (others => '0');
  signal pixel_y      : unsigned(10 downto 0) := (others => '0');
  signal vsync_i      : std_logic := '0';
  signal active_video : std_logic := '0';
  signal rgb_o        : std_logic_vector(23 downto 0);
  signal hsync_o      : std_logic;
  signal vsync_o      : std_logic;
  signal active_o     : std_logic;

  -- Core telemetry
  signal game_state          : std_logic_vector(2 downto 0);
  signal chart_ready         : std_logic;
  signal judgment_code_o     : std_logic_vector(2 downto 0);
  signal judgment_valid_o    : std_logic;
  signal lane_judgment_codes : std_logic_vector(11 downto 0);
  signal lane_judgment_valid : std_logic_vector(3 downto 0);
  signal score_o             : unsigned(31 downto 0);
  signal combo_o             : unsigned(15 downto 0);
  signal max_combo_o         : unsigned(15 downto 0);
  signal song_time_us_o      : unsigned(63 downto 0);
  signal song_time_ms_o      : unsigned(31 downto 0);
begin
  clk       <= not clk after 10 ns;        -- 50 MHz AXI/gameplay clock
  pixel_clk <= not pixel_clk after 6734 ps; -- ~74.25 MHz HDMI pixel clock

  -- Synchronous 1-cycle-latency BRAM model matching Vivado Block Memory Generator.
  bram_proc : process (clk)
  begin
    if rising_edge(clk) then
      if bram_en = '1' then
        bram_dout <= bram_mem(to_integer(bram_addr(7 downto 0)));
      end if;
    end if;
  end process;

  dut : entity work.beat_sync_core
    generic map (
      CLK_HZ               => 1_000, -- 2-cycle debounce in sim for fast verification
      SAMPLE_RATE_HZ       => 48_000,
      DEBOUNCE_MS          => 2,
      USE_INTERNAL_TICK    => false,
      PACK_RBG_FOR_RGB2DVI => true,
      DUAL_CLOCK_VIDEO     => true
    )
    port map (
      clk_i                 => clk,
      rst_i                 => rst,
      pixel_clk_i           => pixel_clk,
      pixel_rst_i           => pixel_rst,
      s_axi_awaddr          => awaddr,
      s_axi_awvalid         => awvalid,
      s_axi_awready         => awready,
      s_axi_wdata           => wdata,
      s_axi_wstrb           => wstrb,
      s_axi_wvalid          => wvalid,
      s_axi_wready          => wready,
      s_axi_bresp           => bresp,
      s_axi_bvalid          => bvalid,
      s_axi_bready          => bready,
      s_axi_araddr          => araddr,
      s_axi_arvalid         => arvalid,
      s_axi_arready         => arready,
      s_axi_rdata           => rdata,
      s_axi_rresp           => rresp,
      s_axi_rvalid          => rvalid,
      s_axi_rready          => rready,
      chart_bram_addr_o     => bram_addr,
      chart_bram_en_o       => bram_en,
      chart_bram_dout_i     => bram_dout,
      button_i              => button_i,
      sw_i                  => sw_i,
      audio_sample_tick_i   => sample_tick,
      audio_level_i         => x"00001234",
      pixel_x_i             => pixel_x,
      pixel_y_i             => pixel_y,
      hsync_i               => '0',
      vsync_i               => vsync_i,
      active_video_i        => active_video,
      rgb_o                 => rgb_o,
      hsync_o               => hsync_o,
      vsync_o               => vsync_o,
      active_video_o        => active_o,
      game_state_o          => game_state,
      chart_ready_o         => chart_ready,
      judgment_code_o       => judgment_code_o,
      judgment_valid_o      => judgment_valid_o,
      lane_judgment_codes_o => lane_judgment_codes,
      lane_judgment_valid_o => lane_judgment_valid,
      score_o               => score_o,
      combo_o               => combo_o,
      max_combo_o           => max_combo_o,
      song_time_us_o        => song_time_us_o,
      song_time_ms_o        => song_time_ms_o
    );

  verify : process
    variable rd_val  : std_logic_vector(31 downto 0);
    variable time_lo : unsigned(31 downto 0);
    variable time_hi : unsigned(31 downto 0);

    procedure axi_write(addr : natural; val : unsigned(31 downto 0)) is
      variable aw_done : boolean := false;
      variable w_done  : boolean := false;
    begin
      wait until falling_edge(clk);
      awaddr  <= std_logic_vector(to_unsigned(addr, 8));
      awvalid <= '1';
      wdata   <= std_logic_vector(val);
      wstrb   <= "1111";
      wvalid  <= '1';
      bready  <= '1';

      while not (aw_done and w_done) loop
        wait until rising_edge(clk);
        if awready = '1' and awvalid = '1' then
          aw_done := true;
        end if;
        if wready = '1' and wvalid = '1' then
          w_done := true;
        end if;
        wait until falling_edge(clk);
        if aw_done then awvalid <= '0'; end if;
        if w_done  then wvalid  <= '0'; end if;
      end loop;

      loop
        wait until rising_edge(clk);
        exit when bvalid = '1';
      end loop;
      assert bresp = "00" report "AXI write returned non-OKAY BRESP" severity failure;
      wait until falling_edge(clk);
      bready <= '0';
    end procedure;

    procedure axi_read(addr : natural; variable out_val : out std_logic_vector(31 downto 0)) is
    begin
      wait until falling_edge(clk);
      araddr  <= std_logic_vector(to_unsigned(addr, 8));
      arvalid <= '1';
      rready  <= '1';

      loop
        wait until rising_edge(clk);
        exit when arready = '1';
      end loop;
      wait until falling_edge(clk);
      arvalid <= '0';

      loop
        wait until rising_edge(clk);
        exit when rvalid = '1';
      end loop;
      assert rresp = "00" report "AXI read returned non-OKAY RRESP" severity failure;
      out_val := rdata;
      wait until falling_edge(clk);
      rready <= '0';
    end procedure;

    procedure write_bsyn_note(
      idx      : natural;
      t_start  : natural;
      t_end    : natural;
      lane     : natural;
      kind     : natural;
      note_id  : natural
    ) is
      variable word2 : unsigned(31 downto 0);
    begin
      word2 := to_unsigned(kind * 256 + lane, 32);
      bram_mem(idx * 4 + 0) <= std_logic_vector(to_unsigned(t_start, 32));
      bram_mem(idx * 4 + 1) <= std_logic_vector(to_unsigned(t_end, 32));
      bram_mem(idx * 4 + 2) <= std_logic_vector(word2);
      bram_mem(idx * 4 + 3) <= std_logic_vector(to_unsigned(note_id, 32));
    end procedure;

    procedure advance_ms(ms_steps : positive) is
    begin
      wait until falling_edge(clk);
      sample_tick <= '1';
      for i in 1 to ms_steps * 48 loop
        wait until rising_edge(clk);
      end loop;
      wait until falling_edge(clk);
      sample_tick <= '0';
    end procedure;

    procedure set_buttons(mask : std_logic_vector(3 downto 0)) is
    begin
      wait until falling_edge(clk);
      button_i <= mask;
      for i in 1 to 8 loop
        wait until rising_edge(clk);
      end loop;
      wait for 1 ns;
    end procedure;

    procedure press_buttons(mask : std_logic_vector(3 downto 0)) is
    begin
      set_buttons(mask);
      set_buttons("0000");
    end procedure;

    procedure sync_video_snapshot is
    begin
      wait until falling_edge(pixel_clk);
      vsync_i <= '1';
      wait until rising_edge(pixel_clk);
      wait until falling_edge(pixel_clk);
      vsync_i <= '0';
      -- Allow 2-FF req + sys snapshot + 2-FF ack + 32-cycle VBLANK precompute to complete.
      for i in 1 to 64 loop
        wait until rising_edge(pixel_clk);
      end loop;
    end procedure;
  begin
    -- Release reset in both clock domains.
    for i in 1 to 4 loop
      wait until rising_edge(clk);
    end loop;
    wait until falling_edge(clk);
    rst <= '0';
    wait until falling_edge(pixel_clk);
    pixel_rst <= '0';
    wait until rising_edge(clk);
    assert game_state = STATE_MENU and chart_ready = '0'
      report "Core must reset into STATE_MENU with chart_ready='0'" severity failure;

    -- 1. Verify over-capacity chart commit triggers STATUS.LOAD_ERROR.
    axi_write(16#10#, to_unsigned(5000, 32)); -- > MAX_CHART_NOTES (4096)
    axi_write(16#00#, to_unsigned(16#10#, 32)); -- LOAD_COMMIT
    axi_read(16#04#, rd_val);
    assert rd_val(5) = '1' and rd_val(3) = '0'
      report "Over-capacity LOAD_COMMIT must set LOAD_ERROR and keep CHART_READY low" severity failure;

    -- 2. Execute PS-to-PL load sequence with 7 notes (tap, 2-lane chord, hold+tap chord, auto-miss, early-release hold).
    axi_write(16#00#, to_unsigned(16#0C#, 32)); -- STOP | LOAD_BEGIN
    write_bsyn_note(0, 100, 100, 0, 0, 0);
    write_bsyn_note(1, 200, 200, 0, 0, 1);
    write_bsyn_note(2, 200, 200, 3, 0, 2);
    write_bsyn_note(3, 300, 450, 1, 1, 3);
    write_bsyn_note(4, 300, 300, 2, 0, 4);
    write_bsyn_note(5, 500, 500, 2, 0, 5);
    write_bsyn_note(6, 700, 950, 0, 1, 6);

    axi_write(16#10#, to_unsigned(7, 32));      -- CHART_COUNT = 7
    axi_write(16#00#, to_unsigned(16#10#, 32)); -- LOAD_COMMIT
    axi_read(16#04#, rd_val);
    assert rd_val(3) = '1' and rd_val(4) = '0' and rd_val(5) = '0' and rd_val(2 downto 0) = STATE_READY
      report "Expected CHART_READY=1 and STATE_READY after valid LOAD_COMMIT" severity failure;

    -- 3. Start gameplay and verify STATE_PLAYING.
    axi_write(16#00#, to_unsigned(16#01#, 32)); -- START
    wait until rising_edge(clk);
    wait for 1 ns;
    assert game_state = STATE_PLAYING
      report "Core did not enter STATE_PLAYING after START" severity failure;

    -- 4. Advance to t = 100 ms (all 6 notes are now prefetched into the pooled scheduler).
    advance_ms(100);
    wait for 1 ns;
    assert song_time_ms_o = to_unsigned(100, 32)
      report "Expected song_time_ms = 100 ms" severity failure;

    -- 5. Trigger VSYNC CDC snapshot from 50 MHz -> 74.25 MHz and check RBG pixels.
    sync_video_snapshot;

    wait until falling_edge(pixel_clk);
    pixel_x      <= to_unsigned(400, 12); -- center of lane 0 (320..479)
    pixel_y      <= to_unsigned(600, 11); -- JUDGE_Y (note 0 at t=100 ms)
    active_video <= '1';
    wait until rising_edge(pixel_clk);
    wait for 1 ns;
    assert active_o = '1' and rgb_o = x"22EED3"
      report "Expected RBG-packed cyan pixel (0x22EED3) on lane 0 note head" severity failure;

    wait until falling_edge(pixel_clk);
    pixel_x      <= to_unsigned(560, 12); -- center of lane 1 (480..639)
    pixel_y      <= to_unsigned(440, 11); -- middle of note 3 hold body (y=395..483)
    active_video <= '1';
    wait until rising_edge(pixel_clk);
    wait for 1 ns;
    assert rgb_o = x"9D4D17"
      report "Expected RBG-packed hold-body pixel (0x9D4D17) on lane 1" severity failure;

    wait until falling_edge(pixel_clk);
    active_video <= '0';
    wait until rising_edge(pixel_clk);
    wait for 1 ns;
    assert active_o = '0' and rgb_o = x"000000"
      report "Blanking must output black (0x000000)" severity failure;

    -- 6. Hit note 0 (lane 0 tap) -> Perfect: score = 300, combo = 1.
    press_buttons("0001");
    assert score_o = to_unsigned(300, 32) and combo_o = to_unsigned(1, 16)
      report "Note 0 single-lane hit score/combo mismatch" severity failure;

    -- 7. Advance to t = 200 ms and hit 2-lane chord (lanes 0 & 3) -> score = 903, combo = 3.
    advance_ms(100);
    press_buttons("1001");
    assert score_o = to_unsigned(903, 32) and combo_o = to_unsigned(3, 16)
      report "2-lane chord at 200 ms score/combo mismatch" severity failure;

    -- 8. Advance to t = 300 ms and hit hold+tap chord (lanes 1 & 2) -> score = 1510, combo = 5.
    --    Release lane 2 (tap) immediately while sustaining lane 1 (hold 300..450 ms).
    advance_ms(100);
    set_buttons("0110");
    assert score_o = to_unsigned(1510, 32) and combo_o = to_unsigned(5, 16) and max_combo_o = to_unsigned(5, 16)
      report "Hold+tap chord at 300 ms score/combo mismatch" severity failure;
    set_buttons("0010"); -- release tap lane 2, keep hold lane 1 pressed
    assert combo_o = to_unsigned(5, 16)
      report "Releasing tap lane 2 must not disturb held lane 1" severity failure;

    -- 8b. Mid-hold at t = 380 ms: verify renderer anchors held note head at JUDGE_Y (600)
    --     and clamps hold body above JUDGE_Y (no bleed to y = 620).
    advance_ms(80);
    sync_video_snapshot;
    wait until falling_edge(pixel_clk);
    pixel_x      <= to_unsigned(560, 12);
    pixel_y      <= to_unsigned(570, 11); -- remaining hold body (tail_y=559..bot_y=600)
    active_video <= '1';
    wait until rising_edge(pixel_clk);
    wait for 1 ns;
    assert rgb_o = x"9D4D17"
      report "Expected shrinking hold body above JUDGE_Y while sustaining hold" severity failure;

    wait until falling_edge(pixel_clk);
    pixel_x      <= to_unsigned(560, 12);
    pixel_y      <= to_unsigned(600, 11); -- anchored note head at JUDGE_Y
    active_video <= '1';
    wait until rising_edge(pixel_clk);
    wait for 1 ns;
    assert rgb_o = x"F4B672"
      report "Expected held note head anchored at JUDGE_Y" severity failure;

    wait until falling_edge(pixel_clk);
    pixel_x      <= to_unsigned(560, 12);
    pixel_y      <= to_unsigned(620, 11); -- below JUDGE_Y + NOTE_HALF_H must be lane bg (R=0D, B=2E, G=1A)
    active_video <= '1';
    wait until rising_edge(pixel_clk);
    wait for 1 ns;
    assert rgb_o = x"0D2E1A"
      report "Held note body must clamp at JUDGE_Y and not extend below receptor" severity failure;

    wait until falling_edge(pixel_clk);
    active_video <= '0';

    -- 8c. Advance to t = 430 ms (past start_ms + 120 ms): hold must NOT auto-miss.
    advance_ms(50);
    assert combo_o = to_unsigned(5, 16)
      report "Held note must not auto-miss past start_ms + MISS_TAIL_MS" severity failure;

    -- 8d. Advance to t = 450 ms and release lane 1 -> tail PERFECT: +300 + 5 = 1815, combo = 6.
    advance_ms(20);
    set_buttons("0000");
    assert score_o = to_unsigned(1815, 32) and combo_o = to_unsigned(6, 16) and max_combo_o = to_unsigned(6, 16)
      report "Hold tail release at 450 ms score/combo mismatch" severity failure;

    -- 9. Leave note 5 (t = 500 ms) unpressed; advancing to 625 ms must auto-miss and reset combo.
    advance_ms(175);
    wait until rising_edge(clk);
    wait for 1 ns;
    assert combo_o = to_unsigned(0, 16) and max_combo_o = to_unsigned(6, 16) and score_o = to_unsigned(1815, 32)
      report "Auto-miss of note 5 must reset combo while preserving score and max_combo" severity failure;
    assert game_state = STATE_PLAYING
      report "Core must stay in STATE_PLAYING while note 6 remains" severity failure;

    -- 10. Advance to t = 700 ms, hit note 6 hold head (700..950 ms), then release early at 750 ms -> J_MISS and finish song.
    advance_ms(75);
    set_buttons("0001"); -- head PERFECT: +300 + 0 = 2115, combo = 1
    assert score_o = to_unsigned(2115, 32) and combo_o = to_unsigned(1, 16) and max_combo_o = to_unsigned(6, 16)
      report "Note 6 hold head hit score/combo mismatch" severity failure;

    advance_ms(50); -- t = 750 ms (200 ms early!)
    set_buttons("0000");
    assert score_o = to_unsigned(2115, 32) and combo_o = to_unsigned(0, 16) and max_combo_o = to_unsigned(6, 16)
      report "Early release of note 6 must emit J_MISS and reset combo" severity failure;
    assert game_state = STATE_RESULTS
      report "Core must transition to STATE_RESULTS after all notes are completed/expired" severity failure;

    -- 11. Read back AXI4-Lite telemetry registers.
    axi_read(16#18#, rd_val);
    assert unsigned(rd_val) = to_unsigned(2115, 32)
      report "AXI SCORE readback mismatch" severity failure;

    axi_read(16#1C#, rd_val);
    assert rd_val = x"00060000"
      report "AXI COMBO_INFO readback mismatch (expected max_combo=6, combo=0)" severity failure;

    axi_read(16#08#, rd_val);
    time_lo := unsigned(rd_val);
    axi_read(16#0C#, rd_val);
    time_hi := unsigned(rd_val);
    assert time_hi = 0 and time_lo >= to_unsigned(750_000, 32)
      report "AXI SONG_TIME_LO/HI readback mismatch" severity failure;

    axi_read(16#14#, rd_val);
    assert rd_val = x"00001234"
      report "AXI AUDIO_LEVEL readback mismatch" severity failure;

    -- 12. Verify HW_INPUTS switch/button readback + W1C press latch & HDMI menu overlay.
    wait until falling_edge(clk);
    sw_i <= "1010";
    for i in 1 to 8 loop
      wait until rising_edge(clk);
    end loop;
    axi_read(16#2C#, rd_val);
    assert rd_val(7 downto 4) = "1010"
      report "HW_INPUTS switch readback mismatch (expected 1010)" severity failure;
    assert rd_val(11 downto 8) /= "0000"
      report "HW_INPUTS button press latch should have recorded earlier presses" severity failure;
    axi_write(16#2C#, x"00000F00"); -- W1C clear all button latches
    axi_read(16#2C#, rd_val);
    assert rd_val(11 downto 8) = "0000"
      report "HW_INPUTS W1C did not clear button press latches" severity failure;

    -- Write MENU_TITLE = "TEST" (LE: 'T'=54,'E'=45,'S'=53,'T'=54), MENU_CTRL = UI_MODE_MENU (1)
    axi_write(16#40#, x"54534554");
    axi_write(16#34#, x"00000123"); -- 01:23
    axi_write(16#30#, x"00000411"); -- count=4, sel=1, ui_mode=MENU(1)
    sync_video_snapshot;
    wait until falling_edge(pixel_clk);
    pixel_x      <= to_unsigned(128, 12); -- Row 2 Title char 0 ('T'), col 0, row 0 -> lit white (0xF8FCFA in RBG)
    pixel_y      <= to_unsigned(280, 11);
    active_video <= '1';
    wait until rising_edge(pixel_clk);
    wait for 1 ns;
    assert rgb_o = x"F8FCFA"
      report "Menu overlay Title char 'T' top-left pixel must be lit white" severity failure;
    wait until falling_edge(pixel_clk);
    active_video <= '0';

    -- Return to gameplay UI mode and switch to Song 2 (verify clean reset & zero stale notes).
    axi_write(16#30#, x"00000000"); -- UI_MODE_GAMEPLAY
    axi_write(16#00#, to_unsigned(16#0C#, 32)); -- STOP | LOAD_BEGIN
    write_bsyn_note(0, 100, 100, 0, 0, 0);      -- lane 0 tap (played by USB KBD)
    write_bsyn_note(1, 100, 100, 2, 0, 1);      -- lane 2 tap (played by physical BTN2 simultaneously)
    write_bsyn_note(2, 200, 350, 3, 1, 2);      -- lane 3 hold (played by USB KBD)
    axi_write(16#10#, to_unsigned(3, 32));      -- CHART_COUNT = 3
    axi_write(16#00#, to_unsigned(16#10#, 32)); -- LOAD_COMMIT
    wait until rising_edge(clk);
    wait for 1 ns;
    assert score_o = 0 and combo_o = 0 and max_combo_o = 0 and song_time_ms_o = 0
      report "Song 2 reload must reset score, combo, max_combo, and song_time_ms" severity failure;
    assert game_state = STATE_READY
      report "Core must enter STATE_READY after Song 2 LOAD_COMMIT" severity failure;

    -- Start Song 2 and test mixed USB keyboard (lane 0) + physical button (lane 2) simultaneous chord.
    axi_write(16#00#, to_unsigned(16#01#, 32)); -- START
    advance_ms(100);
    -- Press physical BTN2 (takes 4 clocks to debounce) and set KBD_LANES lane 0 + connected bit.
    wait until falling_edge(clk);
    button_i <= "0100";
    axi_write(16#28#, x"00000011"); -- kbd_connected=1, lane 0 = 1
    for i in 1 to 8 loop
      wait until rising_edge(clk);
    end loop;
    wait for 1 ns;
    assert score_o = to_unsigned(601, 32) and combo_o = to_unsigned(2, 16)
      report "Mixed USB keyboard + physical button chord failed" severity failure;

    -- Release both and test USB keyboard hold note on lane 3 (t = 200..350 ms).
    wait until falling_edge(clk);
    button_i <= "0000";
    axi_write(16#28#, x"00000010"); -- kbd_connected=1, lanes=0000
    for i in 1 to 8 loop
      wait until rising_edge(clk);
    end loop;

    advance_ms(100); -- t = 200 ms
    axi_write(16#28#, x"00000018"); -- kbd lane 3 = 1 (press hold head)
    for i in 1 to 4 loop
      wait until rising_edge(clk);
    end loop;
    wait for 1 ns;
    -- Head PERFECT: 601 + (300 + 2) = 903, combo 3
    assert score_o = to_unsigned(903, 32) and combo_o = to_unsigned(3, 16)
      report "USB keyboard hold head hit failed" severity failure;

    advance_ms(150); -- t = 350 ms
    axi_write(16#28#, x"00000010"); -- kbd lane 3 = 0 (release hold tail)
    for i in 1 to 4 loop
      wait until rising_edge(clk);
    end loop;
    wait for 1 ns;
    -- Tail PERFECT: 903 + (300 + 3) = 1206, combo 4, song finishes -> STATE_RESULTS
    assert score_o = to_unsigned(1206, 32) and combo_o = to_unsigned(4, 16) and game_state = STATE_RESULTS
      report "USB keyboard hold tail release / Song 2 completion failed" severity failure;

    report "PASS: beat_sync_core end-to-end AXI load, BRAM scheduling, chords, hold sustain/release/early-drop, USB keyboard, switches, menu overlay, and song reload" severity note;
    stop;
    wait;
  end process;
end architecture;
