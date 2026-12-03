// Copyright 1986-2022 Xilinx, Inc. All Rights Reserved.
// Copyright 2022-2026 Advanced Micro Devices, Inc. All Rights Reserved.
// --------------------------------------------------------------------------------
// Tool Version: Vivado v.2026.1 (win64) Build 6511674 Tue Jun 16 11:02:23 MDT 2026
// Date        : Wed Dec  2 08:56:14 2026
// Host        : LAPTOP-Bahari running 64-bit major release  (build 9200)
// Command     : write_verilog -force -mode funcsim
//               d:/Sekola/UIsemester3/PSD/BEAT-SYNC/BEAT-SYNC.gen/sources_1/bd/system_design/ip/system_design_video_timing_0_0/system_design_video_timing_0_0_sim_netlist.v
// Design      : system_design_video_timing_0_0
// Purpose     : This verilog netlist is a functional simulation representation of the design and should not be modified
//               or synthesized. This netlist cannot be used for SDF annotated simulation.
// Device      : xc7z010clg400-1
// --------------------------------------------------------------------------------
`timescale 1 ps / 1 ps

(* CHECK_LICENSE_TYPE = "system_design_video_timing_0_0,video_timing,{}" *) (* DowngradeIPIdentifiedWarnings = "yes" *) (* IP_DEFINITION_SOURCE = "module_ref" *) 
(* X_CORE_INFO = "video_timing,Vivado 2026.1" *) 
(* NotValidForBitStream *)
module system_design_video_timing_0_0
   (pixel_clk_i,
    rst_i,
    pixel_x_o,
    pixel_y_o,
    hsync_o,
    hblank_o,
    vsync_o,
    vblank_o,
    active_o,
    field_o);
  input pixel_clk_i;
  input rst_i;
  output [11:0]pixel_x_o;
  output [10:0]pixel_y_o;
  output hsync_o;
  output hblank_o;
  output vsync_o;
  output vblank_o;
  output active_o;
  output field_o;

  wire \<const0> ;
  wire active_o;
  wire hblank_o;
  wire hsync_o;
  wire pixel_clk_i;
  wire [10:0]\^pixel_x_o ;
  wire [9:0]\^pixel_y_o ;
  wire rst_i;
  wire vblank_o;
  wire vsync_o;

  assign field_o = \<const0> ;
  assign pixel_x_o[11] = \<const0> ;
  assign pixel_x_o[10:0] = \^pixel_x_o [10:0];
  assign pixel_y_o[10] = \<const0> ;
  assign pixel_y_o[9:0] = \^pixel_y_o [9:0];
  GND GND
       (.G(\<const0> ));
  system_design_video_timing_0_0_video_timing inst
       (.Q(\^pixel_x_o ),
        .active_o(active_o),
        .hblank_o(hblank_o),
        .hsync_o(hsync_o),
        .pixel_clk_i(pixel_clk_i),
        .rst_i(rst_i),
        .\v_count_reg[9]_0 (\^pixel_y_o ),
        .vblank_o(vblank_o),
        .vsync_o(vsync_o));
endmodule

(* ORIG_REF_NAME = "video_timing" *) 
module system_design_video_timing_0_0_video_timing
   (Q,
    \v_count_reg[9]_0 ,
    vblank_o,
    active_o,
    vsync_o,
    hsync_o,
    hblank_o,
    rst_i,
    pixel_clk_i);
  output [10:0]Q;
  output [9:0]\v_count_reg[9]_0 ;
  output vblank_o;
  output active_o;
  output vsync_o;
  output hsync_o;
  output hblank_o;
  input rst_i;
  input pixel_clk_i;

  wire [10:0]Q;
  wire active_o;
  wire active_o_INST_0_i_1_n_0;
  wire active_o_INST_0_i_2_n_0;
  wire [10:0]h_count;
  wire \h_count[10]_i_2_n_0 ;
  wire \h_count[10]_i_3_n_0 ;
  wire \h_count[10]_i_4_n_0 ;
  wire \h_count[6]_i_2_n_0 ;
  wire \h_count[9]_i_2_n_0 ;
  wire hblank_o;
  wire hsync_o;
  wire hsync_o_INST_0_i_1_n_0;
  wire hsync_o_INST_0_i_2_n_0;
  wire hsync_o_INST_0_i_3_n_0;
  wire hsync_o_INST_0_i_4_n_0;
  wire pixel_clk_i;
  wire rst_i;
  wire [0:0]v_count;
  wire \v_count[0]_i_1_n_0 ;
  wire \v_count[1]_i_1_n_0 ;
  wire \v_count[2]_i_1_n_0 ;
  wire \v_count[3]_i_1_n_0 ;
  wire \v_count[3]_i_2_n_0 ;
  wire \v_count[4]_i_1_n_0 ;
  wire \v_count[5]_i_1_n_0 ;
  wire \v_count[6]_i_1_n_0 ;
  wire \v_count[6]_i_2_n_0 ;
  wire \v_count[7]_i_1_n_0 ;
  wire \v_count[7]_i_2_n_0 ;
  wire \v_count[8]_i_1_n_0 ;
  wire \v_count[9]_i_2_n_0 ;
  wire \v_count[9]_i_3_n_0 ;
  wire \v_count[9]_i_4_n_0 ;
  wire [9:0]\v_count_reg[9]_0 ;
  wire vblank_o;
  wire vsync_o;
  wire vsync_o_INST_0_i_1_n_0;
  wire vsync_o_INST_0_i_2_n_0;
  wire vsync_o_INST_0_i_3_n_0;

  LUT6 #(
    .INIT(64'h00F1FFFF00000000)) 
    active_o_INST_0
       (.I0(\v_count_reg[9]_0 [4]),
        .I1(\v_count_reg[9]_0 [5]),
        .I2(active_o_INST_0_i_1_n_0),
        .I3(\v_count_reg[9]_0 [8]),
        .I4(\v_count_reg[9]_0 [9]),
        .I5(active_o_INST_0_i_2_n_0),
        .O(active_o));
  LUT2 #(
    .INIT(4'h7)) 
    active_o_INST_0_i_1
       (.I0(\v_count_reg[9]_0 [6]),
        .I1(\v_count_reg[9]_0 [7]),
        .O(active_o_INST_0_i_1_n_0));
  (* SOFT_HLUTNM = "soft_lutpair6" *) 
  LUT3 #(
    .INIT(8'h1F)) 
    active_o_INST_0_i_2
       (.I0(Q[9]),
        .I1(Q[8]),
        .I2(Q[10]),
        .O(active_o_INST_0_i_2_n_0));
  (* SOFT_HLUTNM = "soft_lutpair7" *) 
  LUT1 #(
    .INIT(2'h1)) 
    \h_count[0]_i_1 
       (.I0(Q[0]),
        .O(h_count[0]));
  LUT6 #(
    .INIT(64'hCCCCCCCC28888888)) 
    \h_count[10]_i_1 
       (.I0(\h_count[10]_i_2_n_0 ),
        .I1(Q[10]),
        .I2(\h_count[10]_i_3_n_0 ),
        .I3(Q[7]),
        .I4(Q[8]),
        .I5(\h_count[10]_i_4_n_0 ),
        .O(h_count[10]));
  LUT6 #(
    .INIT(64'hFFFFFFFFFFFFFFFB)) 
    \h_count[10]_i_2 
       (.I0(Q[7]),
        .I1(Q[10]),
        .I2(Q[2]),
        .I3(Q[3]),
        .I4(Q[8]),
        .I5(Q[1]),
        .O(\h_count[10]_i_2_n_0 ));
  LUT3 #(
    .INIT(8'h80)) 
    \h_count[10]_i_3 
       (.I0(Q[2]),
        .I1(Q[1]),
        .I2(Q[3]),
        .O(\h_count[10]_i_3_n_0 ));
  (* SOFT_HLUTNM = "soft_lutpair1" *) 
  LUT5 #(
    .INIT(32'h7FFFFFFF)) 
    \h_count[10]_i_4 
       (.I0(Q[5]),
        .I1(Q[6]),
        .I2(Q[0]),
        .I3(Q[4]),
        .I4(Q[9]),
        .O(\h_count[10]_i_4_n_0 ));
  LUT5 #(
    .INIT(32'h00FBFB00)) 
    \h_count[1]_i_1 
       (.I0(\h_count[9]_i_2_n_0 ),
        .I1(Q[9]),
        .I2(\h_count[10]_i_2_n_0 ),
        .I3(Q[1]),
        .I4(Q[0]),
        .O(h_count[1]));
  LUT6 #(
    .INIT(64'h00FBFB00FB00FB00)) 
    \h_count[2]_i_1 
       (.I0(\h_count[9]_i_2_n_0 ),
        .I1(Q[9]),
        .I2(\h_count[10]_i_2_n_0 ),
        .I3(Q[2]),
        .I4(Q[0]),
        .I5(Q[1]),
        .O(h_count[2]));
  LUT6 #(
    .INIT(64'h0EE0E0E0E0E0E0E0)) 
    \h_count[3]_i_1 
       (.I0(\h_count[10]_i_4_n_0 ),
        .I1(\h_count[10]_i_2_n_0 ),
        .I2(Q[3]),
        .I3(Q[2]),
        .I4(Q[1]),
        .I5(Q[0]),
        .O(h_count[3]));
  LUT6 #(
    .INIT(64'h00FBFB00FB00FB00)) 
    \h_count[4]_i_1 
       (.I0(\h_count[9]_i_2_n_0 ),
        .I1(Q[9]),
        .I2(\h_count[10]_i_2_n_0 ),
        .I3(Q[4]),
        .I4(\h_count[10]_i_3_n_0 ),
        .I5(Q[0]),
        .O(h_count[4]));
  LUT6 #(
    .INIT(64'hFF00FF0000FFF700)) 
    \h_count[5]_i_1 
       (.I0(Q[6]),
        .I1(Q[9]),
        .I2(\h_count[10]_i_2_n_0 ),
        .I3(Q[5]),
        .I4(\h_count[10]_i_3_n_0 ),
        .I5(\h_count[6]_i_2_n_0 ),
        .O(h_count[5]));
  LUT6 #(
    .INIT(64'hF00FF0F0F0D0F0F0)) 
    \h_count[6]_i_1 
       (.I0(Q[9]),
        .I1(\h_count[10]_i_2_n_0 ),
        .I2(Q[6]),
        .I3(\h_count[6]_i_2_n_0 ),
        .I4(Q[5]),
        .I5(\h_count[10]_i_3_n_0 ),
        .O(h_count[6]));
  (* SOFT_HLUTNM = "soft_lutpair7" *) 
  LUT2 #(
    .INIT(4'h7)) 
    \h_count[6]_i_2 
       (.I0(Q[0]),
        .I1(Q[4]),
        .O(\h_count[6]_i_2_n_0 ));
  LUT5 #(
    .INIT(32'hF0F00DD0)) 
    \h_count[7]_i_1 
       (.I0(Q[9]),
        .I1(\h_count[10]_i_2_n_0 ),
        .I2(Q[7]),
        .I3(\h_count[10]_i_3_n_0 ),
        .I4(\h_count[9]_i_2_n_0 ),
        .O(h_count[7]));
  LUT6 #(
    .INIT(64'hF0F0F0F00DD0D0D0)) 
    \h_count[8]_i_1 
       (.I0(Q[9]),
        .I1(\h_count[10]_i_2_n_0 ),
        .I2(Q[8]),
        .I3(Q[7]),
        .I4(\h_count[10]_i_3_n_0 ),
        .I5(\h_count[9]_i_2_n_0 ),
        .O(h_count[8]));
  LUT6 #(
    .INIT(64'hCCCCCCCC38888888)) 
    \h_count[9]_i_1 
       (.I0(\h_count[10]_i_2_n_0 ),
        .I1(Q[9]),
        .I2(\h_count[10]_i_3_n_0 ),
        .I3(Q[7]),
        .I4(Q[8]),
        .I5(\h_count[9]_i_2_n_0 ),
        .O(h_count[9]));
  (* SOFT_HLUTNM = "soft_lutpair1" *) 
  LUT4 #(
    .INIT(16'h7FFF)) 
    \h_count[9]_i_2 
       (.I0(Q[4]),
        .I1(Q[0]),
        .I2(Q[6]),
        .I3(Q[5]),
        .O(\h_count[9]_i_2_n_0 ));
  FDSE #(
    .INIT(1'b0)) 
    \h_count_reg[0] 
       (.C(pixel_clk_i),
        .CE(1'b1),
        .D(h_count[0]),
        .Q(Q[0]),
        .S(rst_i));
  FDSE #(
    .INIT(1'b0)) 
    \h_count_reg[10] 
       (.C(pixel_clk_i),
        .CE(1'b1),
        .D(h_count[10]),
        .Q(Q[10]),
        .S(rst_i));
  FDRE #(
    .INIT(1'b0)) 
    \h_count_reg[1] 
       (.C(pixel_clk_i),
        .CE(1'b1),
        .D(h_count[1]),
        .Q(Q[1]),
        .R(rst_i));
  FDRE #(
    .INIT(1'b0)) 
    \h_count_reg[2] 
       (.C(pixel_clk_i),
        .CE(1'b1),
        .D(h_count[2]),
        .Q(Q[2]),
        .R(rst_i));
  FDRE #(
    .INIT(1'b0)) 
    \h_count_reg[3] 
       (.C(pixel_clk_i),
        .CE(1'b1),
        .D(h_count[3]),
        .Q(Q[3]),
        .R(rst_i));
  FDSE #(
    .INIT(1'b0)) 
    \h_count_reg[4] 
       (.C(pixel_clk_i),
        .CE(1'b1),
        .D(h_count[4]),
        .Q(Q[4]),
        .S(rst_i));
  FDSE #(
    .INIT(1'b0)) 
    \h_count_reg[5] 
       (.C(pixel_clk_i),
        .CE(1'b1),
        .D(h_count[5]),
        .Q(Q[5]),
        .S(rst_i));
  FDSE #(
    .INIT(1'b0)) 
    \h_count_reg[6] 
       (.C(pixel_clk_i),
        .CE(1'b1),
        .D(h_count[6]),
        .Q(Q[6]),
        .S(rst_i));
  FDRE #(
    .INIT(1'b0)) 
    \h_count_reg[7] 
       (.C(pixel_clk_i),
        .CE(1'b1),
        .D(h_count[7]),
        .Q(Q[7]),
        .R(rst_i));
  FDRE #(
    .INIT(1'b0)) 
    \h_count_reg[8] 
       (.C(pixel_clk_i),
        .CE(1'b1),
        .D(h_count[8]),
        .Q(Q[8]),
        .R(rst_i));
  FDSE #(
    .INIT(1'b0)) 
    \h_count_reg[9] 
       (.C(pixel_clk_i),
        .CE(1'b1),
        .D(h_count[9]),
        .Q(Q[9]),
        .S(rst_i));
  (* SOFT_HLUTNM = "soft_lutpair6" *) 
  LUT3 #(
    .INIT(8'hC8)) 
    hblank_o_INST_0
       (.I0(Q[8]),
        .I1(Q[10]),
        .I2(Q[9]),
        .O(hblank_o));
  LUT6 #(
    .INIT(64'h4444400040004000)) 
    hsync_o_INST_0
       (.I0(Q[9]),
        .I1(Q[8]),
        .I2(hsync_o_INST_0_i_1_n_0),
        .I3(hsync_o_INST_0_i_2_n_0),
        .I4(hsync_o_INST_0_i_3_n_0),
        .I5(hsync_o_INST_0_i_4_n_0),
        .O(hsync_o));
  (* SOFT_HLUTNM = "soft_lutpair2" *) 
  LUT4 #(
    .INIT(16'h2000)) 
    hsync_o_INST_0_i_1
       (.I0(Q[10]),
        .I1(Q[7]),
        .I2(Q[6]),
        .I3(Q[5]),
        .O(hsync_o_INST_0_i_1_n_0));
  (* SOFT_HLUTNM = "soft_lutpair3" *) 
  LUT4 #(
    .INIT(16'hFF80)) 
    hsync_o_INST_0_i_2
       (.I0(Q[3]),
        .I1(Q[1]),
        .I2(Q[2]),
        .I3(Q[4]),
        .O(hsync_o_INST_0_i_2_n_0));
  (* SOFT_HLUTNM = "soft_lutpair2" *) 
  LUT4 #(
    .INIT(16'h1000)) 
    hsync_o_INST_0_i_3
       (.I0(Q[6]),
        .I1(Q[5]),
        .I2(Q[10]),
        .I3(Q[7]),
        .O(hsync_o_INST_0_i_3_n_0));
  (* SOFT_HLUTNM = "soft_lutpair3" *) 
  LUT4 #(
    .INIT(16'h575F)) 
    hsync_o_INST_0_i_4
       (.I0(Q[4]),
        .I1(Q[1]),
        .I2(Q[3]),
        .I3(Q[2]),
        .O(hsync_o_INST_0_i_4_n_0));
  (* SOFT_HLUTNM = "soft_lutpair8" *) 
  LUT1 #(
    .INIT(2'h1)) 
    \v_count[0]_i_1 
       (.I0(\v_count_reg[9]_0 [0]),
        .O(\v_count[0]_i_1_n_0 ));
  LUT6 #(
    .INIT(64'h0000FFFBFFFB0000)) 
    \v_count[1]_i_1 
       (.I0(\v_count[7]_i_2_n_0 ),
        .I1(\v_count_reg[9]_0 [5]),
        .I2(\v_count[6]_i_2_n_0 ),
        .I3(\v_count_reg[9]_0 [4]),
        .I4(\v_count_reg[9]_0 [1]),
        .I5(\v_count_reg[9]_0 [0]),
        .O(\v_count[1]_i_1_n_0 ));
  LUT6 #(
    .INIT(64'h00FEFE00FE00FE00)) 
    \v_count[2]_i_1 
       (.I0(\v_count[7]_i_2_n_0 ),
        .I1(\v_count[9]_i_4_n_0 ),
        .I2(\v_count_reg[9]_0 [4]),
        .I3(\v_count_reg[9]_0 [2]),
        .I4(\v_count_reg[9]_0 [0]),
        .I5(\v_count_reg[9]_0 [1]),
        .O(\v_count[2]_i_1_n_0 ));
  LUT6 #(
    .INIT(64'hFF00FF0000FFFB00)) 
    \v_count[3]_i_1 
       (.I0(\v_count[7]_i_2_n_0 ),
        .I1(\v_count_reg[9]_0 [5]),
        .I2(\v_count_reg[9]_0 [4]),
        .I3(\v_count_reg[9]_0 [3]),
        .I4(\v_count_reg[9]_0 [1]),
        .I5(\v_count[3]_i_2_n_0 ),
        .O(\v_count[3]_i_1_n_0 ));
  (* SOFT_HLUTNM = "soft_lutpair8" *) 
  LUT2 #(
    .INIT(4'h7)) 
    \v_count[3]_i_2 
       (.I0(\v_count_reg[9]_0 [0]),
        .I1(\v_count_reg[9]_0 [2]),
        .O(\v_count[3]_i_2_n_0 ));
  LUT5 #(
    .INIT(32'hF0F00BF0)) 
    \v_count[4]_i_1 
       (.I0(\v_count[7]_i_2_n_0 ),
        .I1(\v_count_reg[9]_0 [5]),
        .I2(\v_count_reg[9]_0 [4]),
        .I3(\v_count_reg[9]_0 [1]),
        .I4(\v_count[6]_i_2_n_0 ),
        .O(\v_count[4]_i_1_n_0 ));
  LUT5 #(
    .INIT(32'hCCCC38C8)) 
    \v_count[5]_i_1 
       (.I0(\v_count[7]_i_2_n_0 ),
        .I1(\v_count_reg[9]_0 [5]),
        .I2(\v_count_reg[9]_0 [4]),
        .I3(\v_count_reg[9]_0 [1]),
        .I4(\v_count[6]_i_2_n_0 ),
        .O(\v_count[5]_i_1_n_0 ));
  LUT6 #(
    .INIT(64'hCCCCCCCC38C8CCCC)) 
    \v_count[6]_i_1 
       (.I0(\v_count[7]_i_2_n_0 ),
        .I1(\v_count_reg[9]_0 [6]),
        .I2(\v_count_reg[9]_0 [4]),
        .I3(\v_count_reg[9]_0 [1]),
        .I4(\v_count_reg[9]_0 [5]),
        .I5(\v_count[6]_i_2_n_0 ),
        .O(\v_count[6]_i_1_n_0 ));
  (* SOFT_HLUTNM = "soft_lutpair4" *) 
  LUT3 #(
    .INIT(8'h7F)) 
    \v_count[6]_i_2 
       (.I0(\v_count_reg[9]_0 [2]),
        .I1(\v_count_reg[9]_0 [0]),
        .I2(\v_count_reg[9]_0 [3]),
        .O(\v_count[6]_i_2_n_0 ));
  LUT6 #(
    .INIT(64'hC3CCC8C8CCCCC8C8)) 
    \v_count[7]_i_1 
       (.I0(\v_count[7]_i_2_n_0 ),
        .I1(\v_count_reg[9]_0 [7]),
        .I2(\v_count[9]_i_4_n_0 ),
        .I3(\v_count_reg[9]_0 [1]),
        .I4(\v_count_reg[9]_0 [4]),
        .I5(\v_count_reg[9]_0 [6]),
        .O(\v_count[7]_i_1_n_0 ));
  (* SOFT_HLUTNM = "soft_lutpair0" *) 
  LUT5 #(
    .INIT(32'hFFFFBFFF)) 
    \v_count[7]_i_2 
       (.I0(\v_count_reg[9]_0 [8]),
        .I1(\v_count_reg[9]_0 [7]),
        .I2(\v_count_reg[9]_0 [6]),
        .I3(\v_count_reg[9]_0 [9]),
        .I4(\v_count_reg[9]_0 [1]),
        .O(\v_count[7]_i_2_n_0 ));
  LUT5 #(
    .INIT(32'hAAAA9AAA)) 
    \v_count[8]_i_1 
       (.I0(\v_count_reg[9]_0 [8]),
        .I1(\v_count[9]_i_4_n_0 ),
        .I2(\v_count_reg[9]_0 [1]),
        .I3(\v_count_reg[9]_0 [4]),
        .I4(active_o_INST_0_i_1_n_0),
        .O(\v_count[8]_i_1_n_0 ));
  LUT6 #(
    .INIT(64'h0000000000000001)) 
    \v_count[9]_i_1 
       (.I0(\h_count[10]_i_4_n_0 ),
        .I1(\v_count[9]_i_3_n_0 ),
        .I2(Q[2]),
        .I3(Q[3]),
        .I4(Q[8]),
        .I5(Q[1]),
        .O(v_count));
  LUT6 #(
    .INIT(64'hAA9AAAAAAAAAAAA8)) 
    \v_count[9]_i_2 
       (.I0(\v_count_reg[9]_0 [9]),
        .I1(active_o_INST_0_i_1_n_0),
        .I2(\v_count_reg[9]_0 [8]),
        .I3(\v_count[9]_i_4_n_0 ),
        .I4(\v_count_reg[9]_0 [1]),
        .I5(\v_count_reg[9]_0 [4]),
        .O(\v_count[9]_i_2_n_0 ));
  LUT2 #(
    .INIT(4'hB)) 
    \v_count[9]_i_3 
       (.I0(Q[7]),
        .I1(Q[10]),
        .O(\v_count[9]_i_3_n_0 ));
  (* SOFT_HLUTNM = "soft_lutpair5" *) 
  LUT4 #(
    .INIT(16'h7FFF)) 
    \v_count[9]_i_4 
       (.I0(\v_count_reg[9]_0 [3]),
        .I1(\v_count_reg[9]_0 [0]),
        .I2(\v_count_reg[9]_0 [2]),
        .I3(\v_count_reg[9]_0 [5]),
        .O(\v_count[9]_i_4_n_0 ));
  FDSE #(
    .INIT(1'b0)) 
    \v_count_reg[0] 
       (.C(pixel_clk_i),
        .CE(v_count),
        .D(\v_count[0]_i_1_n_0 ),
        .Q(\v_count_reg[9]_0 [0]),
        .S(rst_i));
  FDRE #(
    .INIT(1'b0)) 
    \v_count_reg[1] 
       (.C(pixel_clk_i),
        .CE(v_count),
        .D(\v_count[1]_i_1_n_0 ),
        .Q(\v_count_reg[9]_0 [1]),
        .R(rst_i));
  FDSE #(
    .INIT(1'b0)) 
    \v_count_reg[2] 
       (.C(pixel_clk_i),
        .CE(v_count),
        .D(\v_count[2]_i_1_n_0 ),
        .Q(\v_count_reg[9]_0 [2]),
        .S(rst_i));
  FDSE #(
    .INIT(1'b0)) 
    \v_count_reg[3] 
       (.C(pixel_clk_i),
        .CE(v_count),
        .D(\v_count[3]_i_1_n_0 ),
        .Q(\v_count_reg[9]_0 [3]),
        .S(rst_i));
  FDRE #(
    .INIT(1'b0)) 
    \v_count_reg[4] 
       (.C(pixel_clk_i),
        .CE(v_count),
        .D(\v_count[4]_i_1_n_0 ),
        .Q(\v_count_reg[9]_0 [4]),
        .R(rst_i));
  FDSE #(
    .INIT(1'b0)) 
    \v_count_reg[5] 
       (.C(pixel_clk_i),
        .CE(v_count),
        .D(\v_count[5]_i_1_n_0 ),
        .Q(\v_count_reg[9]_0 [5]),
        .S(rst_i));
  FDSE #(
    .INIT(1'b0)) 
    \v_count_reg[6] 
       (.C(pixel_clk_i),
        .CE(v_count),
        .D(\v_count[6]_i_1_n_0 ),
        .Q(\v_count_reg[9]_0 [6]),
        .S(rst_i));
  FDSE #(
    .INIT(1'b0)) 
    \v_count_reg[7] 
       (.C(pixel_clk_i),
        .CE(v_count),
        .D(\v_count[7]_i_1_n_0 ),
        .Q(\v_count_reg[9]_0 [7]),
        .S(rst_i));
  FDRE #(
    .INIT(1'b0)) 
    \v_count_reg[8] 
       (.C(pixel_clk_i),
        .CE(v_count),
        .D(\v_count[8]_i_1_n_0 ),
        .Q(\v_count_reg[9]_0 [8]),
        .R(rst_i));
  FDSE #(
    .INIT(1'b0)) 
    \v_count_reg[9] 
       (.C(pixel_clk_i),
        .CE(v_count),
        .D(\v_count[9]_i_2_n_0 ),
        .Q(\v_count_reg[9]_0 [9]),
        .S(rst_i));
  LUT6 #(
    .INIT(64'hFFFF000088800000)) 
    vblank_o_INST_0
       (.I0(\v_count_reg[9]_0 [7]),
        .I1(\v_count_reg[9]_0 [6]),
        .I2(\v_count_reg[9]_0 [4]),
        .I3(\v_count_reg[9]_0 [5]),
        .I4(\v_count_reg[9]_0 [9]),
        .I5(\v_count_reg[9]_0 [8]),
        .O(vblank_o));
  LUT6 #(
    .INIT(64'h000200FF00020002)) 
    vsync_o_INST_0
       (.I0(vsync_o_INST_0_i_1_n_0),
        .I1(\v_count_reg[9]_0 [5]),
        .I2(\v_count_reg[9]_0 [3]),
        .I3(vsync_o_INST_0_i_2_n_0),
        .I4(\v_count_reg[9]_0 [1]),
        .I5(vsync_o_INST_0_i_3_n_0),
        .O(vsync_o));
  (* SOFT_HLUTNM = "soft_lutpair4" *) 
  LUT4 #(
    .INIT(16'hE000)) 
    vsync_o_INST_0_i_1
       (.I0(\v_count_reg[9]_0 [1]),
        .I1(\v_count_reg[9]_0 [0]),
        .I2(\v_count_reg[9]_0 [2]),
        .I3(\v_count_reg[9]_0 [4]),
        .O(vsync_o_INST_0_i_1_n_0));
  (* SOFT_HLUTNM = "soft_lutpair0" *) 
  LUT4 #(
    .INIT(16'hFF7F)) 
    vsync_o_INST_0_i_2
       (.I0(\v_count_reg[9]_0 [9]),
        .I1(\v_count_reg[9]_0 [6]),
        .I2(\v_count_reg[9]_0 [7]),
        .I3(\v_count_reg[9]_0 [8]),
        .O(vsync_o_INST_0_i_2_n_0));
  (* SOFT_HLUTNM = "soft_lutpair5" *) 
  LUT4 #(
    .INIT(16'h0400)) 
    vsync_o_INST_0_i_3
       (.I0(\v_count_reg[9]_0 [2]),
        .I1(\v_count_reg[9]_0 [3]),
        .I2(\v_count_reg[9]_0 [5]),
        .I3(\v_count_reg[9]_0 [4]),
        .O(vsync_o_INST_0_i_3_n_0));
endmodule
`ifndef GLBL
`define GLBL
`timescale  1 ps / 1 ps

module glbl ();

    parameter ROC_WIDTH = 100000;
    parameter TOC_WIDTH = 0;
    parameter GRES_WIDTH = 10000;
    parameter GRES_START = 10000;

//--------   STARTUP Globals --------------
    wire GSR;
    wire GTS;
    wire GWE;
    wire PRLD;
    wire GRESTORE;
    tri1 p_up_tmp;
    tri (weak1, strong0) PLL_LOCKG = p_up_tmp;

    wire PROGB_GLBL;
    wire CCLKO_GLBL;
    wire FCSBO_GLBL;
    wire [3:0] DO_GLBL;
    wire [3:0] DI_GLBL;
   
    reg GSR_int;
    reg GTS_int;
    reg PRLD_int;
    reg GRESTORE_int;

//--------   JTAG Globals --------------
    wire JTAG_TDO_GLBL;
    wire JTAG_TCK_GLBL;
    wire JTAG_TDI_GLBL;
    wire JTAG_TMS_GLBL;
    wire JTAG_TRST_GLBL;

    reg JTAG_CAPTURE_GLBL;
    reg JTAG_RESET_GLBL;
    reg JTAG_SHIFT_GLBL;
    reg JTAG_UPDATE_GLBL;
    reg JTAG_RUNTEST_GLBL;

    reg JTAG_SEL1_GLBL = 0;
    reg JTAG_SEL2_GLBL = 0 ;
    reg JTAG_SEL3_GLBL = 0;
    reg JTAG_SEL4_GLBL = 0;

    reg JTAG_USER_TDO1_GLBL = 1'bz;
    reg JTAG_USER_TDO2_GLBL = 1'bz;
    reg JTAG_USER_TDO3_GLBL = 1'bz;
    reg JTAG_USER_TDO4_GLBL = 1'bz;

    assign (strong1, weak0) GSR = GSR_int;
    assign (strong1, weak0) GTS = GTS_int;
    assign (weak1, weak0) PRLD = PRLD_int;
    assign (strong1, weak0) GRESTORE = GRESTORE_int;

    initial begin
	GSR_int = 1'b1;
	PRLD_int = 1'b1;
	#(ROC_WIDTH)
	GSR_int = 1'b0;
	PRLD_int = 1'b0;
    end

    initial begin
	GTS_int = 1'b1;
	#(TOC_WIDTH)
	GTS_int = 1'b0;
    end

    initial begin 
	GRESTORE_int = 1'b0;
	#(GRES_START);
	GRESTORE_int = 1'b1;
	#(GRES_WIDTH);
	GRESTORE_int = 1'b0;
    end

endmodule
`endif
