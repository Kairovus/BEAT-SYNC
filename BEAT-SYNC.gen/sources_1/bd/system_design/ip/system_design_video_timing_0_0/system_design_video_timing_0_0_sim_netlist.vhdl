-- Copyright 1986-2022 Xilinx, Inc. All Rights Reserved.
-- Copyright 2022-2026 Advanced Micro Devices, Inc. All Rights Reserved.
-- --------------------------------------------------------------------------------
-- Tool Version: Vivado v.2026.1 (win64) Build 6511674 Tue Jun 16 11:02:23 MDT 2026
-- Date        : Wed Dec  2 08:56:14 2026
-- Host        : LAPTOP-Bahari running 64-bit major release  (build 9200)
-- Command     : write_vhdl -force -mode funcsim
--               d:/Sekola/UIsemester3/PSD/BEAT-SYNC/BEAT-SYNC.gen/sources_1/bd/system_design/ip/system_design_video_timing_0_0/system_design_video_timing_0_0_sim_netlist.vhdl
-- Design      : system_design_video_timing_0_0
-- Purpose     : This VHDL netlist is a functional simulation representation of the design and should not be modified or
--               synthesized. This netlist cannot be used for SDF annotated simulation.
-- Device      : xc7z010clg400-1
-- --------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
library UNISIM;
use UNISIM.VCOMPONENTS.ALL;
entity system_design_video_timing_0_0_video_timing is
  port (
    Q : out STD_LOGIC_VECTOR ( 10 downto 0 );
    \v_count_reg[9]_0\ : out STD_LOGIC_VECTOR ( 9 downto 0 );
    vblank_o : out STD_LOGIC;
    active_o : out STD_LOGIC;
    vsync_o : out STD_LOGIC;
    hsync_o : out STD_LOGIC;
    hblank_o : out STD_LOGIC;
    rst_i : in STD_LOGIC;
    pixel_clk_i : in STD_LOGIC
  );
  attribute ORIG_REF_NAME : string;
  attribute ORIG_REF_NAME of system_design_video_timing_0_0_video_timing : entity is "video_timing";
end system_design_video_timing_0_0_video_timing;

architecture STRUCTURE of system_design_video_timing_0_0_video_timing is
  signal \^q\ : STD_LOGIC_VECTOR ( 10 downto 0 );
  signal active_o_INST_0_i_1_n_0 : STD_LOGIC;
  signal active_o_INST_0_i_2_n_0 : STD_LOGIC;
  signal h_count : STD_LOGIC_VECTOR ( 10 downto 0 );
  signal \h_count[10]_i_2_n_0\ : STD_LOGIC;
  signal \h_count[10]_i_3_n_0\ : STD_LOGIC;
  signal \h_count[10]_i_4_n_0\ : STD_LOGIC;
  signal \h_count[6]_i_2_n_0\ : STD_LOGIC;
  signal \h_count[9]_i_2_n_0\ : STD_LOGIC;
  signal hsync_o_INST_0_i_1_n_0 : STD_LOGIC;
  signal hsync_o_INST_0_i_2_n_0 : STD_LOGIC;
  signal hsync_o_INST_0_i_3_n_0 : STD_LOGIC;
  signal hsync_o_INST_0_i_4_n_0 : STD_LOGIC;
  signal v_count : STD_LOGIC_VECTOR ( 0 to 0 );
  signal \v_count[0]_i_1_n_0\ : STD_LOGIC;
  signal \v_count[1]_i_1_n_0\ : STD_LOGIC;
  signal \v_count[2]_i_1_n_0\ : STD_LOGIC;
  signal \v_count[3]_i_1_n_0\ : STD_LOGIC;
  signal \v_count[3]_i_2_n_0\ : STD_LOGIC;
  signal \v_count[4]_i_1_n_0\ : STD_LOGIC;
  signal \v_count[5]_i_1_n_0\ : STD_LOGIC;
  signal \v_count[6]_i_1_n_0\ : STD_LOGIC;
  signal \v_count[6]_i_2_n_0\ : STD_LOGIC;
  signal \v_count[7]_i_1_n_0\ : STD_LOGIC;
  signal \v_count[7]_i_2_n_0\ : STD_LOGIC;
  signal \v_count[8]_i_1_n_0\ : STD_LOGIC;
  signal \v_count[9]_i_2_n_0\ : STD_LOGIC;
  signal \v_count[9]_i_3_n_0\ : STD_LOGIC;
  signal \v_count[9]_i_4_n_0\ : STD_LOGIC;
  signal \^v_count_reg[9]_0\ : STD_LOGIC_VECTOR ( 9 downto 0 );
  signal vsync_o_INST_0_i_1_n_0 : STD_LOGIC;
  signal vsync_o_INST_0_i_2_n_0 : STD_LOGIC;
  signal vsync_o_INST_0_i_3_n_0 : STD_LOGIC;
  attribute SOFT_HLUTNM : string;
  attribute SOFT_HLUTNM of active_o_INST_0_i_2 : label is "soft_lutpair6";
  attribute SOFT_HLUTNM of \h_count[0]_i_1\ : label is "soft_lutpair7";
  attribute SOFT_HLUTNM of \h_count[10]_i_4\ : label is "soft_lutpair1";
  attribute SOFT_HLUTNM of \h_count[6]_i_2\ : label is "soft_lutpair7";
  attribute SOFT_HLUTNM of \h_count[9]_i_2\ : label is "soft_lutpair1";
  attribute SOFT_HLUTNM of hblank_o_INST_0 : label is "soft_lutpair6";
  attribute SOFT_HLUTNM of hsync_o_INST_0_i_1 : label is "soft_lutpair2";
  attribute SOFT_HLUTNM of hsync_o_INST_0_i_2 : label is "soft_lutpair3";
  attribute SOFT_HLUTNM of hsync_o_INST_0_i_3 : label is "soft_lutpair2";
  attribute SOFT_HLUTNM of hsync_o_INST_0_i_4 : label is "soft_lutpair3";
  attribute SOFT_HLUTNM of \v_count[0]_i_1\ : label is "soft_lutpair8";
  attribute SOFT_HLUTNM of \v_count[3]_i_2\ : label is "soft_lutpair8";
  attribute SOFT_HLUTNM of \v_count[6]_i_2\ : label is "soft_lutpair4";
  attribute SOFT_HLUTNM of \v_count[7]_i_2\ : label is "soft_lutpair0";
  attribute SOFT_HLUTNM of \v_count[9]_i_4\ : label is "soft_lutpair5";
  attribute SOFT_HLUTNM of vsync_o_INST_0_i_1 : label is "soft_lutpair4";
  attribute SOFT_HLUTNM of vsync_o_INST_0_i_2 : label is "soft_lutpair0";
  attribute SOFT_HLUTNM of vsync_o_INST_0_i_3 : label is "soft_lutpair5";
begin
  Q(10 downto 0) <= \^q\(10 downto 0);
  \v_count_reg[9]_0\(9 downto 0) <= \^v_count_reg[9]_0\(9 downto 0);
active_o_INST_0: unisim.vcomponents.LUT6
    generic map(
      INIT => X"00F1FFFF00000000"
    )
        port map (
      I0 => \^v_count_reg[9]_0\(4),
      I1 => \^v_count_reg[9]_0\(5),
      I2 => active_o_INST_0_i_1_n_0,
      I3 => \^v_count_reg[9]_0\(8),
      I4 => \^v_count_reg[9]_0\(9),
      I5 => active_o_INST_0_i_2_n_0,
      O => active_o
    );
active_o_INST_0_i_1: unisim.vcomponents.LUT2
    generic map(
      INIT => X"7"
    )
        port map (
      I0 => \^v_count_reg[9]_0\(6),
      I1 => \^v_count_reg[9]_0\(7),
      O => active_o_INST_0_i_1_n_0
    );
active_o_INST_0_i_2: unisim.vcomponents.LUT3
    generic map(
      INIT => X"1F"
    )
        port map (
      I0 => \^q\(9),
      I1 => \^q\(8),
      I2 => \^q\(10),
      O => active_o_INST_0_i_2_n_0
    );
\h_count[0]_i_1\: unisim.vcomponents.LUT1
    generic map(
      INIT => X"1"
    )
        port map (
      I0 => \^q\(0),
      O => h_count(0)
    );
\h_count[10]_i_1\: unisim.vcomponents.LUT6
    generic map(
      INIT => X"CCCCCCCC28888888"
    )
        port map (
      I0 => \h_count[10]_i_2_n_0\,
      I1 => \^q\(10),
      I2 => \h_count[10]_i_3_n_0\,
      I3 => \^q\(7),
      I4 => \^q\(8),
      I5 => \h_count[10]_i_4_n_0\,
      O => h_count(10)
    );
\h_count[10]_i_2\: unisim.vcomponents.LUT6
    generic map(
      INIT => X"FFFFFFFFFFFFFFFB"
    )
        port map (
      I0 => \^q\(7),
      I1 => \^q\(10),
      I2 => \^q\(2),
      I3 => \^q\(3),
      I4 => \^q\(8),
      I5 => \^q\(1),
      O => \h_count[10]_i_2_n_0\
    );
\h_count[10]_i_3\: unisim.vcomponents.LUT3
    generic map(
      INIT => X"80"
    )
        port map (
      I0 => \^q\(2),
      I1 => \^q\(1),
      I2 => \^q\(3),
      O => \h_count[10]_i_3_n_0\
    );
\h_count[10]_i_4\: unisim.vcomponents.LUT5
    generic map(
      INIT => X"7FFFFFFF"
    )
        port map (
      I0 => \^q\(5),
      I1 => \^q\(6),
      I2 => \^q\(0),
      I3 => \^q\(4),
      I4 => \^q\(9),
      O => \h_count[10]_i_4_n_0\
    );
\h_count[1]_i_1\: unisim.vcomponents.LUT5
    generic map(
      INIT => X"00FBFB00"
    )
        port map (
      I0 => \h_count[9]_i_2_n_0\,
      I1 => \^q\(9),
      I2 => \h_count[10]_i_2_n_0\,
      I3 => \^q\(1),
      I4 => \^q\(0),
      O => h_count(1)
    );
\h_count[2]_i_1\: unisim.vcomponents.LUT6
    generic map(
      INIT => X"00FBFB00FB00FB00"
    )
        port map (
      I0 => \h_count[9]_i_2_n_0\,
      I1 => \^q\(9),
      I2 => \h_count[10]_i_2_n_0\,
      I3 => \^q\(2),
      I4 => \^q\(0),
      I5 => \^q\(1),
      O => h_count(2)
    );
\h_count[3]_i_1\: unisim.vcomponents.LUT6
    generic map(
      INIT => X"0EE0E0E0E0E0E0E0"
    )
        port map (
      I0 => \h_count[10]_i_4_n_0\,
      I1 => \h_count[10]_i_2_n_0\,
      I2 => \^q\(3),
      I3 => \^q\(2),
      I4 => \^q\(1),
      I5 => \^q\(0),
      O => h_count(3)
    );
\h_count[4]_i_1\: unisim.vcomponents.LUT6
    generic map(
      INIT => X"00FBFB00FB00FB00"
    )
        port map (
      I0 => \h_count[9]_i_2_n_0\,
      I1 => \^q\(9),
      I2 => \h_count[10]_i_2_n_0\,
      I3 => \^q\(4),
      I4 => \h_count[10]_i_3_n_0\,
      I5 => \^q\(0),
      O => h_count(4)
    );
\h_count[5]_i_1\: unisim.vcomponents.LUT6
    generic map(
      INIT => X"FF00FF0000FFF700"
    )
        port map (
      I0 => \^q\(6),
      I1 => \^q\(9),
      I2 => \h_count[10]_i_2_n_0\,
      I3 => \^q\(5),
      I4 => \h_count[10]_i_3_n_0\,
      I5 => \h_count[6]_i_2_n_0\,
      O => h_count(5)
    );
\h_count[6]_i_1\: unisim.vcomponents.LUT6
    generic map(
      INIT => X"F00FF0F0F0D0F0F0"
    )
        port map (
      I0 => \^q\(9),
      I1 => \h_count[10]_i_2_n_0\,
      I2 => \^q\(6),
      I3 => \h_count[6]_i_2_n_0\,
      I4 => \^q\(5),
      I5 => \h_count[10]_i_3_n_0\,
      O => h_count(6)
    );
\h_count[6]_i_2\: unisim.vcomponents.LUT2
    generic map(
      INIT => X"7"
    )
        port map (
      I0 => \^q\(0),
      I1 => \^q\(4),
      O => \h_count[6]_i_2_n_0\
    );
\h_count[7]_i_1\: unisim.vcomponents.LUT5
    generic map(
      INIT => X"F0F00DD0"
    )
        port map (
      I0 => \^q\(9),
      I1 => \h_count[10]_i_2_n_0\,
      I2 => \^q\(7),
      I3 => \h_count[10]_i_3_n_0\,
      I4 => \h_count[9]_i_2_n_0\,
      O => h_count(7)
    );
\h_count[8]_i_1\: unisim.vcomponents.LUT6
    generic map(
      INIT => X"F0F0F0F00DD0D0D0"
    )
        port map (
      I0 => \^q\(9),
      I1 => \h_count[10]_i_2_n_0\,
      I2 => \^q\(8),
      I3 => \^q\(7),
      I4 => \h_count[10]_i_3_n_0\,
      I5 => \h_count[9]_i_2_n_0\,
      O => h_count(8)
    );
\h_count[9]_i_1\: unisim.vcomponents.LUT6
    generic map(
      INIT => X"CCCCCCCC38888888"
    )
        port map (
      I0 => \h_count[10]_i_2_n_0\,
      I1 => \^q\(9),
      I2 => \h_count[10]_i_3_n_0\,
      I3 => \^q\(7),
      I4 => \^q\(8),
      I5 => \h_count[9]_i_2_n_0\,
      O => h_count(9)
    );
\h_count[9]_i_2\: unisim.vcomponents.LUT4
    generic map(
      INIT => X"7FFF"
    )
        port map (
      I0 => \^q\(4),
      I1 => \^q\(0),
      I2 => \^q\(6),
      I3 => \^q\(5),
      O => \h_count[9]_i_2_n_0\
    );
\h_count_reg[0]\: unisim.vcomponents.FDSE
    generic map(
      INIT => '0'
    )
        port map (
      C => pixel_clk_i,
      CE => '1',
      D => h_count(0),
      Q => \^q\(0),
      S => rst_i
    );
\h_count_reg[10]\: unisim.vcomponents.FDSE
    generic map(
      INIT => '0'
    )
        port map (
      C => pixel_clk_i,
      CE => '1',
      D => h_count(10),
      Q => \^q\(10),
      S => rst_i
    );
\h_count_reg[1]\: unisim.vcomponents.FDRE
    generic map(
      INIT => '0'
    )
        port map (
      C => pixel_clk_i,
      CE => '1',
      D => h_count(1),
      Q => \^q\(1),
      R => rst_i
    );
\h_count_reg[2]\: unisim.vcomponents.FDRE
    generic map(
      INIT => '0'
    )
        port map (
      C => pixel_clk_i,
      CE => '1',
      D => h_count(2),
      Q => \^q\(2),
      R => rst_i
    );
\h_count_reg[3]\: unisim.vcomponents.FDRE
    generic map(
      INIT => '0'
    )
        port map (
      C => pixel_clk_i,
      CE => '1',
      D => h_count(3),
      Q => \^q\(3),
      R => rst_i
    );
\h_count_reg[4]\: unisim.vcomponents.FDSE
    generic map(
      INIT => '0'
    )
        port map (
      C => pixel_clk_i,
      CE => '1',
      D => h_count(4),
      Q => \^q\(4),
      S => rst_i
    );
\h_count_reg[5]\: unisim.vcomponents.FDSE
    generic map(
      INIT => '0'
    )
        port map (
      C => pixel_clk_i,
      CE => '1',
      D => h_count(5),
      Q => \^q\(5),
      S => rst_i
    );
\h_count_reg[6]\: unisim.vcomponents.FDSE
    generic map(
      INIT => '0'
    )
        port map (
      C => pixel_clk_i,
      CE => '1',
      D => h_count(6),
      Q => \^q\(6),
      S => rst_i
    );
\h_count_reg[7]\: unisim.vcomponents.FDRE
    generic map(
      INIT => '0'
    )
        port map (
      C => pixel_clk_i,
      CE => '1',
      D => h_count(7),
      Q => \^q\(7),
      R => rst_i
    );
\h_count_reg[8]\: unisim.vcomponents.FDRE
    generic map(
      INIT => '0'
    )
        port map (
      C => pixel_clk_i,
      CE => '1',
      D => h_count(8),
      Q => \^q\(8),
      R => rst_i
    );
\h_count_reg[9]\: unisim.vcomponents.FDSE
    generic map(
      INIT => '0'
    )
        port map (
      C => pixel_clk_i,
      CE => '1',
      D => h_count(9),
      Q => \^q\(9),
      S => rst_i
    );
hblank_o_INST_0: unisim.vcomponents.LUT3
    generic map(
      INIT => X"C8"
    )
        port map (
      I0 => \^q\(8),
      I1 => \^q\(10),
      I2 => \^q\(9),
      O => hblank_o
    );
hsync_o_INST_0: unisim.vcomponents.LUT6
    generic map(
      INIT => X"4444400040004000"
    )
        port map (
      I0 => \^q\(9),
      I1 => \^q\(8),
      I2 => hsync_o_INST_0_i_1_n_0,
      I3 => hsync_o_INST_0_i_2_n_0,
      I4 => hsync_o_INST_0_i_3_n_0,
      I5 => hsync_o_INST_0_i_4_n_0,
      O => hsync_o
    );
hsync_o_INST_0_i_1: unisim.vcomponents.LUT4
    generic map(
      INIT => X"2000"
    )
        port map (
      I0 => \^q\(10),
      I1 => \^q\(7),
      I2 => \^q\(6),
      I3 => \^q\(5),
      O => hsync_o_INST_0_i_1_n_0
    );
hsync_o_INST_0_i_2: unisim.vcomponents.LUT4
    generic map(
      INIT => X"FF80"
    )
        port map (
      I0 => \^q\(3),
      I1 => \^q\(1),
      I2 => \^q\(2),
      I3 => \^q\(4),
      O => hsync_o_INST_0_i_2_n_0
    );
hsync_o_INST_0_i_3: unisim.vcomponents.LUT4
    generic map(
      INIT => X"1000"
    )
        port map (
      I0 => \^q\(6),
      I1 => \^q\(5),
      I2 => \^q\(10),
      I3 => \^q\(7),
      O => hsync_o_INST_0_i_3_n_0
    );
hsync_o_INST_0_i_4: unisim.vcomponents.LUT4
    generic map(
      INIT => X"575F"
    )
        port map (
      I0 => \^q\(4),
      I1 => \^q\(1),
      I2 => \^q\(3),
      I3 => \^q\(2),
      O => hsync_o_INST_0_i_4_n_0
    );
\v_count[0]_i_1\: unisim.vcomponents.LUT1
    generic map(
      INIT => X"1"
    )
        port map (
      I0 => \^v_count_reg[9]_0\(0),
      O => \v_count[0]_i_1_n_0\
    );
\v_count[1]_i_1\: unisim.vcomponents.LUT6
    generic map(
      INIT => X"0000FFFBFFFB0000"
    )
        port map (
      I0 => \v_count[7]_i_2_n_0\,
      I1 => \^v_count_reg[9]_0\(5),
      I2 => \v_count[6]_i_2_n_0\,
      I3 => \^v_count_reg[9]_0\(4),
      I4 => \^v_count_reg[9]_0\(1),
      I5 => \^v_count_reg[9]_0\(0),
      O => \v_count[1]_i_1_n_0\
    );
\v_count[2]_i_1\: unisim.vcomponents.LUT6
    generic map(
      INIT => X"00FEFE00FE00FE00"
    )
        port map (
      I0 => \v_count[7]_i_2_n_0\,
      I1 => \v_count[9]_i_4_n_0\,
      I2 => \^v_count_reg[9]_0\(4),
      I3 => \^v_count_reg[9]_0\(2),
      I4 => \^v_count_reg[9]_0\(0),
      I5 => \^v_count_reg[9]_0\(1),
      O => \v_count[2]_i_1_n_0\
    );
\v_count[3]_i_1\: unisim.vcomponents.LUT6
    generic map(
      INIT => X"FF00FF0000FFFB00"
    )
        port map (
      I0 => \v_count[7]_i_2_n_0\,
      I1 => \^v_count_reg[9]_0\(5),
      I2 => \^v_count_reg[9]_0\(4),
      I3 => \^v_count_reg[9]_0\(3),
      I4 => \^v_count_reg[9]_0\(1),
      I5 => \v_count[3]_i_2_n_0\,
      O => \v_count[3]_i_1_n_0\
    );
\v_count[3]_i_2\: unisim.vcomponents.LUT2
    generic map(
      INIT => X"7"
    )
        port map (
      I0 => \^v_count_reg[9]_0\(0),
      I1 => \^v_count_reg[9]_0\(2),
      O => \v_count[3]_i_2_n_0\
    );
\v_count[4]_i_1\: unisim.vcomponents.LUT5
    generic map(
      INIT => X"F0F00BF0"
    )
        port map (
      I0 => \v_count[7]_i_2_n_0\,
      I1 => \^v_count_reg[9]_0\(5),
      I2 => \^v_count_reg[9]_0\(4),
      I3 => \^v_count_reg[9]_0\(1),
      I4 => \v_count[6]_i_2_n_0\,
      O => \v_count[4]_i_1_n_0\
    );
\v_count[5]_i_1\: unisim.vcomponents.LUT5
    generic map(
      INIT => X"CCCC38C8"
    )
        port map (
      I0 => \v_count[7]_i_2_n_0\,
      I1 => \^v_count_reg[9]_0\(5),
      I2 => \^v_count_reg[9]_0\(4),
      I3 => \^v_count_reg[9]_0\(1),
      I4 => \v_count[6]_i_2_n_0\,
      O => \v_count[5]_i_1_n_0\
    );
\v_count[6]_i_1\: unisim.vcomponents.LUT6
    generic map(
      INIT => X"CCCCCCCC38C8CCCC"
    )
        port map (
      I0 => \v_count[7]_i_2_n_0\,
      I1 => \^v_count_reg[9]_0\(6),
      I2 => \^v_count_reg[9]_0\(4),
      I3 => \^v_count_reg[9]_0\(1),
      I4 => \^v_count_reg[9]_0\(5),
      I5 => \v_count[6]_i_2_n_0\,
      O => \v_count[6]_i_1_n_0\
    );
\v_count[6]_i_2\: unisim.vcomponents.LUT3
    generic map(
      INIT => X"7F"
    )
        port map (
      I0 => \^v_count_reg[9]_0\(2),
      I1 => \^v_count_reg[9]_0\(0),
      I2 => \^v_count_reg[9]_0\(3),
      O => \v_count[6]_i_2_n_0\
    );
\v_count[7]_i_1\: unisim.vcomponents.LUT6
    generic map(
      INIT => X"C3CCC8C8CCCCC8C8"
    )
        port map (
      I0 => \v_count[7]_i_2_n_0\,
      I1 => \^v_count_reg[9]_0\(7),
      I2 => \v_count[9]_i_4_n_0\,
      I3 => \^v_count_reg[9]_0\(1),
      I4 => \^v_count_reg[9]_0\(4),
      I5 => \^v_count_reg[9]_0\(6),
      O => \v_count[7]_i_1_n_0\
    );
\v_count[7]_i_2\: unisim.vcomponents.LUT5
    generic map(
      INIT => X"FFFFBFFF"
    )
        port map (
      I0 => \^v_count_reg[9]_0\(8),
      I1 => \^v_count_reg[9]_0\(7),
      I2 => \^v_count_reg[9]_0\(6),
      I3 => \^v_count_reg[9]_0\(9),
      I4 => \^v_count_reg[9]_0\(1),
      O => \v_count[7]_i_2_n_0\
    );
\v_count[8]_i_1\: unisim.vcomponents.LUT5
    generic map(
      INIT => X"AAAA9AAA"
    )
        port map (
      I0 => \^v_count_reg[9]_0\(8),
      I1 => \v_count[9]_i_4_n_0\,
      I2 => \^v_count_reg[9]_0\(1),
      I3 => \^v_count_reg[9]_0\(4),
      I4 => active_o_INST_0_i_1_n_0,
      O => \v_count[8]_i_1_n_0\
    );
\v_count[9]_i_1\: unisim.vcomponents.LUT6
    generic map(
      INIT => X"0000000000000001"
    )
        port map (
      I0 => \h_count[10]_i_4_n_0\,
      I1 => \v_count[9]_i_3_n_0\,
      I2 => \^q\(2),
      I3 => \^q\(3),
      I4 => \^q\(8),
      I5 => \^q\(1),
      O => v_count(0)
    );
\v_count[9]_i_2\: unisim.vcomponents.LUT6
    generic map(
      INIT => X"AA9AAAAAAAAAAAA8"
    )
        port map (
      I0 => \^v_count_reg[9]_0\(9),
      I1 => active_o_INST_0_i_1_n_0,
      I2 => \^v_count_reg[9]_0\(8),
      I3 => \v_count[9]_i_4_n_0\,
      I4 => \^v_count_reg[9]_0\(1),
      I5 => \^v_count_reg[9]_0\(4),
      O => \v_count[9]_i_2_n_0\
    );
\v_count[9]_i_3\: unisim.vcomponents.LUT2
    generic map(
      INIT => X"B"
    )
        port map (
      I0 => \^q\(7),
      I1 => \^q\(10),
      O => \v_count[9]_i_3_n_0\
    );
\v_count[9]_i_4\: unisim.vcomponents.LUT4
    generic map(
      INIT => X"7FFF"
    )
        port map (
      I0 => \^v_count_reg[9]_0\(3),
      I1 => \^v_count_reg[9]_0\(0),
      I2 => \^v_count_reg[9]_0\(2),
      I3 => \^v_count_reg[9]_0\(5),
      O => \v_count[9]_i_4_n_0\
    );
\v_count_reg[0]\: unisim.vcomponents.FDSE
    generic map(
      INIT => '0'
    )
        port map (
      C => pixel_clk_i,
      CE => v_count(0),
      D => \v_count[0]_i_1_n_0\,
      Q => \^v_count_reg[9]_0\(0),
      S => rst_i
    );
\v_count_reg[1]\: unisim.vcomponents.FDRE
    generic map(
      INIT => '0'
    )
        port map (
      C => pixel_clk_i,
      CE => v_count(0),
      D => \v_count[1]_i_1_n_0\,
      Q => \^v_count_reg[9]_0\(1),
      R => rst_i
    );
\v_count_reg[2]\: unisim.vcomponents.FDSE
    generic map(
      INIT => '0'
    )
        port map (
      C => pixel_clk_i,
      CE => v_count(0),
      D => \v_count[2]_i_1_n_0\,
      Q => \^v_count_reg[9]_0\(2),
      S => rst_i
    );
\v_count_reg[3]\: unisim.vcomponents.FDSE
    generic map(
      INIT => '0'
    )
        port map (
      C => pixel_clk_i,
      CE => v_count(0),
      D => \v_count[3]_i_1_n_0\,
      Q => \^v_count_reg[9]_0\(3),
      S => rst_i
    );
\v_count_reg[4]\: unisim.vcomponents.FDRE
    generic map(
      INIT => '0'
    )
        port map (
      C => pixel_clk_i,
      CE => v_count(0),
      D => \v_count[4]_i_1_n_0\,
      Q => \^v_count_reg[9]_0\(4),
      R => rst_i
    );
\v_count_reg[5]\: unisim.vcomponents.FDSE
    generic map(
      INIT => '0'
    )
        port map (
      C => pixel_clk_i,
      CE => v_count(0),
      D => \v_count[5]_i_1_n_0\,
      Q => \^v_count_reg[9]_0\(5),
      S => rst_i
    );
\v_count_reg[6]\: unisim.vcomponents.FDSE
    generic map(
      INIT => '0'
    )
        port map (
      C => pixel_clk_i,
      CE => v_count(0),
      D => \v_count[6]_i_1_n_0\,
      Q => \^v_count_reg[9]_0\(6),
      S => rst_i
    );
\v_count_reg[7]\: unisim.vcomponents.FDSE
    generic map(
      INIT => '0'
    )
        port map (
      C => pixel_clk_i,
      CE => v_count(0),
      D => \v_count[7]_i_1_n_0\,
      Q => \^v_count_reg[9]_0\(7),
      S => rst_i
    );
\v_count_reg[8]\: unisim.vcomponents.FDRE
    generic map(
      INIT => '0'
    )
        port map (
      C => pixel_clk_i,
      CE => v_count(0),
      D => \v_count[8]_i_1_n_0\,
      Q => \^v_count_reg[9]_0\(8),
      R => rst_i
    );
\v_count_reg[9]\: unisim.vcomponents.FDSE
    generic map(
      INIT => '0'
    )
        port map (
      C => pixel_clk_i,
      CE => v_count(0),
      D => \v_count[9]_i_2_n_0\,
      Q => \^v_count_reg[9]_0\(9),
      S => rst_i
    );
vblank_o_INST_0: unisim.vcomponents.LUT6
    generic map(
      INIT => X"FFFF000088800000"
    )
        port map (
      I0 => \^v_count_reg[9]_0\(7),
      I1 => \^v_count_reg[9]_0\(6),
      I2 => \^v_count_reg[9]_0\(4),
      I3 => \^v_count_reg[9]_0\(5),
      I4 => \^v_count_reg[9]_0\(9),
      I5 => \^v_count_reg[9]_0\(8),
      O => vblank_o
    );
vsync_o_INST_0: unisim.vcomponents.LUT6
    generic map(
      INIT => X"000200FF00020002"
    )
        port map (
      I0 => vsync_o_INST_0_i_1_n_0,
      I1 => \^v_count_reg[9]_0\(5),
      I2 => \^v_count_reg[9]_0\(3),
      I3 => vsync_o_INST_0_i_2_n_0,
      I4 => \^v_count_reg[9]_0\(1),
      I5 => vsync_o_INST_0_i_3_n_0,
      O => vsync_o
    );
vsync_o_INST_0_i_1: unisim.vcomponents.LUT4
    generic map(
      INIT => X"E000"
    )
        port map (
      I0 => \^v_count_reg[9]_0\(1),
      I1 => \^v_count_reg[9]_0\(0),
      I2 => \^v_count_reg[9]_0\(2),
      I3 => \^v_count_reg[9]_0\(4),
      O => vsync_o_INST_0_i_1_n_0
    );
vsync_o_INST_0_i_2: unisim.vcomponents.LUT4
    generic map(
      INIT => X"FF7F"
    )
        port map (
      I0 => \^v_count_reg[9]_0\(9),
      I1 => \^v_count_reg[9]_0\(6),
      I2 => \^v_count_reg[9]_0\(7),
      I3 => \^v_count_reg[9]_0\(8),
      O => vsync_o_INST_0_i_2_n_0
    );
vsync_o_INST_0_i_3: unisim.vcomponents.LUT4
    generic map(
      INIT => X"0400"
    )
        port map (
      I0 => \^v_count_reg[9]_0\(2),
      I1 => \^v_count_reg[9]_0\(3),
      I2 => \^v_count_reg[9]_0\(5),
      I3 => \^v_count_reg[9]_0\(4),
      O => vsync_o_INST_0_i_3_n_0
    );
end STRUCTURE;
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
library UNISIM;
use UNISIM.VCOMPONENTS.ALL;
entity system_design_video_timing_0_0 is
  port (
    pixel_clk_i : in STD_LOGIC;
    rst_i : in STD_LOGIC;
    pixel_x_o : out STD_LOGIC_VECTOR ( 11 downto 0 );
    pixel_y_o : out STD_LOGIC_VECTOR ( 10 downto 0 );
    hsync_o : out STD_LOGIC;
    hblank_o : out STD_LOGIC;
    vsync_o : out STD_LOGIC;
    vblank_o : out STD_LOGIC;
    active_o : out STD_LOGIC;
    field_o : out STD_LOGIC
  );
  attribute NotValidForBitStream : boolean;
  attribute NotValidForBitStream of system_design_video_timing_0_0 : entity is true;
  attribute CHECK_LICENSE_TYPE : string;
  attribute CHECK_LICENSE_TYPE of system_design_video_timing_0_0 : entity is "system_design_video_timing_0_0,video_timing,{}";
  attribute DowngradeIPIdentifiedWarnings : string;
  attribute DowngradeIPIdentifiedWarnings of system_design_video_timing_0_0 : entity is "yes";
  attribute IP_DEFINITION_SOURCE : string;
  attribute IP_DEFINITION_SOURCE of system_design_video_timing_0_0 : entity is "module_ref";
  attribute X_CORE_INFO : string;
  attribute X_CORE_INFO of system_design_video_timing_0_0 : entity is "video_timing,Vivado 2026.1";
end system_design_video_timing_0_0;

architecture STRUCTURE of system_design_video_timing_0_0 is
  signal \<const0>\ : STD_LOGIC;
  signal \^pixel_x_o\ : STD_LOGIC_VECTOR ( 10 downto 0 );
  signal \^pixel_y_o\ : STD_LOGIC_VECTOR ( 9 downto 0 );
begin
  field_o <= \<const0>\;
  pixel_x_o(11) <= \<const0>\;
  pixel_x_o(10 downto 0) <= \^pixel_x_o\(10 downto 0);
  pixel_y_o(10) <= \<const0>\;
  pixel_y_o(9 downto 0) <= \^pixel_y_o\(9 downto 0);
GND: unisim.vcomponents.GND
     port map (
      G => \<const0>\
    );
inst: entity work.system_design_video_timing_0_0_video_timing
     port map (
      Q(10 downto 0) => \^pixel_x_o\(10 downto 0),
      active_o => active_o,
      hblank_o => hblank_o,
      hsync_o => hsync_o,
      pixel_clk_i => pixel_clk_i,
      rst_i => rst_i,
      \v_count_reg[9]_0\(9 downto 0) => \^pixel_y_o\(9 downto 0),
      vblank_o => vblank_o,
      vsync_o => vsync_o
    );
end STRUCTURE;
