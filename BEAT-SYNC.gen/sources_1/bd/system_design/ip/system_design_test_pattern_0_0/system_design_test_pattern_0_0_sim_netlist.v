// Copyright 1986-2022 Xilinx, Inc. All Rights Reserved.
// Copyright 2022-2026 Advanced Micro Devices, Inc. All Rights Reserved.
// --------------------------------------------------------------------------------
// Tool Version: Vivado v.2026.1 (win64) Build 6511674 Tue Jun 16 11:02:23 MDT 2026
// Date        : Wed Dec  2 08:57:42 2026
// Host        : LAPTOP-Bahari running 64-bit major release  (build 9200)
// Command     : write_verilog -force -mode funcsim
//               d:/Sekola/UIsemester3/PSD/BEAT-SYNC/BEAT-SYNC.gen/sources_1/bd/system_design/ip/system_design_test_pattern_0_0/system_design_test_pattern_0_0_sim_netlist.v
// Design      : system_design_test_pattern_0_0
// Purpose     : This verilog netlist is a functional simulation representation of the design and should not be modified
//               or synthesized. This netlist cannot be used for SDF annotated simulation.
// Device      : xc7z010clg400-1
// --------------------------------------------------------------------------------
`timescale 1 ps / 1 ps

(* CHECK_LICENSE_TYPE = "system_design_test_pattern_0_0,test_pattern,{}" *) (* DowngradeIPIdentifiedWarnings = "yes" *) (* IP_DEFINITION_SOURCE = "module_ref" *) 
(* X_CORE_INFO = "test_pattern,Vivado 2026.1" *) 
(* NotValidForBitStream *)
module system_design_test_pattern_0_0
   (pixel_x_i,
    pixel_y_i,
    hsync_i,
    vsync_i,
    active_i,
    rgb_o,
    hsync_o,
    vsync_o,
    active_video_o);
  input [11:0]pixel_x_i;
  input [10:0]pixel_y_i;
  input hsync_i;
  input vsync_i;
  input active_i;
  output [23:0]rgb_o;
  output hsync_o;
  output vsync_o;
  output active_video_o;

  wire active_i;
  wire hsync_i;
  wire [11:0]pixel_x_i;
  wire [10:0]pixel_y_i;
  wire [23:7]\^rgb_o ;
  wire vsync_i;

  assign active_video_o = active_i;
  assign hsync_o = hsync_i;
  assign rgb_o[23] = \^rgb_o [23];
  assign rgb_o[22] = \^rgb_o [23];
  assign rgb_o[21] = \^rgb_o [23];
  assign rgb_o[20] = \^rgb_o [23];
  assign rgb_o[19] = \^rgb_o [23];
  assign rgb_o[18] = \^rgb_o [23];
  assign rgb_o[17] = \^rgb_o [23];
  assign rgb_o[16] = \^rgb_o [23];
  assign rgb_o[15] = \^rgb_o [15];
  assign rgb_o[14] = \^rgb_o [15];
  assign rgb_o[13] = \^rgb_o [15];
  assign rgb_o[12] = \^rgb_o [15];
  assign rgb_o[11] = \^rgb_o [15];
  assign rgb_o[10] = \^rgb_o [15];
  assign rgb_o[9] = \^rgb_o [15];
  assign rgb_o[8] = \^rgb_o [15];
  assign rgb_o[7] = \^rgb_o [7];
  assign rgb_o[6] = \^rgb_o [7];
  assign rgb_o[5] = \^rgb_o [7];
  assign rgb_o[4] = \^rgb_o [7];
  assign rgb_o[3] = \^rgb_o [7];
  assign rgb_o[2] = \^rgb_o [7];
  assign rgb_o[1] = \^rgb_o [7];
  assign rgb_o[0] = \^rgb_o [7];
  assign vsync_o = vsync_i;
  system_design_test_pattern_0_0_test_pattern inst
       (.active_i(active_i),
        .pixel_x_i(pixel_x_i),
        .pixel_y_i(pixel_y_i[10:4]),
        .rgb_o({\^rgb_o [23],\^rgb_o [15],\^rgb_o [7]}));
endmodule

(* ORIG_REF_NAME = "test_pattern" *) 
module system_design_test_pattern_0_0_test_pattern
   (rgb_o,
    pixel_x_i,
    pixel_y_i,
    active_i);
  output [2:0]rgb_o;
  input [11:0]pixel_x_i;
  input [6:0]pixel_y_i;
  input active_i;

  wire active_i;
  wire [11:0]pixel_x_i;
  wire [6:0]pixel_y_i;
  wire red1__0_carry__0_i_1_n_0;
  wire red1__0_carry__0_i_2_n_0;
  wire red1__0_carry__0_i_3_n_0;
  wire red1__0_carry__0_i_4_n_0;
  wire red1__0_carry__0_i_5_n_0;
  wire red1__0_carry__0_i_6_n_0;
  wire red1__0_carry__0_i_7_n_0;
  wire red1__0_carry__0_i_8_n_0;
  wire red1__0_carry__0_n_0;
  wire red1__0_carry__0_n_1;
  wire red1__0_carry__0_n_2;
  wire red1__0_carry__0_n_3;
  wire red1__0_carry__1_i_1_n_0;
  wire red1__0_carry__1_i_2_n_0;
  wire red1__0_carry__1_i_3_n_0;
  wire red1__0_carry__1_i_4_n_0;
  wire red1__0_carry__1_i_5_n_0;
  wire red1__0_carry__1_i_6_n_0;
  wire red1__0_carry__1_i_7_n_0;
  wire red1__0_carry__1_i_8_n_0;
  wire red1__0_carry__1_n_0;
  wire red1__0_carry__1_n_1;
  wire red1__0_carry__1_n_2;
  wire red1__0_carry__1_n_3;
  wire red1__0_carry__1_n_4;
  wire red1__0_carry__1_n_5;
  wire red1__0_carry__1_n_6;
  wire red1__0_carry__2_i_1_n_0;
  wire red1__0_carry__2_i_2_n_0;
  wire red1__0_carry__2_i_3_n_0;
  wire red1__0_carry__2_n_3;
  wire red1__0_carry__2_n_6;
  wire red1__0_carry__2_n_7;
  wire red1__0_carry_i_1_n_0;
  wire red1__0_carry_i_2_n_0;
  wire red1__0_carry_i_3_n_0;
  wire red1__0_carry_i_4_n_0;
  wire red1__0_carry_i_5_n_0;
  wire red1__0_carry_i_6_n_0;
  wire red1__0_carry_i_7_n_0;
  wire red1__0_carry_n_0;
  wire red1__0_carry_n_1;
  wire red1__0_carry_n_2;
  wire red1__0_carry_n_3;
  wire red1__31_carry__0_i_1_n_0;
  wire red1__31_carry__0_i_2_n_0;
  wire red1__31_carry__0_i_3_n_0;
  wire red1__31_carry__0_i_4_n_0;
  wire red1__31_carry__0_i_5_n_0;
  wire red1__31_carry__0_i_6_n_0;
  wire red1__31_carry__0_i_7_n_0;
  wire red1__31_carry__0_i_8_n_0;
  wire red1__31_carry__0_i_9_n_0;
  wire red1__31_carry__0_n_1;
  wire red1__31_carry__0_n_2;
  wire red1__31_carry__0_n_3;
  wire red1__31_carry_i_1_n_0;
  wire red1__31_carry_i_2_n_0;
  wire red1__31_carry_i_3_n_0;
  wire red1__31_carry_i_4_n_0;
  wire red1__31_carry_i_5_n_0;
  wire red1__31_carry_i_6_n_0;
  wire red1__31_carry_i_7_n_0;
  wire red1__31_carry_n_0;
  wire red1__31_carry_n_1;
  wire red1__31_carry_n_2;
  wire red1__31_carry_n_3;
  wire [2:0]rgb_o;
  wire \rgb_o[0]_INST_0_i_1_n_0 ;
  wire \rgb_o[16]_INST_0_i_1_n_0 ;
  wire \rgb_o[16]_INST_0_i_2_n_0 ;
  wire \rgb_o[16]_INST_0_i_3_n_0 ;
  wire \rgb_o[16]_INST_0_i_4_n_0 ;
  wire \rgb_o[16]_INST_0_i_5_n_0 ;
  wire \rgb_o[16]_INST_0_i_6_n_0 ;
  wire \rgb_o[16]_INST_0_i_7_n_0 ;
  wire \rgb_o[16]_INST_0_i_8_n_0 ;
  wire \rgb_o[8]_INST_0_i_1_n_0 ;
  wire [3:0]NLW_red1__0_carry_O_UNCONNECTED;
  wire [3:0]NLW_red1__0_carry__0_O_UNCONNECTED;
  wire [0:0]NLW_red1__0_carry__1_O_UNCONNECTED;
  wire [3:1]NLW_red1__0_carry__2_CO_UNCONNECTED;
  wire [3:2]NLW_red1__0_carry__2_O_UNCONNECTED;
  wire [3:0]NLW_red1__31_carry_O_UNCONNECTED;
  wire [3:3]NLW_red1__31_carry__0_CO_UNCONNECTED;
  wire [3:0]NLW_red1__31_carry__0_O_UNCONNECTED;

  (* ADDER_THRESHOLD = "35" *) 
  CARRY4 red1__0_carry
       (.CI(1'b0),
        .CO({red1__0_carry_n_0,red1__0_carry_n_1,red1__0_carry_n_2,red1__0_carry_n_3}),
        .CYINIT(1'b0),
        .DI({red1__0_carry_i_1_n_0,red1__0_carry_i_2_n_0,red1__0_carry_i_3_n_0,1'b0}),
        .O(NLW_red1__0_carry_O_UNCONNECTED[3:0]),
        .S({red1__0_carry_i_4_n_0,red1__0_carry_i_5_n_0,red1__0_carry_i_6_n_0,red1__0_carry_i_7_n_0}));
  (* ADDER_THRESHOLD = "35" *) 
  CARRY4 red1__0_carry__0
       (.CI(red1__0_carry_n_0),
        .CO({red1__0_carry__0_n_0,red1__0_carry__0_n_1,red1__0_carry__0_n_2,red1__0_carry__0_n_3}),
        .CYINIT(1'b0),
        .DI({red1__0_carry__0_i_1_n_0,red1__0_carry__0_i_2_n_0,red1__0_carry__0_i_3_n_0,red1__0_carry__0_i_4_n_0}),
        .O(NLW_red1__0_carry__0_O_UNCONNECTED[3:0]),
        .S({red1__0_carry__0_i_5_n_0,red1__0_carry__0_i_6_n_0,red1__0_carry__0_i_7_n_0,red1__0_carry__0_i_8_n_0}));
  LUT3 #(
    .INIT(8'hB2)) 
    red1__0_carry__0_i_1
       (.I0(pixel_x_i[9]),
        .I1(pixel_x_i[6]),
        .I2(pixel_x_i[4]),
        .O(red1__0_carry__0_i_1_n_0));
  LUT3 #(
    .INIT(8'hB2)) 
    red1__0_carry__0_i_2
       (.I0(pixel_x_i[8]),
        .I1(pixel_x_i[5]),
        .I2(pixel_x_i[3]),
        .O(red1__0_carry__0_i_2_n_0));
  LUT3 #(
    .INIT(8'hB2)) 
    red1__0_carry__0_i_3
       (.I0(pixel_x_i[7]),
        .I1(pixel_x_i[4]),
        .I2(pixel_x_i[2]),
        .O(red1__0_carry__0_i_3_n_0));
  LUT3 #(
    .INIT(8'hB2)) 
    red1__0_carry__0_i_4
       (.I0(pixel_x_i[6]),
        .I1(pixel_x_i[3]),
        .I2(pixel_x_i[1]),
        .O(red1__0_carry__0_i_4_n_0));
  LUT6 #(
    .INIT(64'hB24D4DB24DB2B24D)) 
    red1__0_carry__0_i_5
       (.I0(pixel_x_i[4]),
        .I1(pixel_x_i[6]),
        .I2(pixel_x_i[9]),
        .I3(pixel_x_i[5]),
        .I4(pixel_x_i[7]),
        .I5(pixel_x_i[10]),
        .O(red1__0_carry__0_i_5_n_0));
  LUT6 #(
    .INIT(64'hB24D4DB24DB2B24D)) 
    red1__0_carry__0_i_6
       (.I0(pixel_x_i[3]),
        .I1(pixel_x_i[5]),
        .I2(pixel_x_i[8]),
        .I3(pixel_x_i[4]),
        .I4(pixel_x_i[6]),
        .I5(pixel_x_i[9]),
        .O(red1__0_carry__0_i_6_n_0));
  LUT6 #(
    .INIT(64'hB24D4DB24DB2B24D)) 
    red1__0_carry__0_i_7
       (.I0(pixel_x_i[2]),
        .I1(pixel_x_i[4]),
        .I2(pixel_x_i[7]),
        .I3(pixel_x_i[3]),
        .I4(pixel_x_i[5]),
        .I5(pixel_x_i[8]),
        .O(red1__0_carry__0_i_7_n_0));
  LUT6 #(
    .INIT(64'hB24D4DB24DB2B24D)) 
    red1__0_carry__0_i_8
       (.I0(pixel_x_i[1]),
        .I1(pixel_x_i[3]),
        .I2(pixel_x_i[6]),
        .I3(pixel_x_i[2]),
        .I4(pixel_x_i[4]),
        .I5(pixel_x_i[7]),
        .O(red1__0_carry__0_i_8_n_0));
  (* ADDER_THRESHOLD = "35" *) 
  CARRY4 red1__0_carry__1
       (.CI(red1__0_carry__0_n_0),
        .CO({red1__0_carry__1_n_0,red1__0_carry__1_n_1,red1__0_carry__1_n_2,red1__0_carry__1_n_3}),
        .CYINIT(1'b0),
        .DI({red1__0_carry__1_i_1_n_0,red1__0_carry__1_i_2_n_0,red1__0_carry__1_i_3_n_0,red1__0_carry__1_i_4_n_0}),
        .O({red1__0_carry__1_n_4,red1__0_carry__1_n_5,red1__0_carry__1_n_6,NLW_red1__0_carry__1_O_UNCONNECTED[0]}),
        .S({red1__0_carry__1_i_5_n_0,red1__0_carry__1_i_6_n_0,red1__0_carry__1_i_7_n_0,red1__0_carry__1_i_8_n_0}));
  LUT2 #(
    .INIT(4'h2)) 
    red1__0_carry__1_i_1
       (.I0(pixel_x_i[8]),
        .I1(pixel_x_i[10]),
        .O(red1__0_carry__1_i_1_n_0));
  LUT2 #(
    .INIT(4'h2)) 
    red1__0_carry__1_i_2
       (.I0(pixel_x_i[7]),
        .I1(pixel_x_i[9]),
        .O(red1__0_carry__1_i_2_n_0));
  LUT3 #(
    .INIT(8'hB2)) 
    red1__0_carry__1_i_3
       (.I0(pixel_x_i[11]),
        .I1(pixel_x_i[8]),
        .I2(pixel_x_i[6]),
        .O(red1__0_carry__1_i_3_n_0));
  LUT3 #(
    .INIT(8'hB2)) 
    red1__0_carry__1_i_4
       (.I0(pixel_x_i[10]),
        .I1(pixel_x_i[7]),
        .I2(pixel_x_i[5]),
        .O(red1__0_carry__1_i_4_n_0));
  LUT4 #(
    .INIT(16'hB44B)) 
    red1__0_carry__1_i_5
       (.I0(pixel_x_i[10]),
        .I1(pixel_x_i[8]),
        .I2(pixel_x_i[11]),
        .I3(pixel_x_i[9]),
        .O(red1__0_carry__1_i_5_n_0));
  LUT4 #(
    .INIT(16'hB44B)) 
    red1__0_carry__1_i_6
       (.I0(pixel_x_i[9]),
        .I1(pixel_x_i[7]),
        .I2(pixel_x_i[10]),
        .I3(pixel_x_i[8]),
        .O(red1__0_carry__1_i_6_n_0));
  LUT5 #(
    .INIT(32'h4DB2B24D)) 
    red1__0_carry__1_i_7
       (.I0(pixel_x_i[6]),
        .I1(pixel_x_i[8]),
        .I2(pixel_x_i[11]),
        .I3(pixel_x_i[9]),
        .I4(pixel_x_i[7]),
        .O(red1__0_carry__1_i_7_n_0));
  LUT6 #(
    .INIT(64'hB24D4DB24DB2B24D)) 
    red1__0_carry__1_i_8
       (.I0(pixel_x_i[5]),
        .I1(pixel_x_i[7]),
        .I2(pixel_x_i[10]),
        .I3(pixel_x_i[6]),
        .I4(pixel_x_i[8]),
        .I5(pixel_x_i[11]),
        .O(red1__0_carry__1_i_8_n_0));
  (* ADDER_THRESHOLD = "35" *) 
  CARRY4 red1__0_carry__2
       (.CI(red1__0_carry__1_n_0),
        .CO({NLW_red1__0_carry__2_CO_UNCONNECTED[3:1],red1__0_carry__2_n_3}),
        .CYINIT(1'b0),
        .DI({1'b0,1'b0,1'b0,red1__0_carry__2_i_1_n_0}),
        .O({NLW_red1__0_carry__2_O_UNCONNECTED[3:2],red1__0_carry__2_n_6,red1__0_carry__2_n_7}),
        .S({1'b0,1'b0,red1__0_carry__2_i_2_n_0,red1__0_carry__2_i_3_n_0}));
  LUT2 #(
    .INIT(4'h2)) 
    red1__0_carry__2_i_1
       (.I0(pixel_x_i[9]),
        .I1(pixel_x_i[11]),
        .O(red1__0_carry__2_i_1_n_0));
  LUT2 #(
    .INIT(4'h9)) 
    red1__0_carry__2_i_2
       (.I0(pixel_x_i[10]),
        .I1(pixel_x_i[11]),
        .O(red1__0_carry__2_i_2_n_0));
  LUT3 #(
    .INIT(8'h4B)) 
    red1__0_carry__2_i_3
       (.I0(pixel_x_i[11]),
        .I1(pixel_x_i[9]),
        .I2(pixel_x_i[10]),
        .O(red1__0_carry__2_i_3_n_0));
  LUT3 #(
    .INIT(8'hB2)) 
    red1__0_carry_i_1
       (.I0(pixel_x_i[5]),
        .I1(pixel_x_i[2]),
        .I2(pixel_x_i[0]),
        .O(red1__0_carry_i_1_n_0));
  LUT3 #(
    .INIT(8'h69)) 
    red1__0_carry_i_2
       (.I0(pixel_x_i[5]),
        .I1(pixel_x_i[2]),
        .I2(pixel_x_i[0]),
        .O(red1__0_carry_i_2_n_0));
  LUT2 #(
    .INIT(4'hB)) 
    red1__0_carry_i_3
       (.I0(pixel_x_i[3]),
        .I1(pixel_x_i[0]),
        .O(red1__0_carry_i_3_n_0));
  LUT6 #(
    .INIT(64'hB24D4DB24DB2B24D)) 
    red1__0_carry_i_4
       (.I0(pixel_x_i[0]),
        .I1(pixel_x_i[2]),
        .I2(pixel_x_i[5]),
        .I3(pixel_x_i[1]),
        .I4(pixel_x_i[3]),
        .I5(pixel_x_i[6]),
        .O(red1__0_carry_i_4_n_0));
  LUT5 #(
    .INIT(32'h69966969)) 
    red1__0_carry_i_5
       (.I0(pixel_x_i[0]),
        .I1(pixel_x_i[2]),
        .I2(pixel_x_i[5]),
        .I3(pixel_x_i[1]),
        .I4(pixel_x_i[4]),
        .O(red1__0_carry_i_5_n_0));
  LUT4 #(
    .INIT(16'h2DD2)) 
    red1__0_carry_i_6
       (.I0(pixel_x_i[0]),
        .I1(pixel_x_i[3]),
        .I2(pixel_x_i[4]),
        .I3(pixel_x_i[1]),
        .O(red1__0_carry_i_6_n_0));
  LUT2 #(
    .INIT(4'h6)) 
    red1__0_carry_i_7
       (.I0(pixel_x_i[3]),
        .I1(pixel_x_i[0]),
        .O(red1__0_carry_i_7_n_0));
  (* ADDER_THRESHOLD = "35" *) 
  CARRY4 red1__31_carry
       (.CI(1'b0),
        .CO({red1__31_carry_n_0,red1__31_carry_n_1,red1__31_carry_n_2,red1__31_carry_n_3}),
        .CYINIT(1'b0),
        .DI({red1__31_carry_i_1_n_0,red1__31_carry_i_2_n_0,red1__31_carry_i_3_n_0,1'b0}),
        .O(NLW_red1__31_carry_O_UNCONNECTED[3:0]),
        .S({red1__31_carry_i_4_n_0,red1__31_carry_i_5_n_0,red1__31_carry_i_6_n_0,red1__31_carry_i_7_n_0}));
  (* ADDER_THRESHOLD = "35" *) 
  CARRY4 red1__31_carry__0
       (.CI(red1__31_carry_n_0),
        .CO({NLW_red1__31_carry__0_CO_UNCONNECTED[3],red1__31_carry__0_n_1,red1__31_carry__0_n_2,red1__31_carry__0_n_3}),
        .CYINIT(1'b0),
        .DI({1'b0,red1__31_carry__0_i_1_n_0,red1__31_carry__0_i_2_n_0,red1__31_carry__0_i_3_n_0}),
        .O(NLW_red1__31_carry__0_O_UNCONNECTED[3:0]),
        .S({1'b0,red1__31_carry__0_i_4_n_0,red1__31_carry__0_i_5_n_0,red1__31_carry__0_i_6_n_0}));
  LUT6 #(
    .INIT(64'h000000000717E0C0)) 
    red1__31_carry__0_i_1
       (.I0(red1__0_carry__1_n_5),
        .I1(red1__0_carry__2_n_6),
        .I2(red1__0_carry__1_n_4),
        .I3(red1__0_carry__1_n_6),
        .I4(red1__0_carry__2_n_7),
        .I5(pixel_x_i[10]),
        .O(red1__31_carry__0_i_1_n_0));
  LUT6 #(
    .INIT(64'h4551411110041444)) 
    red1__31_carry__0_i_2
       (.I0(pixel_x_i[9]),
        .I1(red1__0_carry__1_n_4),
        .I2(red1__0_carry__2_n_7),
        .I3(red1__0_carry__1_n_5),
        .I4(red1__0_carry__1_n_6),
        .I5(red1__0_carry__2_n_6),
        .O(red1__31_carry__0_i_2_n_0));
  LUT5 #(
    .INIT(32'h00009666)) 
    red1__31_carry__0_i_3
       (.I0(red1__0_carry__2_n_7),
        .I1(red1__0_carry__1_n_5),
        .I2(red1__0_carry__1_n_4),
        .I3(red1__0_carry__1_n_6),
        .I4(pixel_x_i[8]),
        .O(red1__31_carry__0_i_3_n_0));
  LUT2 #(
    .INIT(4'h6)) 
    red1__31_carry__0_i_4
       (.I0(red1__31_carry__0_i_1_n_0),
        .I1(red1__31_carry__0_i_7_n_0),
        .O(red1__31_carry__0_i_4_n_0));
  LUT2 #(
    .INIT(4'h6)) 
    red1__31_carry__0_i_5
       (.I0(red1__31_carry__0_i_2_n_0),
        .I1(red1__31_carry__0_i_8_n_0),
        .O(red1__31_carry__0_i_5_n_0));
  LUT6 #(
    .INIT(64'h4F2525B0B0DADA4F)) 
    red1__31_carry__0_i_6
       (.I0(pixel_x_i[8]),
        .I1(red1__0_carry__1_n_6),
        .I2(red1__0_carry__1_n_4),
        .I3(red1__0_carry__2_n_7),
        .I4(red1__0_carry__1_n_5),
        .I5(red1__31_carry__0_i_9_n_0),
        .O(red1__31_carry__0_i_6_n_0));
  LUT6 #(
    .INIT(64'h0FE15A0FF00FF00F)) 
    red1__31_carry__0_i_7
       (.I0(red1__0_carry__1_n_5),
        .I1(red1__0_carry__1_n_6),
        .I2(pixel_x_i[11]),
        .I3(red1__0_carry__2_n_6),
        .I4(red1__0_carry__1_n_4),
        .I5(red1__0_carry__2_n_7),
        .O(red1__31_carry__0_i_7_n_0));
  LUT6 #(
    .INIT(64'h6655659966995999)) 
    red1__31_carry__0_i_8
       (.I0(pixel_x_i[10]),
        .I1(red1__0_carry__2_n_7),
        .I2(red1__0_carry__1_n_6),
        .I3(red1__0_carry__1_n_4),
        .I4(red1__0_carry__2_n_6),
        .I5(red1__0_carry__1_n_5),
        .O(red1__31_carry__0_i_8_n_0));
  (* SOFT_HLUTNM = "soft_lutpair1" *) 
  LUT2 #(
    .INIT(4'h6)) 
    red1__31_carry__0_i_9
       (.I0(red1__0_carry__2_n_6),
        .I1(pixel_x_i[9]),
        .O(red1__31_carry__0_i_9_n_0));
  LUT3 #(
    .INIT(8'h6F)) 
    red1__31_carry_i_1
       (.I0(red1__0_carry__1_n_6),
        .I1(red1__0_carry__1_n_4),
        .I2(pixel_x_i[7]),
        .O(red1__31_carry_i_1_n_0));
  LUT2 #(
    .INIT(4'h2)) 
    red1__31_carry_i_2
       (.I0(red1__0_carry__1_n_5),
        .I1(pixel_x_i[6]),
        .O(red1__31_carry_i_2_n_0));
  LUT2 #(
    .INIT(4'hB)) 
    red1__31_carry_i_3
       (.I0(red1__0_carry__1_n_6),
        .I1(pixel_x_i[5]),
        .O(red1__31_carry_i_3_n_0));
  LUT6 #(
    .INIT(64'h9CC6633963399CC6)) 
    red1__31_carry_i_4
       (.I0(pixel_x_i[7]),
        .I1(pixel_x_i[8]),
        .I2(red1__0_carry__1_n_6),
        .I3(red1__0_carry__1_n_4),
        .I4(red1__0_carry__1_n_5),
        .I5(red1__0_carry__2_n_7),
        .O(red1__31_carry_i_4_n_0));
  LUT5 #(
    .INIT(32'hB44B4BB4)) 
    red1__31_carry_i_5
       (.I0(pixel_x_i[6]),
        .I1(red1__0_carry__1_n_5),
        .I2(pixel_x_i[7]),
        .I3(red1__0_carry__1_n_6),
        .I4(red1__0_carry__1_n_4),
        .O(red1__31_carry_i_5_n_0));
  LUT4 #(
    .INIT(16'h2DD2)) 
    red1__31_carry_i_6
       (.I0(pixel_x_i[5]),
        .I1(red1__0_carry__1_n_6),
        .I2(pixel_x_i[6]),
        .I3(red1__0_carry__1_n_5),
        .O(red1__31_carry_i_6_n_0));
  LUT2 #(
    .INIT(4'h6)) 
    red1__31_carry_i_7
       (.I0(pixel_x_i[5]),
        .I1(red1__0_carry__1_n_6),
        .O(red1__31_carry_i_7_n_0));
  LUT6 #(
    .INIT(64'h0002000200028000)) 
    \rgb_o[0]_INST_0 
       (.I0(\rgb_o[16]_INST_0_i_4_n_0 ),
        .I1(red1__0_carry__2_n_7),
        .I2(red1__0_carry__1_n_4),
        .I3(red1__0_carry__2_n_6),
        .I4(red1__31_carry__0_n_1),
        .I5(\rgb_o[0]_INST_0_i_1_n_0 ),
        .O(rgb_o[0]));
  (* SOFT_HLUTNM = "soft_lutpair2" *) 
  LUT2 #(
    .INIT(4'h7)) 
    \rgb_o[0]_INST_0_i_1 
       (.I0(red1__0_carry__1_n_5),
        .I1(red1__0_carry__1_n_6),
        .O(\rgb_o[0]_INST_0_i_1_n_0 ));
  LUT6 #(
    .INIT(64'hFFCCCCCCFF8C8C8C)) 
    \rgb_o[16]_INST_0 
       (.I0(\rgb_o[16]_INST_0_i_1_n_0 ),
        .I1(\rgb_o[16]_INST_0_i_2_n_0 ),
        .I2(\rgb_o[16]_INST_0_i_3_n_0 ),
        .I3(\rgb_o[16]_INST_0_i_4_n_0 ),
        .I4(\rgb_o[16]_INST_0_i_5_n_0 ),
        .I5(\rgb_o[16]_INST_0_i_6_n_0 ),
        .O(rgb_o[2]));
  LUT2 #(
    .INIT(4'h2)) 
    \rgb_o[16]_INST_0_i_1 
       (.I0(red1__31_carry__0_n_1),
        .I1(red1__0_carry__1_n_5),
        .O(\rgb_o[16]_INST_0_i_1_n_0 ));
  (* SOFT_HLUTNM = "soft_lutpair1" *) 
  LUT3 #(
    .INIT(8'h10)) 
    \rgb_o[16]_INST_0_i_2 
       (.I0(red1__0_carry__2_n_7),
        .I1(red1__0_carry__2_n_6),
        .I2(\rgb_o[16]_INST_0_i_4_n_0 ),
        .O(\rgb_o[16]_INST_0_i_2_n_0 ));
  (* SOFT_HLUTNM = "soft_lutpair2" *) 
  LUT2 #(
    .INIT(4'hE)) 
    \rgb_o[16]_INST_0_i_3 
       (.I0(red1__0_carry__1_n_5),
        .I1(red1__0_carry__1_n_6),
        .O(\rgb_o[16]_INST_0_i_3_n_0 ));
  LUT2 #(
    .INIT(4'h8)) 
    \rgb_o[16]_INST_0_i_4 
       (.I0(\rgb_o[16]_INST_0_i_7_n_0 ),
        .I1(\rgb_o[16]_INST_0_i_8_n_0 ),
        .O(\rgb_o[16]_INST_0_i_4_n_0 ));
  LUT6 #(
    .INIT(64'h0080000000000000)) 
    \rgb_o[16]_INST_0_i_5 
       (.I0(red1__0_carry__2_n_7),
        .I1(red1__0_carry__1_n_4),
        .I2(red1__0_carry__2_n_6),
        .I3(red1__31_carry__0_n_1),
        .I4(red1__0_carry__1_n_5),
        .I5(red1__0_carry__1_n_6),
        .O(\rgb_o[16]_INST_0_i_5_n_0 ));
  (* SOFT_HLUTNM = "soft_lutpair0" *) 
  LUT4 #(
    .INIT(16'h0040)) 
    \rgb_o[16]_INST_0_i_6 
       (.I0(red1__31_carry__0_n_1),
        .I1(red1__0_carry__1_n_5),
        .I2(red1__0_carry__1_n_6),
        .I3(red1__0_carry__1_n_4),
        .O(\rgb_o[16]_INST_0_i_6_n_0 ));
  LUT6 #(
    .INIT(64'h0000015500000000)) 
    \rgb_o[16]_INST_0_i_7 
       (.I0(pixel_x_i[11]),
        .I1(pixel_x_i[9]),
        .I2(pixel_x_i[8]),
        .I3(pixel_x_i[10]),
        .I4(pixel_y_i[6]),
        .I5(active_i),
        .O(\rgb_o[16]_INST_0_i_7_n_0 ));
  LUT6 #(
    .INIT(64'h11155555FFFFFFFF)) 
    \rgb_o[16]_INST_0_i_8 
       (.I0(pixel_y_i[4]),
        .I1(pixel_y_i[3]),
        .I2(pixel_y_i[0]),
        .I3(pixel_y_i[1]),
        .I4(pixel_y_i[2]),
        .I5(pixel_y_i[5]),
        .O(\rgb_o[16]_INST_0_i_8_n_0 ));
  LUT6 #(
    .INIT(64'hF888FF88F888F888)) 
    \rgb_o[8]_INST_0 
       (.I0(\rgb_o[16]_INST_0_i_4_n_0 ),
        .I1(\rgb_o[16]_INST_0_i_5_n_0 ),
        .I2(\rgb_o[8]_INST_0_i_1_n_0 ),
        .I3(\rgb_o[16]_INST_0_i_2_n_0 ),
        .I4(red1__0_carry__1_n_6),
        .I5(red1__31_carry__0_n_1),
        .O(rgb_o[1]));
  (* SOFT_HLUTNM = "soft_lutpair0" *) 
  LUT4 #(
    .INIT(16'h0444)) 
    \rgb_o[8]_INST_0_i_1 
       (.I0(red1__31_carry__0_n_1),
        .I1(red1__0_carry__1_n_6),
        .I2(red1__0_carry__1_n_4),
        .I3(red1__0_carry__1_n_5),
        .O(\rgb_o[8]_INST_0_i_1_n_0 ));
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
