set repo_root [file normalize [file join [file dirname [info script]] ..]]
set project_file [file join $repo_root BEAT-SYNC.xpr]
set bd_file [file join $repo_root BEAT-SYNC.srcs sources_1 bd system_design system_design.bd]
set xdc_file [file join $repo_root hardware constraints zybo_z7_10_hdmi.xdc]
set board_repo [file normalize [file join $repo_root .. vivado-boards-master vivado-boards-master new]]

foreach required_path [list $project_file $bd_file $xdc_file $board_repo] {
    if {![file exists $required_path]} {
        error "Required Milestone 3 input not found: $required_path"
    }
}

set_param board.repoPaths [list $board_repo]
open_project $project_file
open_bd_design $bd_file

if {![llength [get_bd_intf_ports -quiet hdmi_tx]]} {
    error "The system_design block design must expose the hdmi_tx TMDS interface."
}
validate_bd_design

set constraints [get_filesets constrs_1]
set constraint_file [get_files -quiet -all -of_objects $constraints $xdc_file]
if {![llength $constraint_file]} {
    add_files -fileset constrs_1 -norecurse $xdc_file
    set constraint_file [get_files -quiet -all -of_objects $constraints $xdc_file]
}
set_property USED_IN {synthesis implementation} $constraint_file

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

reset_run synth_1
launch_runs synth_1 -jobs 2
wait_on_run synth_1
set synth_status [get_property STATUS [get_runs synth_1]]
if {![string match "*Complete*" $synth_status]} {
    error "Vivado synthesis run did not complete successfully: $synth_status"
}
open_run synth_1

set expected_ports [list \
    {{hdmi_tx_clk_n} H17} \
    {{hdmi_tx_clk_p} H16} \
    {{hdmi_tx_data_n[0]} D20} \
    {{hdmi_tx_data_p[0]} D19} \
    {{hdmi_tx_data_n[1]} B20} \
    {{hdmi_tx_data_p[1]} C20} \
    {{hdmi_tx_data_n[2]} A20} \
    {{hdmi_tx_data_p[2]} B19}]

foreach expected $expected_ports {
    set port_name [lindex $expected 0]
    set expected_pin [lindex $expected 1]
    set port [get_ports -quiet $port_name]
    if {[llength $port] != 1} {
        error "Expected exactly one top-level HDMI port named $port_name."
    }
    set actual_pin [get_property PACKAGE_PIN $port]
    set actual_standard [get_property IOSTANDARD $port]
    if {$actual_pin ne $expected_pin || $actual_standard ne "TMDS_33"} {
        error "Incorrect HDMI constraint for $port_name: pin=$actual_pin, IOSTANDARD=$actual_standard"
    }
}

puts "Milestone 3 passed: HDMI TMDS ports resolve to Digilent Zybo Z7-10 pins with TMDS_33."
close_project
