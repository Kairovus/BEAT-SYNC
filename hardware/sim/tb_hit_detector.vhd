library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;
use work.beat_sync_pkg.all;

entity tb_hit_detector is
end entity;

architecture sim of tb_hit_detector is
  function pack_times(
    t0 : unsigned(31 downto 0);
    t1 : unsigned(31 downto 0);
    t2 : unsigned(31 downto 0);
    t3 : unsigned(31 downto 0)
  ) return unsigned is
  begin
    return t3 & t2 & t1 & t0;
  end function;

  signal song_time_ms   : unsigned(31 downto 0) := (others => '0');
  signal note_valid     : std_logic_vector(3 downto 0) := (others => '0');
  signal note_time_ms   : unsigned(127 downto 0) := (others => '0');
  signal note_end_ms    : unsigned(127 downto 0) := (others => '0');
  signal holding        : std_logic_vector(3 downto 0) := (others => '0');
  signal press          : std_logic_vector(3 downto 0) := (others => '0');
  signal btn_release    : std_logic_vector(3 downto 0) := (others => '0');
  signal lane_judgments : lane_judgments_t;
  signal lane_valid     : std_logic_vector(3 downto 0);
  signal any_valid      : std_logic;
begin
  dut : entity work.hit_detector
    generic map (
      PERFECT_WINDOW_MS => 25,
      GREAT_WINDOW_MS   => 50,
      GOOD_WINDOW_MS    => 100,
      MISS_WINDOW_MS    => 150
    )
    port map (
      song_time_ms_i   => song_time_ms,
      note_valid_i     => note_valid,
      note_time_ms_i   => note_time_ms,
      note_end_ms_i    => note_end_ms,
      holding_i        => holding,
      press_i          => press,
      release_i        => btn_release,
      lane_judgments_o => lane_judgments,
      lane_valid_o     => lane_valid,
      any_valid_o      => any_valid
    );

  verify : process
  begin
    -- 1. Idle / no presses.
    song_time_ms <= to_unsigned(1000, 32);
    note_valid   <= "1111";
    note_time_ms <= pack_times(
      to_unsigned(1000, 32), to_unsigned(1000, 32),
      to_unsigned(1000, 32), to_unsigned(1000, 32)
    );
    press <= "0000";
    wait for 10 ns;
    assert lane_valid = "0000" and any_valid = '0'
      report "Idle state must emit no hit events" severity failure;

    -- 2. Press on empty lanes must emit nothing.
    note_valid <= "0000";
    press      <= "1111";
    wait for 10 ns;
    assert lane_valid = "0000" and any_valid = '0'
      report "Pressing empty lanes must not emit judgments" severity failure;

    -- 3. Single-lane exact window boundaries (early and late).
    note_valid <= "0001";
    press      <= "0001";
    note_time_ms <= pack_times(
      to_unsigned(1000, 32), to_unsigned(0, 32),
      to_unsigned(0, 32), to_unsigned(0, 32)
    );

    -- Early Perfect boundary (diff = 25)
    song_time_ms <= to_unsigned(975, 32);
    wait for 10 ns;
    assert lane_valid = "0001" and lane_judgments(0) = J_PERFECT and any_valid = '1'
      report "Expected J_PERFECT at -25 ms boundary" severity failure;

    -- Late Great boundary (diff = 50)
    song_time_ms <= to_unsigned(1050, 32);
    wait for 10 ns;
    assert lane_valid = "0001" and lane_judgments(0) = J_GREAT
      report "Expected J_GREAT at +50 ms boundary" severity failure;

    -- Early Good boundary (diff = 100)
    song_time_ms <= to_unsigned(900, 32);
    wait for 10 ns;
    assert lane_valid = "0001" and lane_judgments(0) = J_GOOD
      report "Expected J_GOOD at -100 ms boundary" severity failure;

    -- Late Miss boundary (diff = 150)
    song_time_ms <= to_unsigned(1150, 32);
    wait for 10 ns;
    assert lane_valid = "0001" and lane_judgments(0) = J_MISS
      report "Expected J_MISS at +150 ms boundary" severity failure;

    -- Outside miss window (diff = 151) -> ignored ghost tap
    song_time_ms <= to_unsigned(849, 32);
    wait for 10 ns;
    assert lane_valid = "0000" and lane_judgments(0) = J_NONE and any_valid = '0'
      report "Press outside MISS_WINDOW_MS must be ignored" severity failure;

    -- 4. Simultaneous 2-lane chord (lanes 0 and 2).
    song_time_ms <= to_unsigned(2000, 32);
    note_valid   <= "0101";
    note_time_ms <= pack_times(
      to_unsigned(2010, 32), to_unsigned(0, 32),
      to_unsigned(1960, 32), to_unsigned(0, 32)
    );
    press <= "0101";
    wait for 10 ns;
    assert lane_valid = "0101" and any_valid = '1'
      report "2-lane chord must emit both lane valid bits" severity failure;
    assert lane_judgments(0) = J_PERFECT and lane_judgments(2) = J_GREAT
      report "2-lane chord judgments incorrect" severity failure;
    assert lane_judgments(1) = J_NONE and lane_judgments(3) = J_NONE
      report "Unpressed lanes must remain J_NONE" severity failure;

    -- 5. Simultaneous 4-lane chord with distinct judgments across all 4 lanes.
    song_time_ms <= to_unsigned(5000, 32);
    note_valid   <= "1111";
    note_time_ms <= pack_times(
      to_unsigned(5005, 32),  -- diff 5   -> PERFECT
      to_unsigned(4960, 32),  -- diff 40  -> GREAT
      to_unsigned(5085, 32),  -- diff 85  -> GOOD
      to_unsigned(4860, 32)   -- diff 140 -> MISS
    );
    press <= "1111";
    wait for 10 ns;
    assert lane_valid = "1111" and any_valid = '1'
      report "4-lane chord must emit all 4 lane valid bits" severity failure;
    assert lane_judgments(0) = J_PERFECT and
           lane_judgments(1) = J_GREAT and
           lane_judgments(2) = J_GOOD and
           lane_judgments(3) = J_MISS
      report "4-lane chord judgments mismatch" severity failure;

    -- 6. 4-lane press where lane 1 note is far away (> 150 ms) must still score the other 3.
    note_time_ms <= pack_times(
      to_unsigned(5000, 32),  -- PERFECT
      to_unsigned(5500, 32),  -- diff 500 -> ignored
      to_unsigned(5030, 32),  -- GREAT
      to_unsigned(4920, 32)   -- GOOD
    );
    wait for 10 ns;
    assert lane_valid = "1101" and any_valid = '1'
      report "Expected 3 valid hits and 1 ignored distant lane" severity failure;
    assert lane_judgments(0) = J_PERFECT and
           lane_judgments(1) = J_NONE and
           lane_judgments(2) = J_GREAT and
           lane_judgments(3) = J_GOOD
      report "Partial chord judgments mismatch" severity failure;

    -- 7. Unsigned 32-bit timestamp above 2^31 (no signed integer overflow).
    song_time_ms <= x"800003E8";  -- 2147484648 ms
    note_valid   <= "1001";
    note_time_ms <= pack_times(
      x"800003D8",  -- diff 16 -> PERFECT
      x"00000000",
      x"00000000",
      x"80000438"   -- diff 80 -> GOOD
    );
    press <= "1001";
    wait for 10 ns;
    assert lane_valid = "1001" and
           lane_judgments(0) = J_PERFECT and
           lane_judgments(3) = J_GOOD
      report "High unsigned 32-bit timestamp judgment failed" severity failure;

    -- 8. Hold-note tail release boundaries (lane 1 actively held, end_ms = 3000).
    note_valid   <= "0010";
    holding      <= "0010";
    note_time_ms <= pack_times(
      to_unsigned(0, 32), to_unsigned(2500, 32),
      to_unsigned(0, 32), to_unsigned(0, 32)
    );
    note_end_ms  <= pack_times(
      to_unsigned(0, 32), to_unsigned(3000, 32),
      to_unsigned(0, 32), to_unsigned(0, 32)
    );
    press       <= "0010";
    btn_release <= "0000";
    song_time_ms <= to_unsigned(3000, 32);
    wait for 10 ns;
    assert lane_valid = "0000" and any_valid = '0'
      report "Press pulse while holding must not trigger a tail release judgment" severity failure;

    press       <= "0000";
    btn_release <= "0010";

    -- Early Perfect release boundary (-25 ms)
    song_time_ms <= to_unsigned(2975, 32);
    wait for 10 ns;
    assert lane_valid = "0010" and lane_judgments(1) = J_PERFECT and any_valid = '1'
      report "Expected hold release J_PERFECT at -25 ms boundary" severity failure;

    -- Late Great release boundary (+50 ms)
    song_time_ms <= to_unsigned(3050, 32);
    wait for 10 ns;
    assert lane_valid = "0010" and lane_judgments(1) = J_GREAT
      report "Expected hold release J_GREAT at +50 ms boundary" severity failure;

    -- Early Good release boundary (-100 ms)
    song_time_ms <= to_unsigned(2900, 32);
    wait for 10 ns;
    assert lane_valid = "0010" and lane_judgments(1) = J_GOOD
      report "Expected hold release J_GOOD at -100 ms boundary" severity failure;

    -- Early Miss release (-101 ms) and way-early drop (-450 ms) must both emit J_MISS
    song_time_ms <= to_unsigned(2899, 32);
    wait for 10 ns;
    assert lane_valid = "0010" and lane_judgments(1) = J_MISS
      report "Expected hold release J_MISS at -101 ms" severity failure;

    song_time_ms <= to_unsigned(2550, 32);
    wait for 10 ns;
    assert lane_valid = "0010" and lane_judgments(1) = J_MISS
      report "Way-early hold release must emit J_MISS rather than being ignored" severity failure;

    -- Late Miss release (+110 ms)
    song_time_ms <= to_unsigned(3110, 32);
    wait for 10 ns;
    assert lane_valid = "0010" and lane_judgments(1) = J_MISS
      report "Late hold release outside GOOD_WINDOW_MS must emit J_MISS" severity failure;

    -- 9. Simultaneous hold release (lane 1) + tap press (lane 2) on the same clock.
    note_valid   <= "0110";
    holding      <= "0010";
    note_time_ms <= pack_times(
      to_unsigned(0, 32), to_unsigned(2500, 32),
      to_unsigned(3010, 32), to_unsigned(0, 32)
    );
    note_end_ms  <= pack_times(
      to_unsigned(0, 32), to_unsigned(3000, 32),
      to_unsigned(3010, 32), to_unsigned(0, 32)
    );
    song_time_ms <= to_unsigned(3000, 32);
    press        <= "0100";
    btn_release  <= "0010";
    wait for 10 ns;
    assert lane_valid = "0110" and
           lane_judgments(1) = J_PERFECT and
           lane_judgments(2) = J_PERFECT
      report "Simultaneous hold release + tap press chord failed" severity failure;

    report "PASS: hit_detector single-lane boundaries, 2/3/4-lane chords, hold releases, and high timestamps" severity note;
    stop;
    wait;
  end process;
end architecture;
