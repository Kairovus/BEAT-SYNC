set repo_root [file normalize [file join [file dirname [info script]] ..]]
set project_file [file join $repo_root BEAT-SYNC.xpr]
set tb_file [file join $repo_root hardware sim tb_video_timing.vhd]

open_project $project_file
source [file join $repo_root vivado add_rtl_sources.tcl]

set sim_fileset [get_filesets sim_1]
if {![llength [get_files -quiet -all -of_objects $sim_fileset $tb_file]]} {
    add_files -fileset sim_1 -norecurse $tb_file
}
set file_object [get_files -quiet -all -of_objects $sim_fileset $tb_file]
set_property file_type {VHDL 2008} $file_object
set_property top tb_video_timing $sim_fileset
update_compile_order -fileset sim_1

launch_simulation -mode behavioral
run all
close_sim
quit
