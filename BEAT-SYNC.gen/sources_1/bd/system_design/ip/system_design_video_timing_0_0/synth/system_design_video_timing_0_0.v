// (c) Copyright 1986-2022 Xilinx, Inc. All Rights Reserved.
// (c) Copyright 2022-2026 Advanced Micro Devices, Inc. All rights reserved.
// 
// This file contains confidential and proprietary information
// of AMD and is protected under U.S. and international copyright
// and other intellectual property laws.
// 
// DISCLAIMER
// This disclaimer is not a license and does not grant any
// rights to the materials distributed herewith. Except as
// otherwise provided in a valid license issued to you by
// AMD, and to the maximum extent permitted by applicable
// law: (1) THESE MATERIALS ARE MADE AVAILABLE "AS IS" AND
// WITH ALL FAULTS, AND AMD HEREBY DISCLAIMS ALL WARRANTIES
// AND CONDITIONS, EXPRESS, IMPLIED, OR STATUTORY, INCLUDING
// BUT NOT LIMITED TO WARRANTIES OF MERCHANTABILITY, NON-
// INFRINGEMENT, OR FITNESS FOR ANY PARTICULAR PURPOSE; and
// (2) AMD shall not be liable (whether in contract or tort,
// including negligence, or under any other theory of
// liability) for any loss or damage of any kind or nature
// related to, arising under or in connection with these
// materials, including for any direct, or any indirect,
// special, incidental, or consequential loss or damage
// (including loss of data, profits, goodwill, or any type of
// loss or damage suffered as a result of any action brought
// by a third party) even if such damage or loss was
// reasonably foreseeable or AMD had been advised of the
// possibility of the same.
// 
// CRITICAL APPLICATIONS
// AMD products are not designed or intended to be fail-
// safe, or for use in any application requiring fail-safe
// performance, such as life-support or safety devices or
// systems, Class III medical devices, nuclear facilities,
// applications related to the deployment of airbags, or any
// other applications that could lead to death, personal
// injury, or severe property or environmental damage
// (individually and collectively, "Critical
// Applications"). Customer assumes the sole risk and
// liability of any use of AMD products in Critical
// Applications, subject only to applicable laws and
// regulations governing limitations on product liability.
// 
// THIS COPYRIGHT NOTICE AND DISCLAIMER MUST BE RETAINED AS
// PART OF THIS FILE AT ALL TIMES.
// 
// DO NOT MODIFY THIS FILE.


// IP VLNV: xilinx.com:module_ref:video_timing:1.0
// IP Revision: 1

(* X_CORE_INFO = "video_timing,Vivado 2026.1" *)
(* CHECK_LICENSE_TYPE = "system_design_video_timing_0_0,video_timing,{}" *)
(* CORE_GENERATION_INFO = "system_design_video_timing_0_0,video_timing,{x_ipProduct=Vivado 2026.1,x_ipVendor=xilinx.com,x_ipLibrary=module_ref,x_ipName=video_timing,x_ipVersion=1.0,x_ipCoreRevision=1,x_ipLanguage=VERILOG,x_ipSimLanguage=MIXED,H_ACTIVE=1280,H_TOTAL=1650,H_SYNC_START=1390,H_SYNC_END=1430,V_ACTIVE=720,V_TOTAL=750,V_SYNC_START=725,V_SYNC_END=730}" *)
(* IP_DEFINITION_SOURCE = "module_ref" *)
(* DowngradeIPIdentifiedWarnings = "yes" *)
module system_design_video_timing_0_0 (
  pixel_clk_i,
  rst_i,
  pixel_x_o,
  pixel_y_o,
  hsync_o,
  hblank_o,
  vsync_o,
  vblank_o,
  active_o,
  field_o
);

input wire pixel_clk_i;
input wire rst_i;
output wire [11 : 0] pixel_x_o;
output wire [10 : 0] pixel_y_o;
output wire hsync_o;
output wire hblank_o;
output wire vsync_o;
output wire vblank_o;
output wire active_o;
output wire field_o;

  video_timing #(
    .H_ACTIVE(1280),
    .H_TOTAL(1650),
    .H_SYNC_START(1390),
    .H_SYNC_END(1430),
    .V_ACTIVE(720),
    .V_TOTAL(750),
    .V_SYNC_START(725),
    .V_SYNC_END(730)
  ) inst (
    .pixel_clk_i(pixel_clk_i),
    .rst_i(rst_i),
    .pixel_x_o(pixel_x_o),
    .pixel_y_o(pixel_y_o),
    .hsync_o(hsync_o),
    .hblank_o(hblank_o),
    .vsync_o(vsync_o),
    .vblank_o(vblank_o),
    .active_o(active_o),
    .field_o(field_o)
  );
endmodule
