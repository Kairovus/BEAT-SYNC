-- Copyright 1986-2022 Xilinx, Inc. All Rights Reserved.
-- Copyright 2022-2026 Advanced Micro Devices, Inc. All Rights Reserved.
-- --------------------------------------------------------------------------------
-- Tool Version: Vivado v.2026.1 (win64) Build 6511674 Tue Jun 16 11:02:23 MDT 2026
-- Date        : Wed Dec  2 08:57:42 2026
-- Host        : LAPTOP-Bahari running 64-bit major release  (build 9200)
-- Command     : write_vhdl -force -mode synth_stub
--               d:/Sekola/UIsemester3/PSD/BEAT-SYNC/BEAT-SYNC.gen/sources_1/bd/system_design/ip/system_design_test_pattern_0_0/system_design_test_pattern_0_0_stub.vhdl
-- Design      : system_design_test_pattern_0_0
-- Purpose     : Stub declaration of top-level module interface
-- Device      : xc7z010clg400-1
-- --------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity system_design_test_pattern_0_0 is
  Port ( 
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

  attribute CHECK_LICENSE_TYPE : string;
  attribute CHECK_LICENSE_TYPE of system_design_test_pattern_0_0 : entity is "system_design_test_pattern_0_0,test_pattern,{}";
  attribute CORE_GENERATION_INFO : string;
  attribute CORE_GENERATION_INFO of system_design_test_pattern_0_0 : entity is "system_design_test_pattern_0_0,test_pattern,{x_ipProduct=Vivado 2026.1,x_ipVendor=xilinx.com,x_ipLibrary=module_ref,x_ipName=test_pattern,x_ipVersion=1.0,x_ipCoreRevision=1,x_ipLanguage=VERILOG,x_ipSimLanguage=MIXED,H_ACTIVE=1280,V_ACTIVE=720,BAR_COUNT=8}";
  attribute DowngradeIPIdentifiedWarnings : string;
  attribute DowngradeIPIdentifiedWarnings of system_design_test_pattern_0_0 : entity is "yes";
  attribute IP_DEFINITION_SOURCE : string;
  attribute IP_DEFINITION_SOURCE of system_design_test_pattern_0_0 : entity is "module_ref";
end system_design_test_pattern_0_0;

architecture stub of system_design_test_pattern_0_0 is
  attribute syn_black_box : boolean;
  attribute black_box_pad_pin : string;
  attribute syn_black_box of stub : architecture is true;
  attribute black_box_pad_pin of stub : architecture is "pixel_x_i[11:0],pixel_y_i[10:0],hsync_i,vsync_i,active_i,rgb_o[23:0],hsync_o,vsync_o,active_video_o";
  attribute X_CORE_INFO : string;
  attribute X_CORE_INFO of stub : architecture is "test_pattern,Vivado 2026.1";
begin
end;
