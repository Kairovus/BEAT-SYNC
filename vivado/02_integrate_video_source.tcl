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
    CONFIG.enable_detection {false} \
    CONFIG.auto_generation_mode {false} \
    CONFIG.max_clocks_per_line {2048} \
    CONFIG.max_lines_per_frame {2048} \
    CONFIG.GEN_VIDEO_FORMAT {RGB}] $vtc

set tie_low_pin [get_bd_pins tie_low/dout]
foreach pin_name {det_clken gen_clken} {
    set pin [get_bd_pins -quiet v_tc_0/$pin_name]
    if {[llength $pin]} {
        set old_net [get_bd_nets -quiet -of_objects $pin]
        set tie_low_net [get_bd_nets -quiet -of_objects $tie_low_pin]
        if {[llength $old_net] && (![llength $tie_low_net] || [lindex $old_net 0] ne [lindex $tie_low_net 0])} {
            disconnect_bd_net [lindex $old_net 0] $pin
        }
        set current_net [get_bd_nets -quiet -of_objects $pin]
        if {![llength $current_net]} {
            connect_bd_net $tie_low_pin $pin
        }
    }
}

set timing_cell [get_bd_cells -quiet video_timing_0]
if {![llength $timing_cell]} {
    set timing_cell [create_bd_cell -type module -reference video_timing video_timing_0]
}
set pattern_cell [get_bd_cells -quiet test_pattern_0]
if {![llength $pattern_cell]} {
    set pattern_cell [create_bd_cell -type module -reference test_pattern test_pattern_0]
}

proc connect_bd_net_once {source dest} {
    set source_pins [get_bd_pins -quiet $source]
    set dest_pins [get_bd_pins -quiet $dest]
    if {[llength $source_pins] != 1 || [llength $dest_pins] != 1} {
        error "Could not resolve one-time net endpoints: $source -> $dest"
    }
    set source_net [get_bd_nets -quiet -of_objects $source_pins]
    set dest_net [get_bd_nets -quiet -of_objects $dest_pins]
    if {[llength $source_net] && [llength $dest_net] && $source_net == $dest_net} {
        return
    }
    connect_bd_net $source_pins $dest_pins
}

connect_bd_net_once clk_wiz_0/clk_out1 video_timing_0/pixel_clk_i
connect_bd_net_once rst_pixel/peripheral_reset video_timing_0/rst_i
connect_bd_net_once video_timing_0/pixel_x_o test_pattern_0/pixel_x_i
connect_bd_net_once video_timing_0/pixel_y_o test_pattern_0/pixel_y_i
connect_bd_net_once video_timing_0/hsync_o test_pattern_0/hsync_i
connect_bd_net_once video_timing_0/vsync_o test_pattern_0/vsync_i
connect_bd_net_once video_timing_0/active_o test_pattern_0/active_i

# RGB2DVI consumes vid_io_rtl physical pins.  RBG-packed data is intentional:
# test_pattern.vhd places R in bits[23:16], B in [15:8], G in [7:0].
set source_rgb [get_bd_pins -quiet /test_pattern_0/rgb_o]
set source_active [get_bd_pins -quiet /test_pattern_0/active_video_o]
set source_hsync [get_bd_pins -quiet /test_pattern_0/hsync_o]
set source_vsync [get_bd_pins -quiet /test_pattern_0/vsync_o]
set dest_rgb [get_bd_pins -quiet /rgb2dvi_0/vid_pData]
set dest_active [get_bd_pins -quiet /rgb2dvi_0/vid_pVDE]
set dest_hsync [get_bd_pins -quiet /rgb2dvi_0/vid_pHSync]
set dest_vsync [get_bd_pins -quiet /rgb2dvi_0/vid_pVSync]

foreach {source_pin dest_pin} [list \
    $source_rgb $dest_rgb \
    $source_active $dest_active \
    $source_hsync $dest_hsync \
    $source_vsync $dest_vsync] {
    if {[llength $source_pin] == 0 || [llength $dest_pin] == 0} {
        error "Could not resolve RGB2DVI source/destination pin"
    }
    set source_net [get_bd_nets -quiet -of_objects $source_pin]
    set dest_net [get_bd_nets -quiet -of_objects $dest_pin]
    if {![llength $source_net] || ![llength $dest_net] || $source_net != $dest_net} {
        if {[llength $dest_net]} { delete_bd_objs $dest_net }
        connect_bd_net $source_pin $dest_pin
    }
}

validate_bd_design
save_bd_design
puts "Milestone 2 integrated: the VHDL 720p raster and color bars drive RGB2DVI."
