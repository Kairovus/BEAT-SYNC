library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.beat_sync_pkg.all;

-- Top-level VHDL audio hardware path for the Zybo Z7-10 SSM2603 codec (3.5mm HPH OUT).
-- Initializes the codec over I2C, buffers 1024 stereo 16-bit PCM song samples in BRAM
-- FIFO (written by PS over AXI-Lite), mixes song PCM with decayed hitsound chimes
-- without clipping, and streams 16-bit stereo PCM over I2S.
entity audio_codec_tx is
  generic (
    CLK_HZ          : positive := 50_000_000;
    I2C_HZ          : positive := 100_000;
    STARTUP_WAIT_MS : natural  := 2;
    VMID_WAIT_MS    : natural  := 40
  );
  port (
    clk_i             : in    std_logic;
    rst_i             : in    std_logic;
    play_enable_i     : in    std_logic := '1';
    judgment_valid_i  : in    std_logic := '0';
    judgment_code_i   : in    std_logic_vector(2 downto 0) := "000";
    pcm_fifo_wr_en_i  : in    std_logic := '0';
    pcm_fifo_wdata_i  : in    std_logic_vector(31 downto 0) := (others => '0');
    pcm_fifo_clear_i  : in    std_logic := '0';
    pcm_fifo_status_o : out   std_logic_vector(31 downto 0);
    pcm_ext_valid_i   : in    std_logic := '0';
    pcm_ext_left_i    : in    signed(15 downto 0) := (others => '0');
    pcm_ext_right_i   : in    signed(15 downto 0) := (others => '0');
    sample_tick_o     : out   std_logic;
    init_done_o       : out   std_logic;
    init_err_o        : out   std_logic;
    ac_mclk_o         : out   std_logic;
    ac_bclk_o         : out   std_logic;
    ac_pblrc_o        : out   std_logic;
    ac_pbdat_o        : out   std_logic;
    ac_muten_o        : out   std_logic;
    ac_scl_io         : inout std_logic;
    ac_sda_io         : inout std_logic
  );
end entity;

architecture rtl of audio_codec_tx is
  constant TONE_SAMPLES   : natural := 3072; -- ~63 ms smooth decayed chime per hit
  constant ATTACK_SAMPLES : natural := 64;   -- ~1.3 ms click-free linear fade-in

  -- 64-entry half-step symmetric quarter-wave sine LUT (0..1023, 256-point full cycle)
  type sine_lut_t is array (0 to 63) of natural range 0 to 1023;
  constant SINE_QTR_LUT : sine_lut_t := (
      13,   38,   63,   88,  113,  138,  163,  187,
     212,  236,  261,  285,  309,  333,  356,  380,
     403,  426,  449,  471,  493,  515,  537,  558,
     579,  599,  619,  639,  659,  678,  696,  714,
     732,  750,  766,  783,  799,  814,  829,  844,
     858,  871,  884,  896,  908,  919,  930,  940,
     950,  959,  967,  975,  983,  989,  995, 1001,
    1006, 1010, 1014, 1017, 1019, 1021, 1022, 1023
  );

  function sat_add16(a : signed(15 downto 0); b : signed(15 downto 0)) return signed is
    variable sum : signed(16 downto 0);
  begin
    sum := resize(a, 17) + resize(b, 17);
    if sum > to_signed(32767, 17) then
      return to_signed(32767, 16);
    elsif sum < to_signed(-32768, 17) then
      return to_signed(-32768, 16);
    else
      return sum(15 downto 0);
    end if;
  end function;

  signal init_done      : std_logic;
  signal init_err       : std_logic;
  signal sample_tick    : std_logic;

  signal fifo_rd_en     : std_logic;
  signal fifo_rd_data   : std_logic_vector(31 downto 0);
  signal fifo_rd_valid  : std_logic;
  signal fifo_count     : unsigned(10 downto 0);
  signal fifo_full      : std_logic;
  signal fifo_empty     : std_logic;

  signal music_left     : signed(15 downto 0);
  signal music_right    : signed(15 downto 0);

  signal tone_active    : std_logic := '0';
  signal tone_samples_r : natural range 0 to TONE_SAMPLES := 0;
  signal attack_rem_r   : natural range 0 to ATTACK_SAMPLES := 0;
  signal phase_acc      : unsigned(15 downto 0) := (others => '0');
  signal phase_inc      : unsigned(15 downto 0) := to_unsigned(1052, 16); -- ~784 Hz (G5) @ 48.8 kHz
  signal env_q          : unsigned(23 downto 0) := (others => '0'); -- Q16.8 envelope
  signal attack_step_q  : unsigned(23 downto 0) := (others => '0');
  signal synth_sample   : signed(15 downto 0) := (others => '0');
  signal mixed_left     : signed(15 downto 0);
  signal mixed_right    : signed(15 downto 0);
  signal tx_left        : signed(15 downto 0);
  signal tx_right       : signed(15 downto 0);
begin
  u_i2c_init : entity work.ssm2603_i2c_init
    generic map (
      CLK_HZ          => CLK_HZ,
      I2C_HZ          => I2C_HZ,
      STARTUP_WAIT_MS => STARTUP_WAIT_MS,
      VMID_WAIT_MS    => VMID_WAIT_MS
    )
    port map (
      clk_i       => clk_i,
      rst_i       => rst_i,
      init_done_o => init_done,
      init_err_o  => init_err,
      ac_scl_io   => ac_scl_io,
      ac_sda_io   => ac_sda_io
    );

  fifo_rd_en <= '1' when (sample_tick = '1' and play_enable_i = '1' and init_done = '1') else '0';

  u_pcm_fifo : entity work.audio_pcm_fifo
    generic map (
      ADDR_WIDTH => 10
    )
    port map (
      clk_i      => clk_i,
      rst_i      => rst_i,
      clear_i    => pcm_fifo_clear_i,
      wr_en_i    => pcm_fifo_wr_en_i,
      wr_data_i  => pcm_fifo_wdata_i,
      rd_en_i    => fifo_rd_en,
      rd_data_o  => fifo_rd_data,
      rd_valid_o => fifo_rd_valid,
      count_o    => fifo_count,
      full_o     => fifo_full,
      empty_o    => fifo_empty
    );

  music_left  <= signed(fifo_rd_data(15 downto 0))  when (play_enable_i = '1' and fifo_rd_valid = '1') else (others => '0');
  music_right <= signed(fifo_rd_data(31 downto 16)) when (play_enable_i = '1' and fifo_rd_valid = '1') else (others => '0');

  -- Smooth pure-sine judgment hitsound with click-free linear attack and exponential decay.
  process (clk_i)
    variable decay_step : unsigned(23 downto 0);
    variable qtr_idx    : natural range 0 to 63;
    variable sine_mag   : unsigned(10 downto 0);
    variable env_int    : unsigned(15 downto 0);
    variable prod       : unsigned(26 downto 0);
    variable mag_s16    : signed(15 downto 0);
  begin
    if rising_edge(clk_i) then
      if rst_i = '1' then
        tone_active    <= '0';
        tone_samples_r <= 0;
        attack_rem_r   <= 0;
        phase_acc      <= (others => '0');
        phase_inc      <= to_unsigned(1052, 16);
        env_q          <= (others => '0');
        attack_step_q  <= (others => '0');
        synth_sample   <= (others => '0');
      else
        if judgment_valid_i = '1' then
          case judgment_code_i is
            when "100" => -- J_PERFECT: soft 784 Hz (G5), peak ~2000
              tone_active    <= '1';
              tone_samples_r <= TONE_SAMPLES;
              attack_rem_r   <= ATTACK_SAMPLES - 1;
              phase_acc      <= (others => '0');
              phase_inc      <= to_unsigned(1052, 16);
              env_q          <= to_unsigned(2000 * 4, 24);
              attack_step_q  <= to_unsigned(2000 * 4, 24);
            when "011" => -- J_GREAT: soft 587 Hz (D5), peak ~1700
              tone_active    <= '1';
              tone_samples_r <= TONE_SAMPLES;
              attack_rem_r   <= ATTACK_SAMPLES - 1;
              phase_acc      <= (others => '0');
              phase_inc      <= to_unsigned(788, 16);
              env_q          <= to_unsigned(1700 * 4, 24);
              attack_step_q  <= to_unsigned(1700 * 4, 24);
            when "010" => -- J_GOOD: soft 440 Hz (A4), peak ~1400
              tone_active    <= '1';
              tone_samples_r <= TONE_SAMPLES;
              attack_rem_r   <= ATTACK_SAMPLES - 1;
              phase_acc      <= (others => '0');
              phase_inc      <= to_unsigned(591, 16);
              env_q          <= to_unsigned(1400 * 4, 24);
              attack_step_q  <= to_unsigned(1400 * 4, 24);
            when "001" => -- J_MISS: gentle 165 Hz (E3) muted thud, peak ~1000
              tone_active    <= '1';
              tone_samples_r <= TONE_SAMPLES;
              attack_rem_r   <= ATTACK_SAMPLES - 1;
              phase_acc      <= (others => '0');
              phase_inc      <= to_unsigned(221, 16);
              env_q          <= to_unsigned(1000 * 4, 24);
              attack_step_q  <= to_unsigned(1000 * 4, 24);
            when others =>
              null;
          end case;
        elsif sample_tick = '1' and tone_active = '1' then
          phase_acc <= phase_acc + phase_inc;

          if attack_rem_r > 0 then
            attack_rem_r <= attack_rem_r - 1;
            env_q        <= env_q + attack_step_q;
          else
            -- Smooth exponential decay: tau = 512 / 48828 Hz ~= 10.5 ms
            decay_step := shift_right(env_q, 9);
            if decay_step = 0 and env_q > 0 then
              decay_step := to_unsigned(1, 24);
            end if;
            if env_q > decay_step then
              env_q <= env_q - decay_step;
            else
              env_q <= (others => '0');
            end if;
          end if;

          if tone_samples_r <= 1 then
            tone_active    <= '0';
            tone_samples_r <= 0;
            env_q          <= (others => '0');
          else
            tone_samples_r <= tone_samples_r - 1;
          end if;
        end if;

        -- Quarter-wave symmetric sine lookup + envelope multiply (registered for timing)
        if tone_active = '1' then
          if phase_acc(14) = '0' then
            qtr_idx := to_integer(phase_acc(13 downto 8));
          else
            qtr_idx := 63 - to_integer(phase_acc(13 downto 8));
          end if;
          sine_mag := to_unsigned(SINE_QTR_LUT(qtr_idx), 11);
          env_int  := env_q(23 downto 8);
          prod     := env_int * sine_mag;
          mag_s16  := signed(resize(shift_right(prod, 10), 16));
          if phase_acc(15) = '0' then
            synth_sample <= mag_s16;
          else
            synth_sample <= -mag_s16;
          end if;
        else
          synth_sample <= (others => '0');
        end if;
      end if;
    end if;
  end process;

  mixed_left  <= sat_add16(music_left, synth_sample);
  mixed_right <= sat_add16(music_right, synth_sample);

  tx_left  <= pcm_ext_left_i  when pcm_ext_valid_i = '1' else mixed_left;
  tx_right <= pcm_ext_right_i when pcm_ext_valid_i = '1' else mixed_right;

  u_i2s_tx : entity work.audio_i2s_tx
    port map (
      clk_i         => clk_i,
      rst_i         => rst_i,
      enable_i      => init_done,
      pcm_left_i    => tx_left,
      pcm_right_i   => tx_right,
      sample_tick_o => sample_tick,
      ac_mclk_o     => ac_mclk_o,
      ac_bclk_o     => ac_bclk_o,
      ac_pblrc_o    => ac_pblrc_o,
      ac_pbdat_o    => ac_pbdat_o,
      ac_muten_o    => ac_muten_o
    );

  pcm_fifo_status_o <= x"000" & init_err & init_done & fifo_empty & fifo_full &
                       std_logic_vector(resize(fifo_count, 16));
  sample_tick_o     <= sample_tick;
  init_done_o       <= init_done;
  init_err_o        <= init_err;
end architecture;
