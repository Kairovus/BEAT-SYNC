# Run from Vivado with the BEAT-SYNC project open.
# This intentionally does not add an XDC: use the exact Zybo Z7-10 master XDC
# after verifying the board revision and HDMI/button pin names.
set project_root [file normalize [file join [file dirname [info script]] ..]]
set rtl_files [glob -nocomplain -directory [file join $project_root rtl] *.vhd]

if {[llength $rtl_files] == 0} {
    error "No RTL files found under $project_root/rtl"
}

add_files -norecurse $rtl_files
set_property file_type {VHDL 2008} [get_files $rtl_files]
update_compile_order -fileset sources_1
puts "Added [llength $rtl_files] VHDL files. Add the PS7/IP block design and board XDC next."
