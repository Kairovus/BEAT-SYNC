set repo_root [file normalize [file join [file dirname [info script]] ..]]
set project_file [file join $repo_root BEAT-SYNC.xpr]
set bd_file [file join $repo_root BEAT-SYNC.srcs sources_1 bd system_design system_design.bd]
set xdc_file [file join $repo_root hardware constraints zybo_z7_10_hdmi.xdc]
set debug_xdc_file [file join $repo_root hardware constraints hdmi_clock_debug.xdc]
set board_repo [file normalize [file join $repo_root .. vivado-boards-master vivado-boards-master new]]

foreach required_path [list $project_file $bd_file $xdc_file $debug_xdc_file $board_repo] {
    if {![file exists $required_path]} {
        error "Required HDMI clock diagnostic input not found: $required_path"
    }
}

set_param board.repoPaths [list $board_repo]
open_project $project_file
source [file join $repo_root vivado add_rtl_sources.tcl]
open_bd_design $bd_file

foreach pin_name {rst_axi/aux_reset_in rst_pixel/aux_reset_in} {
    set aux_reset_pin [get_bd_pins -quiet $pin_name]
    set aux_reset_net [get_bd_nets -quiet -of_objects $aux_reset_pin]
    if {[llength $aux_reset_pin] != 1 || [llength $aux_reset_net] != 1} {
        error "Could not resolve the active-low auxiliary reset connection for $pin_name."
    }
    disconnect_bd_net $aux_reset_net $aux_reset_pin
}
connect_bd_net [get_bd_pins tie_high/dout] [get_bd_pins rst_axi/aux_reset_in] [get_bd_pins rst_pixel/aux_reset_in]

set video_reset_port [get_bd_ports -quiet video_reset_asserted]
if {[llength $video_reset_port]} {
    delete_bd_objs $video_reset_port
}

set heartbeat_cell [get_bd_cells -quiet fclk_heartbeat_0]
if {![llength $heartbeat_cell]} {
    set heartbeat_cell [create_bd_cell -type module -reference fclk_heartbeat fclk_heartbeat_0]
}
set heartbeat_clk [get_bd_pins -quiet fclk_heartbeat_0/clk_i]
set heartbeat_led [get_bd_pins -quiet fclk_heartbeat_0/led_o]
if {[llength $heartbeat_clk] != 1 || [llength $heartbeat_led] != 1} {
    error "Could not resolve the FCLK heartbeat pins."
}
if {![llength [get_bd_nets -quiet -of_objects $heartbeat_clk]]} {
    connect_bd_net [get_bd_pins processing_system7_0/FCLK_CLK0] $heartbeat_clk
}
set heartbeat_port [get_bd_ports -quiet fclk_clock_alive]
if {![llength $heartbeat_port]} {
    set heartbeat_port [create_bd_port -dir O fclk_clock_alive]
    connect_bd_net $heartbeat_led $heartbeat_port
}

foreach {port_name pin_name} {
    hdmi_clock_locked clk_wiz_0/locked
    ps_reset_asserted reset_polarity/Res
    clock_wizard_reset rst_axi/peripheral_reset
} {
    set source_pin [get_bd_pins -quiet $pin_name]
    if {[llength $source_pin] != 1} {
        error "Could not resolve diagnostic source pin $pin_name."
    }
    set debug_port [get_bd_ports -quiet $port_name]
    if {![llength $debug_port]} {
        set debug_port [create_bd_port -dir O $port_name]
        connect_bd_net $source_pin $debug_port
    }
}

validate_bd_design
save_bd_design

set constraints [get_filesets constrs_1]
set constraint_file [get_files -quiet -all -of_objects $constraints $xdc_file]
if {![llength $constraint_file]} {
    add_files -fileset constrs_1 -norecurse $xdc_file
    set constraint_file [get_files -quiet -all -of_objects $constraints $xdc_file]
}
set_property USED_IN {synthesis implementation} $constraint_file
set debug_constraint_file [get_files -quiet -all -of_objects $constraints $debug_xdc_file]
if {![llength $debug_constraint_file]} {
    add_files -fileset constrs_1 -norecurse $debug_xdc_file
    set debug_constraint_file [get_files -quiet -all -of_objects $constraints $debug_xdc_file]
}
set_property USED_IN {implementation} $debug_constraint_file

generate_target all [get_files $bd_file]
set wrapper [make_wrapper -files [get_files $bd_file] -top]
if {![llength $wrapper]} {
    error "Vivado did not generate the system_design top-level wrapper."
}
if {![llength [get_files -quiet -all -of_objects [get_filesets sources_1] $wrapper]]} {
    add_files -norecurse -fileset sources_1 $wrapper
}
set_property top system_design_wrapper [get_filesets sources_1]
update_compile_order -fileset sources_1

reset_run impl_1
reset_run synth_1
launch_runs synth_1 -jobs 2
wait_on_run synth_1
set synth_status [get_property STATUS [get_runs synth_1]]
if {![string match "*Complete*" $synth_status]} {
    error "Synthesis did not complete successfully: $synth_status"
}

launch_runs impl_1 -to_step write_bitstream -jobs 2
wait_on_run impl_1
set impl_status [get_property STATUS [get_runs impl_1]]
if {![string match "*Complete*" $impl_status]} {
    error "Implementation/bitstream generation did not complete successfully: $impl_status"
}

puts "HDMI clock diagnostic bitstream generated; LED outputs show pixel lock and reset states."
close_project
