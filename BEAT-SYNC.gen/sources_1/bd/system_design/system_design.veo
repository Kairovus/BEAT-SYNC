// Copyright 1986-2022 Xilinx, Inc. All Rights Reserved.
// Copyright 2022-2026 Advanced Micro Devices, Inc. All Rights Reserved.
// -------------------------------------------------------------------------------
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

// MODULE VLNV: amd.com:blockdesign:system_design:1.0

// The following must be inserted into your Verilog file for this
// module to be instantiated. Change the instance name and port connections
// (in parentheses) to your own signal names.

// INST_TAG     ------ Begin cut for INSTANTIATION Template ------
system_design your_instance_name (
  .DDR_cas_n(DDR_cas_n), // inout wire DDR_cas_n
  .DDR_cke(DDR_cke), // inout wire DDR_cke
  .DDR_ck_n(DDR_ck_n), // inout wire DDR_ck_n
  .DDR_ck_p(DDR_ck_p), // inout wire DDR_ck_p
  .DDR_cs_n(DDR_cs_n), // inout wire DDR_cs_n
  .DDR_reset_n(DDR_reset_n), // inout wire DDR_reset_n
  .DDR_odt(DDR_odt), // inout wire DDR_odt
  .DDR_ras_n(DDR_ras_n), // inout wire DDR_ras_n
  .DDR_we_n(DDR_we_n), // inout wire DDR_we_n
  .DDR_ba(DDR_ba), // inout wire [2:0] DDR_ba
  .DDR_addr(DDR_addr), // inout wire [14:0] DDR_addr
  .DDR_dm(DDR_dm), // inout wire [3:0] DDR_dm
  .DDR_dq(DDR_dq), // inout wire [31:0] DDR_dq
  .DDR_dqs_n(DDR_dqs_n), // inout wire [3:0] DDR_dqs_n
  .DDR_dqs_p(DDR_dqs_p), // inout wire [3:0] DDR_dqs_p
  .FIXED_IO_mio(FIXED_IO_mio), // inout wire [53:0] FIXED_IO_mio
  .FIXED_IO_ddr_vrn(FIXED_IO_ddr_vrn), // inout wire FIXED_IO_ddr_vrn
  .FIXED_IO_ddr_vrp(FIXED_IO_ddr_vrp), // inout wire FIXED_IO_ddr_vrp
  .FIXED_IO_ps_srstb(FIXED_IO_ps_srstb), // inout wire FIXED_IO_ps_srstb
  .FIXED_IO_ps_clk(FIXED_IO_ps_clk), // inout wire FIXED_IO_ps_clk
  .FIXED_IO_ps_porb(FIXED_IO_ps_porb), // inout wire FIXED_IO_ps_porb
  .hdmi_clock_locked(hdmi_clock_locked), // output wire hdmi_clock_locked
  .ps_reset_asserted(ps_reset_asserted), // output wire [0:0] ps_reset_asserted
  .clock_wizard_reset(clock_wizard_reset), // output wire [0:0] clock_wizard_reset
  .fclk_clock_alive(fclk_clock_alive), // output wire fclk_clock_alive
  .hdmi_tx_clk_p(hdmi_tx_clk_p), // output wire hdmi_tx_clk_p
  .hdmi_tx_clk_n(hdmi_tx_clk_n), // output wire hdmi_tx_clk_n
  .hdmi_tx_data_p(hdmi_tx_data_p), // output wire [2:0] hdmi_tx_data_p
  .hdmi_tx_data_n(hdmi_tx_data_n), // output wire [2:0] hdmi_tx_data_n
  .button_i(button_i), // input wire [3:0] button_i
  .ac_mclk(ac_mclk), // output wire ac_mclk
  .ac_bclk(ac_bclk), // output wire ac_bclk
  .ac_pblrc(ac_pblrc), // output wire ac_pblrc
  .ac_pbdat(ac_pbdat), // output wire ac_pbdat
  .ac_muten(ac_muten), // output wire ac_muten
  .ac_scl(ac_scl), // inout wire ac_scl
  .ac_sda(ac_sda), // inout wire ac_sda
  .sw_i(sw_i) // input wire [3:0] sw_i
);
// INST_TAG_END ------  End cut for INSTANTIATION Template  ------

// You must compile the wrapper file system_design.v when simulating
// the module, system_design. When compiling the wrapper file, be sure to
// reference the Verilog simulation library.
