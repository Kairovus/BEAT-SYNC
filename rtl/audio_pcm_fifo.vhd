library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- Synchronous 1024-sample stereo PCM FIFO (32-bit words: [31:16]=R, [15:0]=L).
-- Infers a single 36 Kb Block RAM on Artix-7/Zynq-7000 and provides ~21 ms of
-- audio buffering at 48.828 kHz for glitch-free PS-to-PL song playback.
entity audio_pcm_fifo is
  generic (
    ADDR_WIDTH : positive := 10  -- 2^10 = 1024 stereo samples
  );
  port (
    clk_i     : in  std_logic;
    rst_i     : in  std_logic;
    clear_i   : in  std_logic := '0';
    wr_en_i   : in  std_logic;
    wr_data_i : in  std_logic_vector(31 downto 0);
    rd_en_i   : in  std_logic;
    rd_data_o : out std_logic_vector(31 downto 0);
    rd_valid_o: out std_logic;
    count_o   : out unsigned(ADDR_WIDTH downto 0);
    full_o    : out std_logic;
    empty_o   : out std_logic
  );
end entity;

architecture rtl of audio_pcm_fifo is
  constant DEPTH : positive := 2 ** ADDR_WIDTH;

  type mem_t is array (0 to DEPTH - 1) of std_logic_vector(31 downto 0);
  signal mem : mem_t := (others => (others => '0'));

  signal wr_ptr   : unsigned(ADDR_WIDTH - 1 downto 0) := (others => '0');
  signal rd_ptr   : unsigned(ADDR_WIDTH - 1 downto 0) := (others => '0');
  signal count_r  : unsigned(ADDR_WIDTH downto 0) := (others => '0');
  signal rd_data  : std_logic_vector(31 downto 0) := (others => '0');
  signal rd_valid : std_logic := '0';
  signal full_s   : std_logic;
  signal empty_s  : std_logic;
begin
  full_s  <= '1' when count_r = to_unsigned(DEPTH, count_r'length) else '0';
  empty_s <= '1' when count_r = 0 else '0';

  process (clk_i)
    variable do_wr : boolean;
    variable do_rd : boolean;
  begin
    if rising_edge(clk_i) then
      if rst_i = '1' or clear_i = '1' then
        wr_ptr   <= (others => '0');
        rd_ptr   <= (others => '0');
        count_r  <= (others => '0');
        rd_data  <= (others => '0');
        rd_valid <= '0';
      else
        do_wr := (wr_en_i = '1' and full_s = '0');
        do_rd := (rd_en_i = '1' and empty_s = '0');

        if do_wr then
          mem(to_integer(wr_ptr)) <= wr_data_i;
          wr_ptr <= wr_ptr + 1;
        end if;

        if do_rd then
          rd_data  <= mem(to_integer(rd_ptr));
          rd_ptr   <= rd_ptr + 1;
          rd_valid <= '1';
        elsif rd_en_i = '1' then
          rd_data  <= (others => '0');
          rd_valid <= '0';
        end if;

        if do_wr and not do_rd then
          count_r <= count_r + 1;
        elsif do_rd and not do_wr then
          count_r <= count_r - 1;
        end if;
      end if;
    end if;
  end process;

  rd_data_o  <= rd_data;
  rd_valid_o <= rd_valid;
  count_o    <= count_r;
  full_o     <= full_s;
  empty_o    <= empty_s;
end architecture;
