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
open_bd_design $bd_file

foreach {port_name pin_name} {
    hdmi_clock_locked clk_wiz_0/locked
    ps_reset_asserted reset_polarity/Res
    clock_wizard_reset rst_axi/peripheral_reset
    video_reset_asserted rst_pixel/peripheral_reset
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
