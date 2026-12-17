# Four onboard slide switches (SW0..SW3) for Digilent Zybo Z7-10.
# Pin locations and LVCMOS33 I/O standard verified from Digilent's official
# Zybo-Z7-Master.xdc: https://github.com/Digilent/digilent-xdc
set_property -dict { PACKAGE_PIN G15 IOSTANDARD LVCMOS33 } [get_ports { sw_i[0] }]
set_property -dict { PACKAGE_PIN P15 IOSTANDARD LVCMOS33 } [get_ports { sw_i[1] }]
set_property -dict { PACKAGE_PIN W13 IOSTANDARD LVCMOS33 } [get_ports { sw_i[2] }]
set_property -dict { PACKAGE_PIN T16 IOSTANDARD LVCMOS33 } [get_ports { sw_i[3] }]
