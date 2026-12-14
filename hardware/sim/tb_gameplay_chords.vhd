library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;
use work.beat_sync_pkg.all;

entity tb_gameplay_chords is
end entity;

architecture sim of tb_gameplay_chords is
  signal clk : std_logic := '0';
  signal rst : std_logic := '1';

  -- song_clock signals
  signal clk_start        : std_logic := '0';
  signal clk_pause        : std_logic := '0';
  signal clk_stop         : std_logic := '0';
  signal sample_tick      : std_logic := '0';
  signal clock_running    : std_logic;
  signal sample_count     : unsigned(63 downto 0);
  signal clock_time_us    : unsigned(63 downto 0);
  signal clock_time_ms    : unsigned(31 downto 0);

  -- note_controller + hit_detector + score_controller integration signals
  signal sim_song_time_ms : unsigned(31 downto 0) := (others => '0');
  signal chart_valid      : std_logic := '0';
  signal chart_start_ms   : unsigned(31 downto 0) := (others => '0');
  signal chart_end_ms     : unsigned(31 downto 0) := (others => '0');
  signal chart_lane       : unsigned(1 downto 0) := (others => '0');
  signal chart_kind       : std_logic := '0';
  signal chart_ready      : std_logic;

  signal press            : std_logic_vector(3 downto 0) := (others => '0');
  signal btn_release      : std_logic_vector(3 downto 0) := (others => '0');
  signal active_valid     : std_logic_vector(3 downto 0);
  signal active_start_ms  : unsigned(127 downto 0);
  signal active_end_ms    : unsigned(127 downto 0);
  signal active_hold      : std_logic_vector(3 downto 0);
  signal active_holding   : std_logic_vector(3 downto 0);
  signal miss_valid       : std_logic_vector(3 downto 0);

  signal lane_judgments   : lane_judgments_t;
  signal lane_valid       : std_logic_vector(3 downto 0);
  signal hit_miss         : std_logic_vector(3 downto 0);
  signal any_valid        : std_logic;

  signal score            : unsigned(31 downto 0);
  signal combo            : unsigned(15 downto 0);
  signal max_combo        : unsigned(15 downto 0);
begin
  clk <= not clk after 5 ns;

  u_clock : entity work.song_clock
    generic map (
      SAMPLE_RATE_HZ => 48_000
    )
    port map (
      clk_i             => clk,
      rst_i             => rst,
      start_i           => clk_start,
      pause_i           => clk_pause,
      stop_i            => clk_stop,
      audio_sample_tick => sample_tick,
      running_o         => clock_running,
      sample_count_o    => sample_count,
      time_us_o         => clock_time_us,
      time_ms_o         => clock_time_ms
    );

  u_notes : entity work.note_controller
    generic map (
      MISS_TAIL_MS => 120
    )
    port map (
      clk_i                 => clk,
      rst_i                 => rst,
      song_time_ms_i        => sim_song_time_ms,
      chart_note_valid_i    => chart_valid,
      chart_note_start_ms_i => chart_start_ms,
      chart_note_end_ms_i   => chart_end_ms,
      chart_note_lane_i     => chart_lane,
      chart_note_kind_i     => chart_kind,
      chart_note_ready_o    => chart_ready,
      hit_valid_i           => lane_valid,
      hit_miss_i            => hit_miss,
      miss_valid_o          => miss_valid,
      active_valid_o        => active_valid,
      active_start_ms_o     => active_start_ms,
      active_end_ms_o       => active_end_ms,
      active_hold_o         => active_hold,
      active_holding_o      => active_holding
    );

  u_hit : entity work.hit_detector
    generic map (
      PERFECT_WINDOW_MS => 25,
      GREAT_WINDOW_MS   => 50,
      GOOD_WINDOW_MS    => 100,
      MISS_WINDOW_MS    => 150
    )
    port map (
      song_time_ms_i   => sim_song_time_ms,
      note_valid_i     => active_valid,
      note_time_ms_i   => active_start_ms,
      note_end_ms_i    => active_end_ms,
      holding_i        => active_holding,
      press_i          => press,
      release_i        => btn_release,
      lane_judgments_o => lane_judgments,
      lane_valid_o     => lane_valid,
      any_valid_o      => any_valid
    );

  process (all)
  begin
    for lane in 0 to NUM_LANES - 1 loop
      if lane_judgments(lane) = J_MISS then
        hit_miss(lane) <= '1';
      else
        hit_miss(lane) <= '0';
      end if;
    end loop;
  end process;

  u_score : entity work.score_controller
    port map (
      clk_i            => clk,
      rst_i            => rst,
      lane_judgments_i => lane_judgments,
      lane_valid_i     => lane_valid,
      score_o          => score,
      combo_o          => combo,
      max_combo_o      => max_combo
    );

  verify : process
    procedure load_note(
      lane_idx : natural;
      t_start  : natural;
      t_end    : natural;
      is_hold  : std_logic := '0'
    ) is
    begin
      wait until falling_edge(clk);
      chart_lane     <= to_unsigned(lane_idx, 2);
      chart_start_ms <= to_unsigned(t_start, 32);
      chart_end_ms   <= to_unsigned(t_end, 32);
      chart_kind     <= is_hold;
      chart_valid    <= '1';
      wait for 1 ns;
      assert chart_ready = '1'
        report "Expected chart_ready='1' before loading empty lane" severity failure;
      wait until rising_edge(clk);
      wait for 1 ns;
      assert active_valid(lane_idx) = '1'
        report "Expected lane to become active after load_note" severity failure;
      wait until falling_edge(clk);
      chart_valid <= '0';
    end procedure;

    procedure pulse_press(mask : std_logic_vector(3 downto 0)) is
    begin
      wait until falling_edge(clk);
      press <= mask;
      wait until rising_edge(clk);
      wait for 1 ns;
      wait until falling_edge(clk);
      press <= "0000";
    end procedure;

    procedure pulse_release(mask : std_logic_vector(3 downto 0)) is
    begin
      wait until falling_edge(clk);
      btn_release <= mask;
      wait until rising_edge(clk);
      wait for 1 ns;
      wait until falling_edge(clk);
      btn_release <= "0000";
    end procedure;
  begin
    -- Release reset.
    for i in 1 to 3 loop
      wait until rising_edge(clk);
    end loop;
    wait until falling_edge(clk);
    rst <= '0';

    -- Part 1: Verify song_clock exact us/ms accumulation, pause, resume, and stop.
    wait until falling_edge(clk);
    clk_start <= '1';
    wait until rising_edge(clk);
    wait until falling_edge(clk);
    clk_start <= '0';
    assert clock_running = '1' report "song_clock did not start" severity failure;

    -- 4,800 samples at 48 kHz = exactly 100,000 us = 100 ms.
    sample_tick <= '1';
    for i in 1 to 4800 loop
      wait until rising_edge(clk);
    end loop;
    sample_tick <= '0';
    wait for 1 ns;
    assert sample_count = to_unsigned(4800, 64)
      report "song_clock sample_count mismatch" severity failure;
    assert clock_time_us = to_unsigned(100_000, 64)
      report "song_clock time_us mismatch after 4800 ticks" severity failure;
    assert clock_time_ms = to_unsigned(100, 32)
      report "song_clock time_ms mismatch after 4800 ticks" severity failure;

    -- Pause and confirm ticks do not advance time.
    wait until falling_edge(clk);
    clk_pause <= '1';
    wait until rising_edge(clk);
    wait until falling_edge(clk);
    clk_pause <= '0';
    sample_tick <= '1';
    for i in 1 to 100 loop
      wait until rising_edge(clk);
    end loop;
    sample_tick <= '0';
    wait for 1 ns;
    assert clock_time_us = to_unsigned(100_000, 64) and clock_time_ms = to_unsigned(100, 32)
      report "song_clock advanced while paused" severity failure;

    -- Resume for another 4,800 ticks -> exactly 200,000 us = 200 ms.
    wait until falling_edge(clk);
    clk_start <= '1';
    wait until rising_edge(clk);
    wait until falling_edge(clk);
    clk_start <= '0';
    sample_tick <= '1';
    for i in 1 to 4800 loop
      wait until rising_edge(clk);
    end loop;
    sample_tick <= '0';
    wait for 1 ns;
    assert clock_time_us = to_unsigned(200_000, 64) and clock_time_ms = to_unsigned(200, 32)
      report "song_clock resume accumulation mismatch" severity failure;

    -- Stop resets counters to zero.
    wait until falling_edge(clk);
    clk_stop <= '1';
    wait until rising_edge(clk);
    wait for 1 ns;
    clk_stop <= '0';
    assert clock_running = '0' and clock_time_us = 0 and clock_time_ms = 0 and sample_count = 0
      report "song_clock stop did not reset state" severity failure;

    -- Part 2: Simultaneous 2-lane chord hits, clears both lanes, and scores both notes.
    sim_song_time_ms <= to_unsigned(1000, 32);
    load_note(0, 1000, 1000);
    load_note(3, 1000, 1000);
    wait for 1 ns;
    assert active_valid = "1001" report "Expected lanes 0 and 3 active" severity failure;

    pulse_press("1001");
    wait for 1 ns;
    -- Lane 0 Perfect: +300 + 0 = 300 (combo 1); Lane 3 Perfect: +300 + 1 = 601 (combo 2).
    assert active_valid = "0000"
      report "2-lane chord must clear both active notes on the same clock" severity failure;
    assert miss_valid = "0000"
      report "Hit chord must not pulse miss_valid" severity failure;
    assert score = to_unsigned(601, 32) and combo = to_unsigned(2, 16) and max_combo = to_unsigned(2, 16)
      report "2-lane chord score/combo mismatch" severity failure;

    -- Part 3: Simultaneous 4-lane chord with mixed hit grades.
    sim_song_time_ms <= to_unsigned(2010, 32);
    load_note(0, 2000, 2000); -- diff 10 -> PERFECT (+300 + 2 = 903, combo 3)
    load_note(1, 1970, 1970); -- diff 40 -> GREAT   (+200 + 3 = 1106, combo 4)
    load_note(2, 1930, 1930); -- diff 80 -> GOOD    (+100 + 4 = 1210, combo 5)
    load_note(3, 2000, 2000); -- diff 10 -> PERFECT (+300 + 5 = 1515, combo 6)
    wait for 1 ns;
    assert active_valid = "1111" report "Expected all 4 lanes active" severity failure;

    pulse_press("1111");
    wait for 1 ns;
    assert active_valid = "0000"
      report "4-lane chord must clear all 4 active notes on the same clock" severity failure;
    assert score = to_unsigned(1515, 32) and combo = to_unsigned(6, 16) and max_combo = to_unsigned(6, 16)
      report "4-lane chord score/combo mismatch" severity failure;

    -- Part 4: Mixed hit + miss chord in deterministic lane order 0..3.
    sim_song_time_ms <= to_unsigned(3000, 32);
    load_note(0, 3000, 3000); -- diff 0   -> PERFECT (+300 + 6 = 1821, combo 7, max_combo 7)
    load_note(2, 3130, 3130); -- diff 130 -> MISS    (combo -> 0, max_combo stays 7)
    pulse_press("0101");
    wait for 1 ns;
    assert active_valid = "0000"
      report "Mixed chord must clear both lanes" severity failure;
    assert score = to_unsigned(1821, 32) and combo = to_unsigned(0, 16) and max_combo = to_unsigned(7, 16)
      report "Mixed hit+miss chord score/combo mismatch" severity failure;

    -- Part 5: Unpressed note past MISS_TAIL_MS emits a single-cycle miss pulse.
    sim_song_time_ms <= to_unsigned(4000, 32);
    load_note(1, 4000, 4000);
    wait until falling_edge(clk);
    sim_song_time_ms <= to_unsigned(4121, 32);
    wait until rising_edge(clk);
    wait for 1 ns;
    assert active_valid = "0000" and miss_valid = "0010"
      report "Expired note must clear active_valid and pulse miss_valid once" severity failure;

    wait until rising_edge(clk);
    wait for 1 ns;
    assert miss_valid = "0000"
      report "miss_valid must only stay high for one clock cycle" severity failure;

    -- Part 6: Hold note press -> sustain past start_ms+MISS_TAIL_MS -> timely release.
    sim_song_time_ms <= to_unsigned(5000, 32);
    load_note(0, 5000, 5400, '1');
    pulse_press("0001");
    wait for 1 ns;
    -- Head PERFECT: +300 + 0 = 2121, combo 1; note stays active and holding.
    assert active_valid = "0001" and active_holding = "0001"
      report "Hold head hit must keep note active in holding state" severity failure;
    assert score = to_unsigned(2121, 32) and combo = to_unsigned(1, 16)
      report "Hold head hit score/combo mismatch" severity failure;

    -- Advance past start_ms + 120 ms while still holding: must NOT auto-miss.
    wait until falling_edge(clk);
    sim_song_time_ms <= to_unsigned(5200, 32);
    wait until rising_edge(clk);
    wait for 1 ns;
    assert active_valid = "0001" and active_holding = "0001" and miss_valid = "0000"
      report "Actively held note must not expire based on start_ms" severity failure;

    -- Release right at end_ms = 5400 ms -> tail PERFECT: +300 + 1 = 2422, combo 2.
    wait until falling_edge(clk);
    sim_song_time_ms <= to_unsigned(5400, 32);
    pulse_release("0001");
    wait for 1 ns;
    assert active_valid = "0000" and active_holding = "0000" and miss_valid = "0000"
      report "Hold tail release must pop note and clear holding state" severity failure;
    assert score = to_unsigned(2422, 32) and combo = to_unsigned(2, 16)
      report "Hold tail release score/combo mismatch" severity failure;

    -- Part 7: Hold note released too early drops hold as J_MISS and resets combo.
    sim_song_time_ms <= to_unsigned(6000, 32);
    load_note(2, 6000, 6500, '1');
    pulse_press("0100");
    wait for 1 ns;
    -- Head PERFECT: +300 + 2 = 2724, combo 3.
    assert active_valid = "0100" and active_holding = "0100" and combo = to_unsigned(3, 16)
      report "Second hold head hit failed" severity failure;

    wait until falling_edge(clk);
    sim_song_time_ms <= to_unsigned(6100, 32); -- 400 ms early
    pulse_release("0100");
    wait for 1 ns;
    assert active_valid = "0000" and active_holding = "0000"
      report "Early hold release must pop note and clear holding state" severity failure;
    assert score = to_unsigned(2724, 32) and combo = to_unsigned(0, 16)
      report "Early hold release must reset combo without adding points" severity failure;

    -- Part 8: Hold note never released past end_ms + MISS_TAIL_MS auto-misses once.
    sim_song_time_ms <= to_unsigned(7000, 32);
    load_note(3, 7000, 7300, '1');
    pulse_press("1000");
    wait for 1 ns;
    assert active_valid = "1000" and active_holding = "1000" and combo = to_unsigned(1, 16)
      report "Third hold head hit failed" severity failure;

    wait until falling_edge(clk);
    sim_song_time_ms <= to_unsigned(7421, 32); -- > 7300 + 120
    wait until rising_edge(clk);
    wait for 1 ns;
    assert active_valid = "0000" and active_holding = "0000" and miss_valid = "1000"
      report "Over-held note past end_ms+MISS_TAIL_MS must auto-miss and pop" severity failure;

    wait until rising_edge(clk);
    wait for 1 ns;
    assert miss_valid = "0000"
      report "Over-hold miss_valid must be a single-cycle pulse" severity failure;

    -- Part 9: Hold head MISS (pressed 130 ms early) pops immediately without holding.
    sim_song_time_ms <= to_unsigned(7870, 32);
    load_note(1, 8000, 8500, '1');
    pulse_press("0010");
    wait for 1 ns;
    assert active_valid = "0000" and active_holding = "0000" and combo = to_unsigned(0, 16)
      report "Hold head J_MISS must pop note immediately instead of entering holding state" severity failure;

    report "PASS: gameplay_chords song_clock, simultaneous chord clearing/scoring, hold sustain/release, and miss expiry" severity note;
    stop;
    wait;
  end process;
end architecture;
