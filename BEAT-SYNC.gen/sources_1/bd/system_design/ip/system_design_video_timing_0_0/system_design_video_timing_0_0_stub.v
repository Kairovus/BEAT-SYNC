// Copyright 1986-2022 Xilinx, Inc. All Rights Reserved.
// Copyright 2022-2026 Advanced Micro Devices, Inc. All Rights Reserved.
// --------------------------------------------------------------------------------
// Tool Version: Vivado v.2026.1 (win64) Build 6511674 Tue Jun 16 11:02:23 MDT 2026
// Date        : Thu Dec  3 09:07:44 2026
// Host        : LAPTOP-Bahari running 64-bit major release  (build 9200)
// Command     : write_verilog -force -mode synth_stub
//               d:/Sekola/UIsemester3/PSD/BEAT-SYNC/BEAT-SYNC.gen/sources_1/bd/system_design/ip/system_design_video_timing_0_0/system_design_video_timing_0_0_stub.v
// Design      : system_design_video_timing_0_0
// Purpose     : Stub declaration of top-level module interface
// Device      : xc7z010clg400-1
// --------------------------------------------------------------------------------

// This empty module with port declaration file causes synthesis tools to infer a black box for IP.
// The synthesis directives are for Synopsys Synplify support to prevent IO buffer insertion.
// Please paste the declaration into a Verilog source file or add the file as an additional source.
(* CHECK_LICENSE_TYPE = "system_design_video_timing_0_0,video_timing,{}" *) (* CORE_GENERATION_INFO = "system_design_video_timing_0_0,video_timing,{x_ipProduct=Vivado 2026.1,x_ipVendor=xilinx.com,x_ipLibrary=module_ref,x_ipName=video_timing,x_ipVersion=1.0,x_ipCoreRevision=1,x_ipLanguage=VERILOG,x_ipSimLanguage=MIXED,H_ACTIVE=1280,H_TOTAL=1650,H_SYNC_START=1390,H_SYNC_END=1430,V_ACTIVE=720,V_TOTAL=750,V_SYNC_START=725,V_SYNC_END=730}" *) (* DowngradeIPIdentifiedWarnings = "yes" *) 
(* IP_DEFINITION_SOURCE = "module_ref" *) (* X_CORE_INFO = "video_timing,Vivado 2026.1" *) 
module system_design_video_timing_0_0(pixel_clk_i, rst_i, pixel_x_o, pixel_y_o, 
  hsync_o, hblank_o, vsync_o, vblank_o, active_o, field_o)
/* synthesis syn_black_box black_box_pad_pin="rst_i,pixel_x_o[11:0],pixel_y_o[10:0],hsync_o,hblank_o,vsync_o,vblank_o,active_o,field_o" */
/* synthesis syn_force_seq_prim="pixel_clk_i" */;
  input pixel_clk_i /* synthesis syn_isclock = 1 */;
  input rst_i;
  output [11:0]pixel_x_o;
  output [10:0]pixel_y_o;
  output hsync_o;
  output hblank_o;
  output vsync_o;
  output vblank_o;
  output active_o;
  output field_o;
endmodule
