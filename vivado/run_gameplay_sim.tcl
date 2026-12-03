# Run the gameplay multi-lane hit, chord scoring, note expiry, song clock,
# and full beat_sync_core end-to-end testbenches in Vivado XSim.
set repo_root [file normalize [file join [file dirname [info script]] ..]]
set project_file [file join $repo_root BEAT-SYNC.xpr]

if {![file exists $project_file]} {
    error "BEAT-SYNC.xpr not found at $project_file"
}

set opened_here 0
if {[llength [current_project -quiet]] == 0} {
    open_project $project_file
    set opened_here 1
}

source [file join $repo_root vivado add_rtl_sources.tcl]

set sim_fileset [get_filesets -quiet sim_1]
if {![llength $sim_fileset]} {
    error "Vivado project does not contain the sim_1 fileset."
}

set tb_files [list \
    [file join $repo_root hardware sim tb_hit_detector.vhd] \
    [file join $repo_root hardware sim tb_gameplay_chords.vhd] \
    [file join $repo_root hardware sim tb_beat_sync_core.vhd]]

foreach tb_file $tb_files {
    if {[find_fileset_file $sim_fileset $tb_file] eq ""} {
        add_files -fileset sim_1 -norecurse [list $tb_file]
    }
    set file_object [find_fileset_file $sim_fileset $tb_file]
    if {$file_object ne ""} {
        set_property file_type {VHDL 2008} $file_object
    } else {
        error "Failed to register simulation testbench: $tb_file"
    }
}

set_property -name {xsim.simulate.runtime} -value {all} -objects $sim_fileset
update_compile_order -fileset sim_1

foreach top_name {tb_hit_detector tb_gameplay_chords tb_beat_sync_core} {
    set_property top $top_name $sim_fileset
    update_compile_order -fileset sim_1
    catch { reset_simulation -simset $sim_fileset -mode behavioral }
    launch_simulation -mode behavioral
    close_sim
}

puts "Gameplay simulation runner completed all three testbenches."
if {$opened_here} {
    close_project
}
