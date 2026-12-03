-- Copyright 1986-2022 Xilinx, Inc. All Rights Reserved.
-- Copyright 2022-2026 Advanced Micro Devices, Inc. All Rights Reserved.
-- --------------------------------------------------------------------------------
-- Tool Version: Vivado v.2026.1 (win64) Build 6511674 Tue Jun 16 11:02:23 MDT 2026
-- Date        : Thu Dec  3 12:16:44 2026
-- Host        : LAPTOP-Bahari running 64-bit major release  (build 9200)
-- Command     : write_vhdl -force -mode synth_stub
--               d:/Sekola/UIsemester3/PSD/BEAT-SYNC/BEAT-SYNC.gen/sources_1/bd/system_design/ip/system_design_fclk_heartbeat_0_0/system_design_fclk_heartbeat_0_0_stub.vhdl
-- Design      : system_design_fclk_heartbeat_0_0
-- Purpose     : Stub declaration of top-level module interface
-- Device      : xc7z010clg400-1
-- --------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity system_design_fclk_heartbeat_0_0 is
  Port ( 
    clk_i : in STD_LOGIC;
    led_o : out STD_LOGIC
  );

  attribute CHECK_LICENSE_TYPE : string;
  attribute CHECK_LICENSE_TYPE of system_design_fclk_heartbeat_0_0 : entity is "system_design_fclk_heartbeat_0_0,fclk_heartbeat,{}";
  attribute CORE_GENERATION_INFO : string;
  attribute CORE_GENERATION_INFO of system_design_fclk_heartbeat_0_0 : entity is "system_design_fclk_heartbeat_0_0,fclk_heartbeat,{x_ipProduct=Vivado 2026.1,x_ipVendor=xilinx.com,x_ipLibrary=module_ref,x_ipName=fclk_heartbeat,x_ipVersion=1.0,x_ipCoreRevision=1,x_ipLanguage=VERILOG,x_ipSimLanguage=MIXED}";
  attribute DowngradeIPIdentifiedWarnings : string;
  attribute DowngradeIPIdentifiedWarnings of system_design_fclk_heartbeat_0_0 : entity is "yes";
  attribute IP_DEFINITION_SOURCE : string;
  attribute IP_DEFINITION_SOURCE of system_design_fclk_heartbeat_0_0 : entity is "module_ref";
end system_design_fclk_heartbeat_0_0;

architecture stub of system_design_fclk_heartbeat_0_0 is
  attribute syn_black_box : boolean;
  attribute black_box_pad_pin : string;
  attribute syn_black_box of stub : architecture is true;
  attribute black_box_pad_pin of stub : architecture is "clk_i,led_o";
  attribute X_CORE_INFO : string;
  attribute X_CORE_INFO of stub : architecture is "fclk_heartbeat,Vivado 2026.1";
begin
end;
