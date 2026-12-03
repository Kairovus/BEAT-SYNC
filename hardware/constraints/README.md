# Board constraints

`zybo_z7_10_hdmi.xdc` contains only the HDMI TX pin and I/O-standard
assignments. Pin locations and `TMDS_33` values are taken from the official
Digilent [Zybo-Z7-Master.xdc](https://github.com/Digilent/digilent-xdc/blob/master/Zybo-Z7-Master.xdc),
which identifies itself as Rev B and compatible with Zybo Z7-10 and Zybo
Z7-20. The constraint port names match the `hdmi_tx` TMDS interface exposed
by `system_design.bd`.

The XDC is added to the Vivado project by
`vivado/03_integrate_hdmi_constraints.tcl`. Before connecting physical
hardware, confirm the board revision and connector against the board
schematic. No HDMI audio or external output-delay constraint is included.
