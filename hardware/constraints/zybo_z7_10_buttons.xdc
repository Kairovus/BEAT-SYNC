# Four onboard pushbuttons (BTN0..BTN3) for Digilent Zybo Z7-10.
# Pin locations and LVCMOS33 I/O standard verified from Digilent's official
# vivado-boards-master/new/board_files/zybo-z7-10/A.0/part0_pins.xml (btns_4bits).
set_property -dict { PACKAGE_PIN K18 IOSTANDARD LVCMOS33 } [get_ports { button_i[0] }]
set_property -dict { PACKAGE_PIN P16 IOSTANDARD LVCMOS33 } [get_ports { button_i[1] }]
set_property -dict { PACKAGE_PIN K19 IOSTANDARD LVCMOS33 } [get_ports { button_i[2] }]
set_property -dict { PACKAGE_PIN Y16 IOSTANDARD LVCMOS33 } [get_ports { button_i[3] }]
