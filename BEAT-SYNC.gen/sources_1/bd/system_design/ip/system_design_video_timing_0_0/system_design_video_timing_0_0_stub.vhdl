-- Copyright 1986-2022 Xilinx, Inc. All Rights Reserved.
-- Copyright 2022-2026 Advanced Micro Devices, Inc. All Rights Reserved.
-- --------------------------------------------------------------------------------
-- Tool Version: Vivado v.2026.1 (win64) Build 6511674 Tue Jun 16 11:02:23 MDT 2026
-- Date        : Thu Dec  3 09:07:45 2026
-- Host        : LAPTOP-Bahari running 64-bit major release  (build 9200)
-- Command     : write_vhdl -force -mode synth_stub
--               d:/Sekola/UIsemester3/PSD/BEAT-SYNC/BEAT-SYNC.gen/sources_1/bd/system_design/ip/system_design_video_timing_0_0/system_design_video_timing_0_0_stub.vhdl
-- Design      : system_design_video_timing_0_0
-- Purpose     : Stub declaration of top-level module interface
-- Device      : xc7z010clg400-1
-- --------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity system_design_video_timing_0_0 is
  Port ( 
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

  attribute CHECK_LICENSE_TYPE : string;
  attribute CHECK_LICENSE_TYPE of system_design_video_timing_0_0 : entity is "system_design_video_timing_0_0,video_timing,{}";
  attribute CORE_GENERATION_INFO : string;
  attribute CORE_GENERATION_INFO of system_design_video_timing_0_0 : entity is "system_design_video_timing_0_0,video_timing,{x_ipProduct=Vivado 2026.1,x_ipVendor=xilinx.com,x_ipLibrary=module_ref,x_ipName=video_timing,x_ipVersion=1.0,x_ipCoreRevision=1,x_ipLanguage=VERILOG,x_ipSimLanguage=MIXED,H_ACTIVE=1280,H_TOTAL=1650,H_SYNC_START=1390,H_SYNC_END=1430,V_ACTIVE=720,V_TOTAL=750,V_SYNC_START=725,V_SYNC_END=730}";
  attribute DowngradeIPIdentifiedWarnings : string;
  attribute DowngradeIPIdentifiedWarnings of system_design_video_timing_0_0 : entity is "yes";
  attribute IP_DEFINITION_SOURCE : string;
  attribute IP_DEFINITION_SOURCE of system_design_video_timing_0_0 : entity is "module_ref";
end system_design_video_timing_0_0;

architecture stub of system_design_video_timing_0_0 is
  attribute syn_black_box : boolean;
  attribute black_box_pad_pin : string;
  attribute syn_black_box of stub : architecture is true;
  attribute black_box_pad_pin of stub : architecture is "pixel_clk_i,rst_i,pixel_x_o[11:0],pixel_y_o[10:0],hsync_o,hblank_o,vsync_o,vblank_o,active_o,field_o";
  attribute X_CORE_INFO : string;
  attribute X_CORE_INFO of stub : architecture is "video_timing,Vivado 2026.1";
begin
end;
