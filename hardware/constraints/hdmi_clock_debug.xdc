# Diagnostic LEDs: LD0=clock lock, LD1=PS reset, LD2=clock-wizard reset,
# LD3=video reset. Reset indicators are active high.
set_property -dict { PACKAGE_PIN M14 IOSTANDARD LVCMOS33 } [get_ports { hdmi_clock_locked }]
set_property -dict { PACKAGE_PIN M15 IOSTANDARD LVCMOS33 } [get_ports { ps_reset_asserted }]
set_property -dict { PACKAGE_PIN G14 IOSTANDARD LVCMOS33 } [get_ports { clock_wizard_reset }]
set_property -dict { PACKAGE_PIN D18 IOSTANDARD LVCMOS33 } [get_ports { video_reset_asserted }]
