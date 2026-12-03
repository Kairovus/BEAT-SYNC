-- Copyright 1986-2022 Xilinx, Inc. All Rights Reserved.
-- Copyright 2022-2026 Advanced Micro Devices, Inc. All Rights Reserved.
-- --------------------------------------------------------------------------------
-- Tool Version: Vivado v.2026.1 (win64) Build 6511674 Tue Jun 16 11:02:23 MDT 2026
-- Date        : Thu Dec  3 09:07:45 2026
-- Host        : LAPTOP-Bahari running 64-bit major release  (build 9200)
-- Command     : write_vhdl -force -mode funcsim
--               d:/Sekola/UIsemester3/PSD/BEAT-SYNC/BEAT-SYNC.gen/sources_1/bd/system_design/ip/system_design_test_pattern_0_0/system_design_test_pattern_0_0_sim_netlist.vhdl
-- Design      : system_design_test_pattern_0_0
-- Purpose     : This VHDL netlist is a functional simulation representation of the design and should not be modified or
--               synthesized. This netlist cannot be used for SDF annotated simulation.
-- Device      : xc7z010clg400-1
-- --------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
library UNISIM;
use UNISIM.VCOMPONENTS.ALL;
entity system_design_test_pattern_0_0_test_pattern is
  port (
    rgb_o : out STD_LOGIC_VECTOR ( 2 downto 0 );
    pixel_x_i : in STD_LOGIC_VECTOR ( 11 downto 0 );
    pixel_y_i : in STD_LOGIC_VECTOR ( 6 downto 0 );
    active_i : in STD_LOGIC
  );
  attribute ORIG_REF_NAME : string;
  attribute ORIG_REF_NAME of system_design_test_pattern_0_0_test_pattern : entity is "test_pattern";
end system_design_test_pattern_0_0_test_pattern;

architecture STRUCTURE of system_design_test_pattern_0_0_test_pattern is
  signal \red1__0_carry__0_i_1_n_0\ : STD_LOGIC;
  signal \red1__0_carry__0_i_2_n_0\ : STD_LOGIC;
  signal \red1__0_carry__0_i_3_n_0\ : STD_LOGIC;
  signal \red1__0_carry__0_i_4_n_0\ : STD_LOGIC;
  signal \red1__0_carry__0_i_5_n_0\ : STD_LOGIC;
  signal \red1__0_carry__0_i_6_n_0\ : STD_LOGIC;
  signal \red1__0_carry__0_i_7_n_0\ : STD_LOGIC;
  signal \red1__0_carry__0_i_8_n_0\ : STD_LOGIC;
  signal \red1__0_carry__0_n_0\ : STD_LOGIC;
  signal \red1__0_carry__0_n_1\ : STD_LOGIC;
  signal \red1__0_carry__0_n_2\ : STD_LOGIC;
  signal \red1__0_carry__0_n_3\ : STD_LOGIC;
  signal \red1__0_carry__1_i_1_n_0\ : STD_LOGIC;
  signal \red1__0_carry__1_i_2_n_0\ : STD_LOGIC;
  signal \red1__0_carry__1_i_3_n_0\ : STD_LOGIC;
  signal \red1__0_carry__1_i_4_n_0\ : STD_LOGIC;
  signal \red1__0_carry__1_i_5_n_0\ : STD_LOGIC;
  signal \red1__0_carry__1_i_6_n_0\ : STD_LOGIC;
  signal \red1__0_carry__1_i_7_n_0\ : STD_LOGIC;
  signal \red1__0_carry__1_i_8_n_0\ : STD_LOGIC;
  signal \red1__0_carry__1_n_0\ : STD_LOGIC;
  signal \red1__0_carry__1_n_1\ : STD_LOGIC;
  signal \red1__0_carry__1_n_2\ : STD_LOGIC;
  signal \red1__0_carry__1_n_3\ : STD_LOGIC;
  signal \red1__0_carry__1_n_4\ : STD_LOGIC;
  signal \red1__0_carry__1_n_5\ : STD_LOGIC;
  signal \red1__0_carry__1_n_6\ : STD_LOGIC;
  signal \red1__0_carry__2_i_1_n_0\ : STD_LOGIC;
  signal \red1__0_carry__2_i_2_n_0\ : STD_LOGIC;
  signal \red1__0_carry__2_i_3_n_0\ : STD_LOGIC;
  signal \red1__0_carry__2_n_3\ : STD_LOGIC;
  signal \red1__0_carry__2_n_6\ : STD_LOGIC;
  signal \red1__0_carry__2_n_7\ : STD_LOGIC;
  signal \red1__0_carry_i_1_n_0\ : STD_LOGIC;
  signal \red1__0_carry_i_2_n_0\ : STD_LOGIC;
  signal \red1__0_carry_i_3_n_0\ : STD_LOGIC;
  signal \red1__0_carry_i_4_n_0\ : STD_LOGIC;
  signal \red1__0_carry_i_5_n_0\ : STD_LOGIC;
  signal \red1__0_carry_i_6_n_0\ : STD_LOGIC;
  signal \red1__0_carry_i_7_n_0\ : STD_LOGIC;
  signal \red1__0_carry_n_0\ : STD_LOGIC;
  signal \red1__0_carry_n_1\ : STD_LOGIC;
  signal \red1__0_carry_n_2\ : STD_LOGIC;
  signal \red1__0_carry_n_3\ : STD_LOGIC;
  signal \red1__31_carry__0_i_1_n_0\ : STD_LOGIC;
  signal \red1__31_carry__0_i_2_n_0\ : STD_LOGIC;
  signal \red1__31_carry__0_i_3_n_0\ : STD_LOGIC;
  signal \red1__31_carry__0_i_4_n_0\ : STD_LOGIC;
  signal \red1__31_carry__0_i_5_n_0\ : STD_LOGIC;
  signal \red1__31_carry__0_i_6_n_0\ : STD_LOGIC;
  signal \red1__31_carry__0_i_7_n_0\ : STD_LOGIC;
  signal \red1__31_carry__0_i_8_n_0\ : STD_LOGIC;
  signal \red1__31_carry__0_i_9_n_0\ : STD_LOGIC;
  signal \red1__31_carry__0_n_1\ : STD_LOGIC;
  signal \red1__31_carry__0_n_2\ : STD_LOGIC;
  signal \red1__31_carry__0_n_3\ : STD_LOGIC;
  signal \red1__31_carry_i_1_n_0\ : STD_LOGIC;
  signal \red1__31_carry_i_2_n_0\ : STD_LOGIC;
  signal \red1__31_carry_i_3_n_0\ : STD_LOGIC;
  signal \red1__31_carry_i_4_n_0\ : STD_LOGIC;
  signal \red1__31_carry_i_5_n_0\ : STD_LOGIC;
  signal \red1__31_carry_i_6_n_0\ : STD_LOGIC;
  signal \red1__31_carry_i_7_n_0\ : STD_LOGIC;
  signal \red1__31_carry_n_0\ : STD_LOGIC;
  signal \red1__31_carry_n_1\ : STD_LOGIC;
  signal \red1__31_carry_n_2\ : STD_LOGIC;
  signal \red1__31_carry_n_3\ : STD_LOGIC;
  signal \rgb_o[0]_INST_0_i_1_n_0\ : STD_LOGIC;
  signal \rgb_o[16]_INST_0_i_1_n_0\ : STD_LOGIC;
  signal \rgb_o[16]_INST_0_i_2_n_0\ : STD_LOGIC;
  signal \rgb_o[16]_INST_0_i_3_n_0\ : STD_LOGIC;
  signal \rgb_o[16]_INST_0_i_4_n_0\ : STD_LOGIC;
  signal \rgb_o[16]_INST_0_i_5_n_0\ : STD_LOGIC;
  signal \rgb_o[16]_INST_0_i_6_n_0\ : STD_LOGIC;
  signal \rgb_o[16]_INST_0_i_7_n_0\ : STD_LOGIC;
  signal \rgb_o[16]_INST_0_i_8_n_0\ : STD_LOGIC;
  signal \rgb_o[8]_INST_0_i_1_n_0\ : STD_LOGIC;
  signal \NLW_red1__0_carry_O_UNCONNECTED\ : STD_LOGIC_VECTOR ( 3 downto 0 );
  signal \NLW_red1__0_carry__0_O_UNCONNECTED\ : STD_LOGIC_VECTOR ( 3 downto 0 );
  signal \NLW_red1__0_carry__1_O_UNCONNECTED\ : STD_LOGIC_VECTOR ( 0 to 0 );
  signal \NLW_red1__0_carry__2_CO_UNCONNECTED\ : STD_LOGIC_VECTOR ( 3 downto 1 );
  signal \NLW_red1__0_carry__2_O_UNCONNECTED\ : STD_LOGIC_VECTOR ( 3 downto 2 );
  signal \NLW_red1__31_carry_O_UNCONNECTED\ : STD_LOGIC_VECTOR ( 3 downto 0 );
  signal \NLW_red1__31_carry__0_CO_UNCONNECTED\ : STD_LOGIC_VECTOR ( 3 to 3 );
  signal \NLW_red1__31_carry__0_O_UNCONNECTED\ : STD_LOGIC_VECTOR ( 3 downto 0 );
  attribute ADDER_THRESHOLD : integer;
  attribute ADDER_THRESHOLD of \red1__0_carry\ : label is 35;
  attribute ADDER_THRESHOLD of \red1__0_carry__0\ : label is 35;
  attribute ADDER_THRESHOLD of \red1__0_carry__1\ : label is 35;
  attribute ADDER_THRESHOLD of \red1__0_carry__2\ : label is 35;
  attribute ADDER_THRESHOLD of \red1__31_carry\ : label is 35;
  attribute ADDER_THRESHOLD of \red1__31_carry__0\ : label is 35;
  attribute SOFT_HLUTNM : string;
  attribute SOFT_HLUTNM of \red1__31_carry__0_i_9\ : label is "soft_lutpair1";
  attribute SOFT_HLUTNM of \rgb_o[0]_INST_0_i_1\ : label is "soft_lutpair2";
  attribute SOFT_HLUTNM of \rgb_o[16]_INST_0_i_2\ : label is "soft_lutpair1";
  attribute SOFT_HLUTNM of \rgb_o[16]_INST_0_i_3\ : label is "soft_lutpair2";
  attribute SOFT_HLUTNM of \rgb_o[16]_INST_0_i_6\ : label is "soft_lutpair0";
  attribute SOFT_HLUTNM of \rgb_o[8]_INST_0_i_1\ : label is "soft_lutpair0";
begin
\red1__0_carry\: unisim.vcomponents.CARRY4
     port map (
      CI => '0',
      CO(3) => \red1__0_carry_n_0\,
      CO(2) => \red1__0_carry_n_1\,
      CO(1) => \red1__0_carry_n_2\,
      CO(0) => \red1__0_carry_n_3\,
      CYINIT => '0',
      DI(3) => \red1__0_carry_i_1_n_0\,
      DI(2) => \red1__0_carry_i_2_n_0\,
      DI(1) => \red1__0_carry_i_3_n_0\,
      DI(0) => '0',
      O(3 downto 0) => \NLW_red1__0_carry_O_UNCONNECTED\(3 downto 0),
      S(3) => \red1__0_carry_i_4_n_0\,
      S(2) => \red1__0_carry_i_5_n_0\,
      S(1) => \red1__0_carry_i_6_n_0\,
      S(0) => \red1__0_carry_i_7_n_0\
    );
\red1__0_carry__0\: unisim.vcomponents.CARRY4
     port map (
      CI => \red1__0_carry_n_0\,
      CO(3) => \red1__0_carry__0_n_0\,
      CO(2) => \red1__0_carry__0_n_1\,
      CO(1) => \red1__0_carry__0_n_2\,
      CO(0) => \red1__0_carry__0_n_3\,
      CYINIT => '0',
      DI(3) => \red1__0_carry__0_i_1_n_0\,
      DI(2) => \red1__0_carry__0_i_2_n_0\,
      DI(1) => \red1__0_carry__0_i_3_n_0\,
      DI(0) => \red1__0_carry__0_i_4_n_0\,
      O(3 downto 0) => \NLW_red1__0_carry__0_O_UNCONNECTED\(3 downto 0),
      S(3) => \red1__0_carry__0_i_5_n_0\,
      S(2) => \red1__0_carry__0_i_6_n_0\,
      S(1) => \red1__0_carry__0_i_7_n_0\,
      S(0) => \red1__0_carry__0_i_8_n_0\
    );
\red1__0_carry__0_i_1\: unisim.vcomponents.LUT3
    generic map(
      INIT => X"B2"
    )
        port map (
      I0 => pixel_x_i(9),
      I1 => pixel_x_i(6),
      I2 => pixel_x_i(4),
      O => \red1__0_carry__0_i_1_n_0\
    );
\red1__0_carry__0_i_2\: unisim.vcomponents.LUT3
    generic map(
      INIT => X"B2"
    )
        port map (
      I0 => pixel_x_i(8),
      I1 => pixel_x_i(5),
      I2 => pixel_x_i(3),
      O => \red1__0_carry__0_i_2_n_0\
    );
\red1__0_carry__0_i_3\: unisim.vcomponents.LUT3
    generic map(
      INIT => X"B2"
    )
        port map (
      I0 => pixel_x_i(7),
      I1 => pixel_x_i(4),
      I2 => pixel_x_i(2),
      O => \red1__0_carry__0_i_3_n_0\
    );
\red1__0_carry__0_i_4\: unisim.vcomponents.LUT3
    generic map(
      INIT => X"B2"
    )
        port map (
      I0 => pixel_x_i(6),
      I1 => pixel_x_i(3),
      I2 => pixel_x_i(1),
      O => \red1__0_carry__0_i_4_n_0\
    );
\red1__0_carry__0_i_5\: unisim.vcomponents.LUT6
    generic map(
      INIT => X"B24D4DB24DB2B24D"
    )
        port map (
      I0 => pixel_x_i(4),
      I1 => pixel_x_i(6),
      I2 => pixel_x_i(9),
      I3 => pixel_x_i(5),
      I4 => pixel_x_i(7),
      I5 => pixel_x_i(10),
      O => \red1__0_carry__0_i_5_n_0\
    );
\red1__0_carry__0_i_6\: unisim.vcomponents.LUT6
    generic map(
      INIT => X"B24D4DB24DB2B24D"
    )
        port map (
      I0 => pixel_x_i(3),
      I1 => pixel_x_i(5),
      I2 => pixel_x_i(8),
      I3 => pixel_x_i(4),
      I4 => pixel_x_i(6),
      I5 => pixel_x_i(9),
      O => \red1__0_carry__0_i_6_n_0\
    );
\red1__0_carry__0_i_7\: unisim.vcomponents.LUT6
    generic map(
      INIT => X"B24D4DB24DB2B24D"
    )
        port map (
      I0 => pixel_x_i(2),
      I1 => pixel_x_i(4),
      I2 => pixel_x_i(7),
      I3 => pixel_x_i(3),
      I4 => pixel_x_i(5),
      I5 => pixel_x_i(8),
      O => \red1__0_carry__0_i_7_n_0\
    );
\red1__0_carry__0_i_8\: unisim.vcomponents.LUT6
    generic map(
      INIT => X"B24D4DB24DB2B24D"
    )
        port map (
      I0 => pixel_x_i(1),
      I1 => pixel_x_i(3),
      I2 => pixel_x_i(6),
      I3 => pixel_x_i(2),
      I4 => pixel_x_i(4),
      I5 => pixel_x_i(7),
      O => \red1__0_carry__0_i_8_n_0\
    );
\red1__0_carry__1\: unisim.vcomponents.CARRY4
     port map (
      CI => \red1__0_carry__0_n_0\,
      CO(3) => \red1__0_carry__1_n_0\,
      CO(2) => \red1__0_carry__1_n_1\,
      CO(1) => \red1__0_carry__1_n_2\,
      CO(0) => \red1__0_carry__1_n_3\,
      CYINIT => '0',
      DI(3) => \red1__0_carry__1_i_1_n_0\,
      DI(2) => \red1__0_carry__1_i_2_n_0\,
      DI(1) => \red1__0_carry__1_i_3_n_0\,
      DI(0) => \red1__0_carry__1_i_4_n_0\,
      O(3) => \red1__0_carry__1_n_4\,
      O(2) => \red1__0_carry__1_n_5\,
      O(1) => \red1__0_carry__1_n_6\,
      O(0) => \NLW_red1__0_carry__1_O_UNCONNECTED\(0),
      S(3) => \red1__0_carry__1_i_5_n_0\,
      S(2) => \red1__0_carry__1_i_6_n_0\,
      S(1) => \red1__0_carry__1_i_7_n_0\,
      S(0) => \red1__0_carry__1_i_8_n_0\
    );
\red1__0_carry__1_i_1\: unisim.vcomponents.LUT2
    generic map(
      INIT => X"2"
    )
        port map (
      I0 => pixel_x_i(8),
      I1 => pixel_x_i(10),
      O => \red1__0_carry__1_i_1_n_0\
    );
\red1__0_carry__1_i_2\: unisim.vcomponents.LUT2
    generic map(
      INIT => X"2"
    )
        port map (
      I0 => pixel_x_i(7),
      I1 => pixel_x_i(9),
      O => \red1__0_carry__1_i_2_n_0\
    );
\red1__0_carry__1_i_3\: unisim.vcomponents.LUT3
    generic map(
      INIT => X"B2"
    )
        port map (
      I0 => pixel_x_i(11),
      I1 => pixel_x_i(8),
      I2 => pixel_x_i(6),
      O => \red1__0_carry__1_i_3_n_0\
    );
\red1__0_carry__1_i_4\: unisim.vcomponents.LUT3
    generic map(
      INIT => X"B2"
    )
        port map (
      I0 => pixel_x_i(10),
      I1 => pixel_x_i(7),
      I2 => pixel_x_i(5),
      O => \red1__0_carry__1_i_4_n_0\
    );
\red1__0_carry__1_i_5\: unisim.vcomponents.LUT4
    generic map(
      INIT => X"B44B"
    )
        port map (
      I0 => pixel_x_i(10),
      I1 => pixel_x_i(8),
      I2 => pixel_x_i(11),
      I3 => pixel_x_i(9),
      O => \red1__0_carry__1_i_5_n_0\
    );
\red1__0_carry__1_i_6\: unisim.vcomponents.LUT4
    generic map(
      INIT => X"B44B"
    )
        port map (
      I0 => pixel_x_i(9),
      I1 => pixel_x_i(7),
      I2 => pixel_x_i(10),
      I3 => pixel_x_i(8),
      O => \red1__0_carry__1_i_6_n_0\
    );
\red1__0_carry__1_i_7\: unisim.vcomponents.LUT5
    generic map(
      INIT => X"4DB2B24D"
    )
        port map (
      I0 => pixel_x_i(6),
      I1 => pixel_x_i(8),
      I2 => pixel_x_i(11),
      I3 => pixel_x_i(9),
      I4 => pixel_x_i(7),
      O => \red1__0_carry__1_i_7_n_0\
    );
\red1__0_carry__1_i_8\: unisim.vcomponents.LUT6
    generic map(
      INIT => X"B24D4DB24DB2B24D"
    )
        port map (
      I0 => pixel_x_i(5),
      I1 => pixel_x_i(7),
      I2 => pixel_x_i(10),
      I3 => pixel_x_i(6),
      I4 => pixel_x_i(8),
      I5 => pixel_x_i(11),
      O => \red1__0_carry__1_i_8_n_0\
    );
\red1__0_carry__2\: unisim.vcomponents.CARRY4
     port map (
      CI => \red1__0_carry__1_n_0\,
      CO(3 downto 1) => \NLW_red1__0_carry__2_CO_UNCONNECTED\(3 downto 1),
      CO(0) => \red1__0_carry__2_n_3\,
      CYINIT => '0',
      DI(3 downto 1) => B"000",
      DI(0) => \red1__0_carry__2_i_1_n_0\,
      O(3 downto 2) => \NLW_red1__0_carry__2_O_UNCONNECTED\(3 downto 2),
      O(1) => \red1__0_carry__2_n_6\,
      O(0) => \red1__0_carry__2_n_7\,
      S(3 downto 2) => B"00",
      S(1) => \red1__0_carry__2_i_2_n_0\,
      S(0) => \red1__0_carry__2_i_3_n_0\
    );
\red1__0_carry__2_i_1\: unisim.vcomponents.LUT2
    generic map(
      INIT => X"2"
    )
        port map (
      I0 => pixel_x_i(9),
      I1 => pixel_x_i(11),
      O => \red1__0_carry__2_i_1_n_0\
    );
\red1__0_carry__2_i_2\: unisim.vcomponents.LUT2
    generic map(
      INIT => X"9"
    )
        port map (
      I0 => pixel_x_i(10),
      I1 => pixel_x_i(11),
      O => \red1__0_carry__2_i_2_n_0\
    );
\red1__0_carry__2_i_3\: unisim.vcomponents.LUT3
    generic map(
      INIT => X"4B"
    )
        port map (
      I0 => pixel_x_i(11),
      I1 => pixel_x_i(9),
      I2 => pixel_x_i(10),
      O => \red1__0_carry__2_i_3_n_0\
    );
\red1__0_carry_i_1\: unisim.vcomponents.LUT3
    generic map(
      INIT => X"B2"
    )
        port map (
      I0 => pixel_x_i(5),
      I1 => pixel_x_i(2),
      I2 => pixel_x_i(0),
      O => \red1__0_carry_i_1_n_0\
    );
\red1__0_carry_i_2\: unisim.vcomponents.LUT3
    generic map(
      INIT => X"69"
    )
        port map (
      I0 => pixel_x_i(5),
      I1 => pixel_x_i(2),
      I2 => pixel_x_i(0),
      O => \red1__0_carry_i_2_n_0\
    );
\red1__0_carry_i_3\: unisim.vcomponents.LUT2
    generic map(
      INIT => X"B"
    )
        port map (
      I0 => pixel_x_i(3),
      I1 => pixel_x_i(0),
      O => \red1__0_carry_i_3_n_0\
    );
\red1__0_carry_i_4\: unisim.vcomponents.LUT6
    generic map(
      INIT => X"B24D4DB24DB2B24D"
    )
        port map (
      I0 => pixel_x_i(0),
      I1 => pixel_x_i(2),
      I2 => pixel_x_i(5),
      I3 => pixel_x_i(1),
      I4 => pixel_x_i(3),
      I5 => pixel_x_i(6),
      O => \red1__0_carry_i_4_n_0\
    );
\red1__0_carry_i_5\: unisim.vcomponents.LUT5
    generic map(
      INIT => X"69966969"
    )
        port map (
      I0 => pixel_x_i(0),
      I1 => pixel_x_i(2),
      I2 => pixel_x_i(5),
      I3 => pixel_x_i(1),
      I4 => pixel_x_i(4),
      O => \red1__0_carry_i_5_n_0\
    );
\red1__0_carry_i_6\: unisim.vcomponents.LUT4
    generic map(
      INIT => X"2DD2"
    )
        port map (
      I0 => pixel_x_i(0),
      I1 => pixel_x_i(3),
      I2 => pixel_x_i(4),
      I3 => pixel_x_i(1),
      O => \red1__0_carry_i_6_n_0\
    );
\red1__0_carry_i_7\: unisim.vcomponents.LUT2
    generic map(
      INIT => X"6"
    )
        port map (
      I0 => pixel_x_i(3),
      I1 => pixel_x_i(0),
      O => \red1__0_carry_i_7_n_0\
    );
\red1__31_carry\: unisim.vcomponents.CARRY4
     port map (
      CI => '0',
      CO(3) => \red1__31_carry_n_0\,
      CO(2) => \red1__31_carry_n_1\,
      CO(1) => \red1__31_carry_n_2\,
      CO(0) => \red1__31_carry_n_3\,
      CYINIT => '0',
      DI(3) => \red1__31_carry_i_1_n_0\,
      DI(2) => \red1__31_carry_i_2_n_0\,
      DI(1) => \red1__31_carry_i_3_n_0\,
      DI(0) => '0',
      O(3 downto 0) => \NLW_red1__31_carry_O_UNCONNECTED\(3 downto 0),
      S(3) => \red1__31_carry_i_4_n_0\,
      S(2) => \red1__31_carry_i_5_n_0\,
      S(1) => \red1__31_carry_i_6_n_0\,
      S(0) => \red1__31_carry_i_7_n_0\
    );
\red1__31_carry__0\: unisim.vcomponents.CARRY4
     port map (
      CI => \red1__31_carry_n_0\,
      CO(3) => \NLW_red1__31_carry__0_CO_UNCONNECTED\(3),
      CO(2) => \red1__31_carry__0_n_1\,
      CO(1) => \red1__31_carry__0_n_2\,
      CO(0) => \red1__31_carry__0_n_3\,
      CYINIT => '0',
      DI(3) => '0',
      DI(2) => \red1__31_carry__0_i_1_n_0\,
      DI(1) => \red1__31_carry__0_i_2_n_0\,
      DI(0) => \red1__31_carry__0_i_3_n_0\,
      O(3 downto 0) => \NLW_red1__31_carry__0_O_UNCONNECTED\(3 downto 0),
      S(3) => '0',
      S(2) => \red1__31_carry__0_i_4_n_0\,
      S(1) => \red1__31_carry__0_i_5_n_0\,
      S(0) => \red1__31_carry__0_i_6_n_0\
    );
\red1__31_carry__0_i_1\: unisim.vcomponents.LUT6
    generic map(
      INIT => X"000000000717E0C0"
    )
        port map (
      I0 => \red1__0_carry__1_n_5\,
      I1 => \red1__0_carry__2_n_6\,
      I2 => \red1__0_carry__1_n_4\,
      I3 => \red1__0_carry__1_n_6\,
      I4 => \red1__0_carry__2_n_7\,
      I5 => pixel_x_i(10),
      O => \red1__31_carry__0_i_1_n_0\
    );
\red1__31_carry__0_i_2\: unisim.vcomponents.LUT6
    generic map(
      INIT => X"4551411110041444"
    )
        port map (
      I0 => pixel_x_i(9),
      I1 => \red1__0_carry__1_n_4\,
      I2 => \red1__0_carry__2_n_7\,
      I3 => \red1__0_carry__1_n_5\,
      I4 => \red1__0_carry__1_n_6\,
      I5 => \red1__0_carry__2_n_6\,
      O => \red1__31_carry__0_i_2_n_0\
    );
\red1__31_carry__0_i_3\: unisim.vcomponents.LUT5
    generic map(
      INIT => X"00009666"
    )
        port map (
      I0 => \red1__0_carry__2_n_7\,
      I1 => \red1__0_carry__1_n_5\,
      I2 => \red1__0_carry__1_n_4\,
      I3 => \red1__0_carry__1_n_6\,
      I4 => pixel_x_i(8),
      O => \red1__31_carry__0_i_3_n_0\
    );
\red1__31_carry__0_i_4\: unisim.vcomponents.LUT2
    generic map(
      INIT => X"6"
    )
        port map (
      I0 => \red1__31_carry__0_i_1_n_0\,
      I1 => \red1__31_carry__0_i_7_n_0\,
      O => \red1__31_carry__0_i_4_n_0\
    );
\red1__31_carry__0_i_5\: unisim.vcomponents.LUT2
    generic map(
      INIT => X"6"
    )
        port map (
      I0 => \red1__31_carry__0_i_2_n_0\,
      I1 => \red1__31_carry__0_i_8_n_0\,
      O => \red1__31_carry__0_i_5_n_0\
    );
\red1__31_carry__0_i_6\: unisim.vcomponents.LUT6
    generic map(
      INIT => X"4F2525B0B0DADA4F"
    )
        port map (
      I0 => pixel_x_i(8),
      I1 => \red1__0_carry__1_n_6\,
      I2 => \red1__0_carry__1_n_4\,
      I3 => \red1__0_carry__2_n_7\,
      I4 => \red1__0_carry__1_n_5\,
      I5 => \red1__31_carry__0_i_9_n_0\,
      O => \red1__31_carry__0_i_6_n_0\
    );
\red1__31_carry__0_i_7\: unisim.vcomponents.LUT6
    generic map(
      INIT => X"0FE15A0FF00FF00F"
    )
        port map (
      I0 => \red1__0_carry__1_n_5\,
      I1 => \red1__0_carry__1_n_6\,
      I2 => pixel_x_i(11),
      I3 => \red1__0_carry__2_n_6\,
      I4 => \red1__0_carry__1_n_4\,
      I5 => \red1__0_carry__2_n_7\,
      O => \red1__31_carry__0_i_7_n_0\
    );
\red1__31_carry__0_i_8\: unisim.vcomponents.LUT6
    generic map(
      INIT => X"6655659966995999"
    )
        port map (
      I0 => pixel_x_i(10),
      I1 => \red1__0_carry__2_n_7\,
      I2 => \red1__0_carry__1_n_6\,
      I3 => \red1__0_carry__1_n_4\,
      I4 => \red1__0_carry__2_n_6\,
      I5 => \red1__0_carry__1_n_5\,
      O => \red1__31_carry__0_i_8_n_0\
    );
\red1__31_carry__0_i_9\: unisim.vcomponents.LUT2
    generic map(
      INIT => X"6"
    )
        port map (
      I0 => \red1__0_carry__2_n_6\,
      I1 => pixel_x_i(9),
      O => \red1__31_carry__0_i_9_n_0\
    );
\red1__31_carry_i_1\: unisim.vcomponents.LUT3
    generic map(
      INIT => X"6F"
    )
        port map (
      I0 => \red1__0_carry__1_n_6\,
      I1 => \red1__0_carry__1_n_4\,
      I2 => pixel_x_i(7),
      O => \red1__31_carry_i_1_n_0\
    );
\red1__31_carry_i_2\: unisim.vcomponents.LUT2
    generic map(
      INIT => X"2"
    )
        port map (
      I0 => \red1__0_carry__1_n_5\,
      I1 => pixel_x_i(6),
      O => \red1__31_carry_i_2_n_0\
    );
\red1__31_carry_i_3\: unisim.vcomponents.LUT2
    generic map(
      INIT => X"B"
    )
        port map (
      I0 => \red1__0_carry__1_n_6\,
      I1 => pixel_x_i(5),
      O => \red1__31_carry_i_3_n_0\
    );
\red1__31_carry_i_4\: unisim.vcomponents.LUT6
    generic map(
      INIT => X"9CC6633963399CC6"
    )
        port map (
      I0 => pixel_x_i(7),
      I1 => pixel_x_i(8),
      I2 => \red1__0_carry__1_n_6\,
      I3 => \red1__0_carry__1_n_4\,
      I4 => \red1__0_carry__1_n_5\,
      I5 => \red1__0_carry__2_n_7\,
      O => \red1__31_carry_i_4_n_0\
    );
\red1__31_carry_i_5\: unisim.vcomponents.LUT5
    generic map(
      INIT => X"B44B4BB4"
    )
        port map (
      I0 => pixel_x_i(6),
      I1 => \red1__0_carry__1_n_5\,
      I2 => pixel_x_i(7),
      I3 => \red1__0_carry__1_n_6\,
      I4 => \red1__0_carry__1_n_4\,
      O => \red1__31_carry_i_5_n_0\
    );
\red1__31_carry_i_6\: unisim.vcomponents.LUT4
    generic map(
      INIT => X"2DD2"
    )
        port map (
      I0 => pixel_x_i(5),
      I1 => \red1__0_carry__1_n_6\,
      I2 => pixel_x_i(6),
      I3 => \red1__0_carry__1_n_5\,
      O => \red1__31_carry_i_6_n_0\
    );
\red1__31_carry_i_7\: unisim.vcomponents.LUT2
    generic map(
      INIT => X"6"
    )
        port map (
      I0 => pixel_x_i(5),
      I1 => \red1__0_carry__1_n_6\,
      O => \red1__31_carry_i_7_n_0\
    );
\rgb_o[0]_INST_0\: unisim.vcomponents.LUT6
    generic map(
      INIT => X"0002000200028000"
    )
        port map (
      I0 => \rgb_o[16]_INST_0_i_4_n_0\,
      I1 => \red1__0_carry__2_n_7\,
      I2 => \red1__0_carry__1_n_4\,
      I3 => \red1__0_carry__2_n_6\,
      I4 => \red1__31_carry__0_n_1\,
      I5 => \rgb_o[0]_INST_0_i_1_n_0\,
      O => rgb_o(0)
    );
\rgb_o[0]_INST_0_i_1\: unisim.vcomponents.LUT2
    generic map(
      INIT => X"7"
    )
        port map (
      I0 => \red1__0_carry__1_n_5\,
      I1 => \red1__0_carry__1_n_6\,
      O => \rgb_o[0]_INST_0_i_1_n_0\
    );
\rgb_o[16]_INST_0\: unisim.vcomponents.LUT6
    generic map(
      INIT => X"FFCCCCCCFF8C8C8C"
    )
        port map (
      I0 => \rgb_o[16]_INST_0_i_1_n_0\,
      I1 => \rgb_o[16]_INST_0_i_2_n_0\,
      I2 => \rgb_o[16]_INST_0_i_3_n_0\,
      I3 => \rgb_o[16]_INST_0_i_4_n_0\,
      I4 => \rgb_o[16]_INST_0_i_5_n_0\,
      I5 => \rgb_o[16]_INST_0_i_6_n_0\,
      O => rgb_o(2)
    );
\rgb_o[16]_INST_0_i_1\: unisim.vcomponents.LUT2
    generic map(
      INIT => X"2"
    )
        port map (
      I0 => \red1__31_carry__0_n_1\,
      I1 => \red1__0_carry__1_n_5\,
      O => \rgb_o[16]_INST_0_i_1_n_0\
    );
\rgb_o[16]_INST_0_i_2\: unisim.vcomponents.LUT3
    generic map(
      INIT => X"10"
    )
        port map (
      I0 => \red1__0_carry__2_n_7\,
      I1 => \red1__0_carry__2_n_6\,
      I2 => \rgb_o[16]_INST_0_i_4_n_0\,
      O => \rgb_o[16]_INST_0_i_2_n_0\
    );
\rgb_o[16]_INST_0_i_3\: unisim.vcomponents.LUT2
    generic map(
      INIT => X"E"
    )
        port map (
      I0 => \red1__0_carry__1_n_5\,
      I1 => \red1__0_carry__1_n_6\,
      O => \rgb_o[16]_INST_0_i_3_n_0\
    );
\rgb_o[16]_INST_0_i_4\: unisim.vcomponents.LUT2
    generic map(
      INIT => X"8"
    )
        port map (
      I0 => \rgb_o[16]_INST_0_i_7_n_0\,
      I1 => \rgb_o[16]_INST_0_i_8_n_0\,
      O => \rgb_o[16]_INST_0_i_4_n_0\
    );
\rgb_o[16]_INST_0_i_5\: unisim.vcomponents.LUT6
    generic map(
      INIT => X"0080000000000000"
    )
        port map (
      I0 => \red1__0_carry__2_n_7\,
      I1 => \red1__0_carry__1_n_4\,
      I2 => \red1__0_carry__2_n_6\,
      I3 => \red1__31_carry__0_n_1\,
      I4 => \red1__0_carry__1_n_5\,
      I5 => \red1__0_carry__1_n_6\,
      O => \rgb_o[16]_INST_0_i_5_n_0\
    );
\rgb_o[16]_INST_0_i_6\: unisim.vcomponents.LUT4
    generic map(
      INIT => X"0040"
    )
        port map (
      I0 => \red1__31_carry__0_n_1\,
      I1 => \red1__0_carry__1_n_5\,
      I2 => \red1__0_carry__1_n_6\,
      I3 => \red1__0_carry__1_n_4\,
      O => \rgb_o[16]_INST_0_i_6_n_0\
    );
\rgb_o[16]_INST_0_i_7\: unisim.vcomponents.LUT6
    generic map(
      INIT => X"0000015500000000"
    )
        port map (
      I0 => pixel_x_i(11),
      I1 => pixel_x_i(9),
      I2 => pixel_x_i(8),
      I3 => pixel_x_i(10),
      I4 => pixel_y_i(6),
      I5 => active_i,
      O => \rgb_o[16]_INST_0_i_7_n_0\
    );
\rgb_o[16]_INST_0_i_8\: unisim.vcomponents.LUT6
    generic map(
      INIT => X"11155555FFFFFFFF"
    )
        port map (
      I0 => pixel_y_i(4),
      I1 => pixel_y_i(3),
      I2 => pixel_y_i(0),
      I3 => pixel_y_i(1),
      I4 => pixel_y_i(2),
      I5 => pixel_y_i(5),
      O => \rgb_o[16]_INST_0_i_8_n_0\
    );
\rgb_o[8]_INST_0\: unisim.vcomponents.LUT6
    generic map(
      INIT => X"F888FF88F888F888"
    )
        port map (
      I0 => \rgb_o[16]_INST_0_i_4_n_0\,
      I1 => \rgb_o[16]_INST_0_i_5_n_0\,
      I2 => \rgb_o[8]_INST_0_i_1_n_0\,
      I3 => \rgb_o[16]_INST_0_i_2_n_0\,
      I4 => \red1__0_carry__1_n_6\,
      I5 => \red1__31_carry__0_n_1\,
      O => rgb_o(1)
    );
\rgb_o[8]_INST_0_i_1\: unisim.vcomponents.LUT4
    generic map(
      INIT => X"0444"
    )
        port map (
      I0 => \red1__31_carry__0_n_1\,
      I1 => \red1__0_carry__1_n_6\,
      I2 => \red1__0_carry__1_n_4\,
      I3 => \red1__0_carry__1_n_5\,
      O => \rgb_o[8]_INST_0_i_1_n_0\
    );
end STRUCTURE;
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
library UNISIM;
use UNISIM.VCOMPONENTS.ALL;
entity system_design_test_pattern_0_0 is
  port (
    pixel_x_i : in STD_LOGIC_VECTOR ( 11 downto 0 );
    pixel_y_i : in STD_LOGIC_VECTOR ( 10 downto 0 );
    hsync_i : in STD_LOGIC;
    vsync_i : in STD_LOGIC;
    active_i : in STD_LOGIC;
    rgb_o : out STD_LOGIC_VECTOR ( 23 downto 0 );
    hsync_o : out STD_LOGIC;
    vsync_o : out STD_LOGIC;
    active_video_o : out STD_LOGIC
  );
  attribute NotValidForBitStream : boolean;
  attribute NotValidForBitStream of system_design_test_pattern_0_0 : entity is true;
  attribute CHECK_LICENSE_TYPE : string;
  attribute CHECK_LICENSE_TYPE of system_design_test_pattern_0_0 : entity is "system_design_test_pattern_0_0,test_pattern,{}";
  attribute DowngradeIPIdentifiedWarnings : string;
  attribute DowngradeIPIdentifiedWarnings of system_design_test_pattern_0_0 : entity is "yes";
  attribute IP_DEFINITION_SOURCE : string;
  attribute IP_DEFINITION_SOURCE of system_design_test_pattern_0_0 : entity is "module_ref";
  attribute X_CORE_INFO : string;
  attribute X_CORE_INFO of system_design_test_pattern_0_0 : entity is "test_pattern,Vivado 2026.1";
end system_design_test_pattern_0_0;

architecture STRUCTURE of system_design_test_pattern_0_0 is
  signal \^active_i\ : STD_LOGIC;
  signal \^hsync_i\ : STD_LOGIC;
  signal \^rgb_o\ : STD_LOGIC_VECTOR ( 23 downto 7 );
  signal \^vsync_i\ : STD_LOGIC;
begin
  \^active_i\ <= active_i;
  \^hsync_i\ <= hsync_i;
  \^vsync_i\ <= vsync_i;
  active_video_o <= \^active_i\;
  hsync_o <= \^hsync_i\;
  rgb_o(23) <= \^rgb_o\(23);
  rgb_o(22) <= \^rgb_o\(23);
  rgb_o(21) <= \^rgb_o\(23);
  rgb_o(20) <= \^rgb_o\(23);
  rgb_o(19) <= \^rgb_o\(23);
  rgb_o(18) <= \^rgb_o\(23);
  rgb_o(17) <= \^rgb_o\(23);
  rgb_o(16) <= \^rgb_o\(23);
  rgb_o(15) <= \^rgb_o\(15);
  rgb_o(14) <= \^rgb_o\(15);
  rgb_o(13) <= \^rgb_o\(15);
  rgb_o(12) <= \^rgb_o\(15);
  rgb_o(11) <= \^rgb_o\(15);
  rgb_o(10) <= \^rgb_o\(15);
  rgb_o(9) <= \^rgb_o\(15);
  rgb_o(8) <= \^rgb_o\(15);
  rgb_o(7) <= \^rgb_o\(7);
  rgb_o(6) <= \^rgb_o\(7);
  rgb_o(5) <= \^rgb_o\(7);
  rgb_o(4) <= \^rgb_o\(7);
  rgb_o(3) <= \^rgb_o\(7);
  rgb_o(2) <= \^rgb_o\(7);
  rgb_o(1) <= \^rgb_o\(7);
  rgb_o(0) <= \^rgb_o\(7);
  vsync_o <= \^vsync_i\;
inst: entity work.system_design_test_pattern_0_0_test_pattern
     port map (
      active_i => \^active_i\,
      pixel_x_i(11 downto 0) => pixel_x_i(11 downto 0),
      pixel_y_i(6 downto 0) => pixel_y_i(10 downto 4),
      rgb_o(2) => \^rgb_o\(23),
      rgb_o(1) => \^rgb_o\(15),
      rgb_o(0) => \^rgb_o\(7)
    );
end STRUCTURE;
