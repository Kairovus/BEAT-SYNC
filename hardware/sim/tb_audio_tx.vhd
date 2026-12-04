library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;
use work.beat_sync_pkg.all;

entity tb_audio_tx is
end entity;

architecture sim of tb_audio_tx is
  constant CLK_PERIOD : time := 20 ns; -- 50 MHz

  signal clk_i            : std_logic := '0';
  signal rst_i            : std_logic := '1';
  signal play_enable_i    : std_logic := '1';
  signal judgment_valid_i : std_logic := '0';
  signal judgment_code_i  : std_logic_vector(2 downto 0) := "000";
  signal pcm_fifo_wr_en_i : std_logic := '0';
  signal pcm_fifo_wdata_i : std_logic_vector(31 downto 0) := (others => '0');
  signal pcm_fifo_clear_i : std_logic := '0';
  signal pcm_fifo_status_o: std_logic_vector(31 downto 0);
  signal pcm_ext_valid_i  : std_logic := '0';
  signal pcm_ext_left_i   : signed(15 downto 0) := (others => '0');
  signal pcm_ext_right_i  : signed(15 downto 0) := (others => '0');
  signal sample_tick_o    : std_logic;
  signal init_done_o      : std_logic;
  signal init_err_o       : std_logic;
  signal ac_mclk_o        : std_logic;
  signal ac_bclk_o        : std_logic;
  signal ac_pblrc_o       : std_logic;
  signal ac_pbdat_o       : std_logic;
  signal ac_muten_o       : std_logic;
  signal ac_scl_io        : std_logic;
  signal ac_sda_io        : std_logic;

  signal sda_slave_drv    : std_logic := '1';
  signal tx_count         : natural := 0;

  type u16_arr_t is array (0 to 10) of std_logic_vector(15 downto 0);
  signal cap_words        : u16_arr_t := (others => (others => '0'));
begin
  clk_i <= not clk_i after CLK_PERIOD / 2;

  -- Weak pull-ups on open-drain I2C bus
  ac_scl_io <= 'H';
  ac_sda_io <= '0' when sda_slave_drv = '0' else 'H';

  dut : entity work.audio_codec_tx
    generic map (
      CLK_HZ          => 50_000_000,
      I2C_HZ          => 250_000,
      STARTUP_WAIT_MS => 0,
      VMID_WAIT_MS    => 1
    )
    port map (
      clk_i             => clk_i,
      rst_i             => rst_i,
      play_enable_i     => play_enable_i,
      judgment_valid_i  => judgment_valid_i,
      judgment_code_i   => judgment_code_i,
      pcm_fifo_wr_en_i  => pcm_fifo_wr_en_i,
      pcm_fifo_wdata_i  => pcm_fifo_wdata_i,
      pcm_fifo_clear_i  => pcm_fifo_clear_i,
      pcm_fifo_status_o => pcm_fifo_status_o,
      pcm_ext_valid_i   => pcm_ext_valid_i,
      pcm_ext_left_i    => pcm_ext_left_i,
      pcm_ext_right_i   => pcm_ext_right_i,
      sample_tick_o     => sample_tick_o,
      init_done_o       => init_done_o,
      init_err_o        => init_err_o,
      ac_mclk_o         => ac_mclk_o,
      ac_bclk_o         => ac_bclk_o,
      ac_pblrc_o        => ac_pblrc_o,
      ac_pbdat_o        => ac_pbdat_o,
      ac_muten_o        => ac_muten_o,
      ac_scl_io         => ac_scl_io,
      ac_sda_io         => ac_sda_io
    );

  -- Minimal I2C slave responder (0x1A write) that ACKs every byte and records 16-bit reg+data
  i2c_slave : process
    variable bit_cnt   : natural range 0 to 8 := 0;
    variable byte_num  : natural range 0 to 2 := 0;
    variable rx_byte   : std_logic_vector(7 downto 0) := (others => '0');
    variable word16    : std_logic_vector(15 downto 0) := (others => '0');
    variable in_frame  : boolean := false;
  begin
    wait until falling_edge(ac_sda_io) and (to_X01(ac_scl_io) = '1');
    in_frame := true;
    byte_num := 0;
    bit_cnt  := 0;
    while in_frame loop
      wait until rising_edge(ac_scl_io) or (rising_edge(ac_sda_io) and to_X01(ac_scl_io) = '1');
      if rising_edge(ac_sda_io) and to_X01(ac_scl_io) = '1' then
        in_frame := false;
      elsif bit_cnt < 8 then
        rx_byte(7 - bit_cnt) := to_X01(ac_sda_io);
        bit_cnt := bit_cnt + 1;
        if bit_cnt = 8 then
          wait until falling_edge(ac_scl_io);
          if byte_num = 0 then
            assert rx_byte = x"34"
              report "Unexpected I2C slave address byte" severity failure;
            sda_slave_drv <= '0';
          elsif byte_num = 1 then
            word16(15 downto 8) := rx_byte;
            sda_slave_drv <= '0';
          else
            word16(7 downto 0) := rx_byte;
            cap_words(tx_count) <= word16;
            tx_count <= tx_count + 1;
            sda_slave_drv <= '0';
          end if;
          wait until falling_edge(ac_scl_io);
          sda_slave_drv <= '1';
          bit_cnt := 0;
          if byte_num < 2 then
            byte_num := byte_num + 1;
          end if;
        end if;
      end if;
    end loop;
  end process;

  stim : process
    variable rx_l : std_logic_vector(15 downto 0);
    variable rx_r : std_logic_vector(15 downto 0);
    variable seen_nonzero : boolean := false;
  begin
    wait for 200 ns;
    rst_i <= '0';

    -- 1. Wait for SSM2603 I2C initialization to complete
    wait until init_done_o = '1' for 5 ms;
    assert init_done_o = '1' report "I2C init did not complete" severity failure;
    assert init_err_o = '0' report "I2C init reported NACK error" severity failure;
    assert tx_count = 11 report "Expected 11 I2C register writes" severity failure;
    assert cap_words(0)  = x"1E00" report "R15 reset mismatch" severity failure;
    assert cap_words(1)  = x"0C77" report "R6 powerup mismatch" severity failure;
    assert cap_words(6)  = x"0E02" report "R7 I2S format mismatch" severity failure;
    assert cap_words(8)  = x"1201" report "R9 active mismatch" severity failure;
    assert cap_words(9)  = x"0C67" report "R6 OUT enable mismatch" severity failure;
    assert ac_muten_o    = '1'     report "ac_muten should be asserted after init" severity failure;

    -- 2. Test deterministic 16-bit stereo I2S frame transmission
    pcm_ext_valid_i <= '1';
    pcm_ext_left_i  <= signed'(x"A55A");
    pcm_ext_right_i <= signed'(x"5AA5");

    -- Wait for a fresh frame latch, then verify the next complete L/R I2S frame
    wait until rising_edge(sample_tick_o);
    wait until falling_edge(ac_pblrc_o);
    -- 1-BCLK I2S delay: skip first BCLK rising edge, then capture 16 MSB-first bits
    wait until rising_edge(ac_bclk_o);
    for i in 15 downto 0 loop
      wait until rising_edge(ac_bclk_o);
      rx_l(i) := ac_pbdat_o;
    end loop;

    wait until rising_edge(ac_pblrc_o);
    wait until rising_edge(ac_bclk_o);
    for i in 15 downto 0 loop
      wait until rising_edge(ac_bclk_o);
      rx_r(i) := ac_pbdat_o;
    end loop;

    assert rx_l = x"A55A" report "I2S Left channel PCM mismatch" severity failure;
    assert rx_r = x"5AA5" report "I2S Right channel PCM mismatch" severity failure;

    -- 3. Test BRAM PCM FIFO push -> pop -> I2S playback (song audio path)
    pcm_ext_valid_i <= '0';
    wait until rising_edge(clk_i);
    pcm_fifo_wdata_i <= x"34561234"; -- R=0x3456, L=0x1234
    pcm_fifo_wr_en_i <= '1';
    wait until rising_edge(clk_i);
    pcm_fifo_wr_en_i <= '0';
    wait until rising_edge(clk_i);
    assert unsigned(pcm_fifo_status_o(15 downto 0)) = 1
      report "Expected FIFO count = 1 after push" severity failure;

    -- First sample_tick pops 0x34561234 from FIFO into rd_data; second sample_tick
    -- latches 0x1234 / 0x3456 into I2S simultaneously with ac_pblrc_o falling to '0'.
    wait until rising_edge(sample_tick_o);
    wait until rising_edge(sample_tick_o);
    assert ac_pblrc_o = '0' report "Expected ac_pblrc_o = '0' at frame start" severity failure;
    wait until rising_edge(ac_bclk_o);
    for i in 15 downto 0 loop
      wait until rising_edge(ac_bclk_o);
      rx_l(i) := ac_pbdat_o;
    end loop;
    wait until rising_edge(ac_pblrc_o);
    wait until rising_edge(ac_bclk_o);
    for i in 15 downto 0 loop
      wait until rising_edge(ac_bclk_o);
      rx_r(i) := ac_pbdat_o;
    end loop;
    assert rx_l = x"1234" report "FIFO I2S Left sample mismatch" severity failure;
    assert rx_r = x"3456" report "FIFO I2S Right sample mismatch" severity failure;

    -- 4. Test judgment chime fallback when FIFO is empty
    wait until rising_edge(clk_i);
    judgment_code_i  <= "100"; -- J_PERFECT
    judgment_valid_i <= '1';
    wait until rising_edge(clk_i);
    judgment_valid_i <= '0';

    for k in 0 to 127 loop
      wait until rising_edge(ac_bclk_o);
      if ac_pbdat_o = '1' then
        seen_nonzero := true;
      end if;
    end loop;
    assert seen_nonzero report "Expected non-zero I2S data during judgment chime" severity failure;

    report "ALL_AUDIO_TX_TESTS_PASSED" severity note;
    stop;
    wait;
  end process;
end architecture;
