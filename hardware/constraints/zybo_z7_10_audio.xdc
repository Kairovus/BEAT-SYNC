# SSM2603 Audio Codec pins for the Digilent Zybo Z7-10.
# Pin locations and LVCMOS33 I/O standard are from Digilent's Zybo-Z7-Master.xdc.
set_property -dict { PACKAGE_PIN R19 IOSTANDARD LVCMOS33 } [get_ports { ac_bclk }]
set_property -dict { PACKAGE_PIN R17 IOSTANDARD LVCMOS33 } [get_ports { ac_mclk }]
set_property -dict { PACKAGE_PIN P18 IOSTANDARD LVCMOS33 } [get_ports { ac_muten }]
set_property -dict { PACKAGE_PIN R18 IOSTANDARD LVCMOS33 } [get_ports { ac_pbdat }]
set_property -dict { PACKAGE_PIN T19 IOSTANDARD LVCMOS33 } [get_ports { ac_pblrc }]
set_property -dict { PACKAGE_PIN N18 IOSTANDARD LVCMOS33 PULLUP true } [get_ports { ac_scl }]
set_property -dict { PACKAGE_PIN N17 IOSTANDARD LVCMOS33 PULLUP true } [get_ports { ac_sda }]
