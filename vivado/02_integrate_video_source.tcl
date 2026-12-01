# Add the synthesizable video source to the existing system_design BD.
set repo_root [file normalize [file join [file dirname [info script]] ..]]
set project_file [file join $repo_root BEAT-SYNC.xpr]
set board_repo [file normalize [file join $repo_root .. vivado-boards-master vivado-boards-master new]]
set ip_repo [file normalize [file join $repo_root .. vivado-library-master vivado-library-master]]
set bd_file [file join $repo_root BEAT-SYNC.srcs sources_1 bd system_design system_design.bd]

foreach required_path [list $project_file $board_repo $ip_repo $bd_file] {
    if {![file exists $required_path]} {
        error "Required existing project dependency not found: $required_path"
    }
}

set_param board.repoPaths [list $board_repo]
open_project $project_file
set_property ip_repo_paths [list $ip_repo] [current_project]
update_ip_catalog -rebuild
open_bd_design $bd_file

# Register existing video RTL in place and refresh compile order.
source [file join $repo_root vivado add_rtl_sources.tcl]
update_compile_order -fileset sources_1

set vtc [get_bd_cells v_tc_0]
set rgb [get_bd_cells rgb2dvi_0]
set tie_high [get_bd_cells tie_high]
set tie_low [get_bd_cells tie_low]
if {![llength $vtc] || ![llength $rgb]} {
    error "Milestone 1 VTC and RGB2DVI cells must exist before video-source integration."
}

# Replace the milestone-1 external video inputs with local VHDL modules.
foreach port_name {vtc_timing rgb_source} {
    set port [get_bd_intf_ports -quiet $port_name]
    if {[llength $port]} {
        set nets [get_bd_intf_nets -quiet -of_objects $port]
        if {[llength $nets]} { delete_bd_objs $nets }
        delete_bd_objs $port
    }
}

# The custom raster source owns pixel timing; VTC detects it and exposes
# programmable status over its AXI-Lite control interface.
set_property -dict [list \
    CONFIG.VIDEO_MODE {720p} \
    CONFIG.enable_generation {false} \
    CONFIG.enable_detection {true} \
    CONFIG.auto_generation_mode {false} \
    CONFIG.max_clocks_per_line {2048} \
    CONFIG.max_lines_per_frame {2048} \
    CONFIG.GEN_VIDEO_FORMAT {RGB}] $vtc

set det_clken [get_bd_pins -quiet v_tc_0/det_clken]
if {[llength $det_clken]} {
    set old_net [get_bd_nets -quiet -of_objects $det_clken]
    if {[llength $old_net]} { disconnect_bd_net -net [lindex $old_net 0] $det_clken }
    connect_bd_net [get_bd_pins tie_high/dout] $det_clken
}
set gen_clken [get_bd_pins -quiet v_tc_0/gen_clken]
if {[llength $gen_clken]} {
    set old_net [get_bd_nets -quiet -of_objects $gen_clken]
    if {[llength $old_net]} { disconnect_bd_net -net [lindex $old_net 0] $gen_clken }
    connect_bd_net [get_bd_pins tie_low/dout] $gen_clken
}

set timing_cell [get_bd_cells -quiet video_timing_0]
if {![llength $timing_cell]} {
    set timing_cell [create_bd_cell -type module -reference video_timing video_timing_0]
}
set pattern_cell [get_bd_cells -quiet test_pattern_0]
if {![llength $pattern_cell]} {
    set pattern_cell [create_bd_cell -type module -reference test_pattern test_pattern_0]
}

set timing_interfaces [get_bd_intf_pins -of_objects $timing_cell]
set pattern_interfaces [get_bd_intf_pins -of_objects $pattern_cell]
if {[llength $timing_interfaces] != 1 || [llength $pattern_interfaces] != 1} {
    error "Expected one VTC timing interface and one RGB video interface on the custom modules."
}

connect_bd_intf_net [lindex $timing_interfaces 0] [get_bd_intf_pins v_tc_0/vtiming_in]
connect_bd_intf_net [lindex $pattern_interfaces 0] [get_bd_intf_pins rgb2dvi_0/RGB]

connect_bd_net [get_bd_pins clk_wiz_0/clk_out1] [get_bd_pins video_timing_0/pixel_clk_i]
connect_bd_net [get_bd_pins rst_pixel/peripheral_reset] [get_bd_pins video_timing_0/rst_i]
connect_bd_net [get_bd_pins video_timing_0/pixel_x_o] [get_bd_pins test_pattern_0/pixel_x_i]
connect_bd_net [get_bd_pins video_timing_0/pixel_y_o] [get_bd_pins test_pattern_0/pixel_y_i]
connect_bd_net [get_bd_pins video_timing_0/hsync_o] [get_bd_pins test_pattern_0/hsync_i]
connect_bd_net [get_bd_pins video_timing_0/vsync_o] [get_bd_pins test_pattern_0/vsync_i]
connect_bd_net [get_bd_pins video_timing_0/active_o] [get_bd_pins test_pattern_0/active_i]

validate_bd_design
save_bd_design
puts "Milestone 2 integrated: VTC detector is monitoring the generated 720p raster; RGB color bars drive RGB2DVI."
