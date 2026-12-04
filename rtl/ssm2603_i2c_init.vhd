library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- Autonomous VHDL I2C master initializer for the Digilent Zybo Z7-10 SSM2603 codec.
-- Configures playback-only 16-bit I2S slave mode with headphone unmuted at 0 dB,
-- observes power-up, software-reset, and ~40 ms VMID charge delays before enabling
-- the digital core and output stage, and exposes open-drain SCL/SDA lines (0x1A).
entity ssm2603_i2c_init is
  generic (
    CLK_HZ          : positive := 50_000_000;
    I2C_HZ          : positive := 100_000;
    STARTUP_WAIT_MS : natural  := 2;
    VMID_WAIT_MS    : natural  := 40
  );
  port (
    clk_i       : in    std_logic;
    rst_i       : in    std_logic;
    init_done_o : out   std_logic;
    init_err_o  : out   std_logic;
    ac_scl_io   : inout std_logic;
    ac_sda_io   : inout std_logic
  );
end entity;

architecture rtl of ssm2603_i2c_init is
  attribute ASYNC_REG : string;

  constant I2C_QUARTER_CYCLES   : positive := CLK_HZ / (4 * I2C_HZ);
  constant STARTUP_WAIT_CYCLES  : natural  := (CLK_HZ / 1000) * STARTUP_WAIT_MS;
  constant RESET_WAIT_CYCLES    : natural  := (CLK_HZ / 1000) * STARTUP_WAIT_MS;
  constant VMID_WAIT_CYCLES     : natural  := (CLK_HZ / 1000) * VMID_WAIT_MS;
  constant SLAVE_ADDR_W         : std_logic_vector(7 downto 0) := x"34"; -- 7-bit 0x1A << 1 | W(0)

  type reg_entry_t is record
    addr : std_logic_vector(6 downto 0);
    data : std_logic_vector(8 downto 0);
  end record;
  type reg_rom_t is array (0 to 10) of reg_entry_t;

  -- Playback-only SSM2603 startup sequence (Analog Devices datasheet recommended order)
  constant INIT_SEQ : reg_rom_t := (
    0  => ("0001111", "000000000"), -- R15 (0x0F): Software reset
    1  => ("0000110", "001110111"), -- R6  (0x06): Power up DAC/VMID, keep OUTPD=1, OSCPD=1 (0x077)
    2  => ("0000010", "001111001"), -- R2  (0x02): Left HP volume 0 dB (0x079)
    3  => ("0000011", "001111001"), -- R3  (0x03): Right HP volume 0 dB (0x079)
    4  => ("0000100", "000010010"), -- R4  (0x04): Analog path DACSEL=1, MUTEMIC=1 (0x012)
    5  => ("0000101", "000000000"), -- R5  (0x05): Digital path DACMU=0 (unmute)
    6  => ("0000111", "000000010"), -- R7  (0x07): 16-bit I2S slave mode (0x002)
    7  => ("0001000", "000000000"), -- R8  (0x08): Normal mode 256fs (0x000)
    -- Wait VMID_WAIT_MS happens after step 7 before step 8
    8  => ("0001001", "000000001"), -- R9  (0x09): Activate digital core (0x001)
    9  => ("0000110", "001100111"), -- R6  (0x06): Clear OUTPD=0 to enable output stage (0x067)
    10 => ("0000101", "000000000")  -- R5  (0x05): Ensure DAC soft-mute stays clear
  );

  type state_t is (
    ST_STARTUP_WAIT,
    ST_IDLE,
    ST_START_1,
    ST_START_2,
    ST_TX_BIT_0,
    ST_TX_BIT_1,
    ST_TX_BIT_2,
    ST_TX_BIT_3,
    ST_ACK_0,
    ST_ACK_1,
    ST_ACK_2,
    ST_ACK_3,
    ST_STOP_0,
    ST_STOP_1,
    ST_STOP_2,
    ST_WAIT_DELAY,
    ST_NEXT_REG,
    ST_DONE
  );

  signal state       : state_t := ST_STARTUP_WAIT;
  signal step_idx    : natural range 0 to INIT_SEQ'high := 0;
  signal byte_idx    : natural range 0 to 2 := 0; -- 0: addr, 1: reg[6:0]&data[8], 2: data[7:0]
  signal bit_idx     : natural range 0 to 7 := 7;
  signal tx_byte     : std_logic_vector(7 downto 0) := (others => '0');
  signal q_cnt       : natural range 0 to I2C_QUARTER_CYCLES - 1 := 0;
  signal wait_cnt    : natural := 0;
  signal wait_target : natural := 0;
  signal scl_drive   : std_logic := '1'; -- '1' = release (Hi-Z), '0' = drive low
  signal sda_drive   : std_logic := '1';
  signal sda_sync1   : std_logic := '1';
  signal sda_sync2   : std_logic := '1';
  signal done_r      : std_logic := '0';
  signal err_r       : std_logic := '0';

  attribute ASYNC_REG of sda_sync1 : signal is "TRUE";
  attribute ASYNC_REG of sda_sync2 : signal is "TRUE";
begin
  ac_scl_io <= '0' when scl_drive = '0' else 'Z';
  ac_sda_io <= '0' when sda_drive = '0' else 'Z';

  process (clk_i)
    variable cur_entry : reg_entry_t;
  begin
    if rising_edge(clk_i) then
      sda_sync1 <= to_X01(ac_sda_io);
      sda_sync2 <= sda_sync1;

      if rst_i = '1' then
        state       <= ST_STARTUP_WAIT;
        step_idx    <= 0;
        byte_idx    <= 0;
        bit_idx     <= 7;
        tx_byte     <= SLAVE_ADDR_W;
        q_cnt       <= 0;
        wait_cnt    <= 0;
        wait_target <= STARTUP_WAIT_CYCLES;
        scl_drive   <= '1';
        sda_drive   <= '1';
        done_r      <= '0';
        err_r       <= '0';
      else
        case state is
          when ST_STARTUP_WAIT =>
            scl_drive <= '1';
            sda_drive <= '1';
            if STARTUP_WAIT_CYCLES = 0 or wait_cnt >= STARTUP_WAIT_CYCLES - 1 then
              wait_cnt <= 0;
              q_cnt    <= 0;
              state    <= ST_IDLE;
            else
              wait_cnt <= wait_cnt + 1;
            end if;

          when ST_IDLE =>
            scl_drive <= '1';
            sda_drive <= '1';
            if q_cnt = I2C_QUARTER_CYCLES - 1 then
              q_cnt    <= 0;
              byte_idx <= 0;
              tx_byte  <= SLAVE_ADDR_W;
              state    <= ST_START_1;
            else
              q_cnt <= q_cnt + 1;
            end if;

          when ST_START_1 =>
            scl_drive <= '1';
            sda_drive <= '0'; -- SDA falls while SCL high
            if q_cnt = I2C_QUARTER_CYCLES - 1 then
              q_cnt <= 0;
              state <= ST_START_2;
            else
              q_cnt <= q_cnt + 1;
            end if;

          when ST_START_2 =>
            scl_drive <= '0';
            sda_drive <= '0';
            if q_cnt = I2C_QUARTER_CYCLES - 1 then
              q_cnt   <= 0;
              bit_idx <= 7;
              state   <= ST_TX_BIT_0;
            else
              q_cnt <= q_cnt + 1;
            end if;

          when ST_TX_BIT_0 =>
            scl_drive <= '0';
            sda_drive <= tx_byte(bit_idx);
            if q_cnt = I2C_QUARTER_CYCLES - 1 then
              q_cnt <= 0;
              state <= ST_TX_BIT_1;
            else
              q_cnt <= q_cnt + 1;
            end if;

          when ST_TX_BIT_1 =>
            scl_drive <= '1';
            if q_cnt = I2C_QUARTER_CYCLES - 1 then
              q_cnt <= 0;
              state <= ST_TX_BIT_2;
            else
              q_cnt <= q_cnt + 1;
            end if;

          when ST_TX_BIT_2 =>
            scl_drive <= '1';
            if q_cnt = I2C_QUARTER_CYCLES - 1 then
              q_cnt <= 0;
              state <= ST_TX_BIT_3;
            else
              q_cnt <= q_cnt + 1;
            end if;

          when ST_TX_BIT_3 =>
            scl_drive <= '0';
            if q_cnt = I2C_QUARTER_CYCLES - 1 then
              q_cnt <= 0;
              if bit_idx = 0 then
                state <= ST_ACK_0;
              else
                bit_idx <= bit_idx - 1;
                state   <= ST_TX_BIT_0;
              end if;
            else
              q_cnt <= q_cnt + 1;
            end if;

          when ST_ACK_0 =>
            scl_drive <= '0';
            sda_drive <= '1'; -- Release SDA for slave ACK
            if q_cnt = I2C_QUARTER_CYCLES - 1 then
              q_cnt <= 0;
              state <= ST_ACK_1;
            else
              q_cnt <= q_cnt + 1;
            end if;

          when ST_ACK_1 =>
            scl_drive <= '1';
            if q_cnt = I2C_QUARTER_CYCLES - 1 then
              q_cnt <= 0;
              state <= ST_ACK_2;
            else
              q_cnt <= q_cnt + 1;
            end if;

          when ST_ACK_2 =>
            scl_drive <= '1';
            if q_cnt = I2C_QUARTER_CYCLES - 1 then
              q_cnt <= 0;
              if sda_sync2 /= '0' then
                err_r <= '1';
              end if;
              state <= ST_ACK_3;
            else
              q_cnt <= q_cnt + 1;
            end if;

          when ST_ACK_3 =>
            scl_drive <= '0';
            if q_cnt = I2C_QUARTER_CYCLES - 1 then
              q_cnt <= 0;
              cur_entry := INIT_SEQ(step_idx);
              if byte_idx = 0 then
                byte_idx <= 1;
                tx_byte  <= cur_entry.addr & cur_entry.data(8);
                bit_idx  <= 7;
                state    <= ST_TX_BIT_0;
              elsif byte_idx = 1 then
                byte_idx <= 2;
                tx_byte  <= cur_entry.data(7 downto 0);
                bit_idx  <= 7;
                state    <= ST_TX_BIT_0;
              else
                state <= ST_STOP_0;
              end if;
            else
              q_cnt <= q_cnt + 1;
            end if;

          when ST_STOP_0 =>
            scl_drive <= '0';
            sda_drive <= '0';
            if q_cnt = I2C_QUARTER_CYCLES - 1 then
              q_cnt <= 0;
              state <= ST_STOP_1;
            else
              q_cnt <= q_cnt + 1;
            end if;

          when ST_STOP_1 =>
            scl_drive <= '1';
            sda_drive <= '0';
            if q_cnt = I2C_QUARTER_CYCLES - 1 then
              q_cnt <= 0;
              state <= ST_STOP_2;
            else
              q_cnt <= q_cnt + 1;
            end if;

          when ST_STOP_2 =>
            scl_drive <= '1';
            sda_drive <= '1'; -- SDA rises while SCL high (STOP)
            if q_cnt = I2C_QUARTER_CYCLES - 1 then
              q_cnt <= 0;
              if step_idx = 0 and RESET_WAIT_CYCLES > 0 then
                wait_cnt    <= 0;
                wait_target <= RESET_WAIT_CYCLES;
                state       <= ST_WAIT_DELAY;
              elsif step_idx = 7 and VMID_WAIT_CYCLES > 0 then
                wait_cnt    <= 0;
                wait_target <= VMID_WAIT_CYCLES;
                state       <= ST_WAIT_DELAY;
              else
                state <= ST_NEXT_REG;
              end if;
            else
              q_cnt <= q_cnt + 1;
            end if;

          when ST_WAIT_DELAY =>
            scl_drive <= '1';
            sda_drive <= '1';
            if wait_target = 0 or wait_cnt >= wait_target - 1 then
              wait_cnt <= 0;
              state    <= ST_NEXT_REG;
            else
              wait_cnt <= wait_cnt + 1;
            end if;

          when ST_NEXT_REG =>
            if step_idx = INIT_SEQ'high then
              done_r <= '1';
              state  <= ST_DONE;
            else
              step_idx <= step_idx + 1;
              byte_idx <= 0;
              tx_byte  <= SLAVE_ADDR_W;
              state    <= ST_START_1;
            end if;

          when ST_DONE =>
            scl_drive <= '1';
            sda_drive <= '1';
            done_r    <= '1';
        end case;
      end if;
    end if;
  end process;

  init_done_o <= done_r;
  init_err_o  <= err_r;
end architecture;
