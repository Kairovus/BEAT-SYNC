# Run the Milestone 2 behavioral testbenches with Vivado XSim.
set repo_root [file normalize [file join [file dirname [info script]] ..]]
set project_file [file join $repo_root BEAT-SYNC.xpr]

if {![file exists $project_file]} {
    error "BEAT-SYNC.xpr not found at $project_file"
}

open_project $project_file
source [file join $repo_root vivado add_rtl_sources.tcl]

set sim_fileset [get_filesets -quiet sim_1]
if {![llength $sim_fileset]} {
    error "Vivado project does not contain the sim_1 fileset."
}

set tb_files [list \
    [file join $repo_root hardware sim tb_video_timing.vhd] \
    [file join $repo_root hardware sim tb_test_pattern.vhd]]

foreach tb_file $tb_files {
    if {![llength [get_files -quiet -all -of_objects $sim_fileset $tb_file]]} {
        add_files -fileset sim_1 -norecurse $tb_file
    }
    set file_object [get_files -quiet -all -of_objects $sim_fileset $tb_file]
    if {[llength $file_object]} {
        set_property file_type {VHDL 2008} $file_object
    }
}

update_compile_order -fileset sim_1

foreach top_name {tb_video_timing tb_test_pattern} {
    set_property top $top_name [get_filesets sim_1]
    update_compile_order -fileset sim_1
    launch_simulation -mode behavioral
    run all
    close_sim
}
puts "Milestone 2 simulation runner completed both testbenches."
