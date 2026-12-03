// Copyright 1986-2022 Xilinx, Inc. All Rights Reserved.
// Copyright 2022-2026 Advanced Micro Devices, Inc. All Rights Reserved.
// --------------------------------------------------------------------------------
// Tool Version: Vivado v.2026.1 (win64) Build 6511674 Tue Jun 16 11:02:23 MDT 2026
// Date        : Thu Dec  3 09:07:44 2026
// Host        : LAPTOP-Bahari running 64-bit major release  (build 9200)
// Command     : write_verilog -force -mode synth_stub
//               d:/Sekola/UIsemester3/PSD/BEAT-SYNC/BEAT-SYNC.gen/sources_1/bd/system_design/ip/system_design_test_pattern_0_0/system_design_test_pattern_0_0_stub.v
// Design      : system_design_test_pattern_0_0
// Purpose     : Stub declaration of top-level module interface
// Device      : xc7z010clg400-1
// --------------------------------------------------------------------------------

// This empty module with port declaration file causes synthesis tools to infer a black box for IP.
// The synthesis directives are for Synopsys Synplify support to prevent IO buffer insertion.
// Please paste the declaration into a Verilog source file or add the file as an additional source.
(* CHECK_LICENSE_TYPE = "system_design_test_pattern_0_0,test_pattern,{}" *) (* CORE_GENERATION_INFO = "system_design_test_pattern_0_0,test_pattern,{x_ipProduct=Vivado 2026.1,x_ipVendor=xilinx.com,x_ipLibrary=module_ref,x_ipName=test_pattern,x_ipVersion=1.0,x_ipCoreRevision=1,x_ipLanguage=VERILOG,x_ipSimLanguage=MIXED,H_ACTIVE=1280,V_ACTIVE=720,BAR_COUNT=8}" *) (* DowngradeIPIdentifiedWarnings = "yes" *) 
(* IP_DEFINITION_SOURCE = "module_ref" *) (* X_CORE_INFO = "test_pattern,Vivado 2026.1" *) 
module system_design_test_pattern_0_0(pixel_x_i, pixel_y_i, hsync_i, vsync_i, active_i, 
  rgb_o, hsync_o, vsync_o, active_video_o)
/* synthesis syn_black_box black_box_pad_pin="pixel_x_i[11:0],pixel_y_i[10:0],hsync_i,vsync_i,active_i,rgb_o[23:0],hsync_o,vsync_o,active_video_o" */;
  input [11:0]pixel_x_i;
  input [10:0]pixel_y_i;
  input hsync_i;
  input vsync_i;
  input active_i;
  output [23:0]rgb_o;
  output hsync_o;
  output vsync_o;
  output active_video_o;
endmodule
