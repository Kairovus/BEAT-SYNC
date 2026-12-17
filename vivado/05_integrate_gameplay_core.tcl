# Integrate beat_sync_core + 64 KiB Dual-Port Chart BRAM + Zybo Z7-10 BTN0..BTN3
# into system_design.bd, run synthesis/implementation/bitstream, and export BEAT-SYNC.xsa.
set repo_root [file normalize [file join [file dirname [info script]] ..]]
set project_file [file join $repo_root BEAT-SYNC.xpr]
set bd_file [file join $repo_root BEAT-SYNC.srcs sources_1 bd system_design system_design.bd]
set hdmi_xdc [file join $repo_root hardware constraints zybo_z7_10_hdmi.xdc]
set debug_xdc [file join $repo_root hardware constraints hdmi_clock_debug.xdc]
set btn_xdc [file join $repo_root hardware constraints zybo_z7_10_buttons.xdc]
set sw_xdc [file join $repo_root hardware constraints zybo_z7_10_switches.xdc]
set audio_xdc [file join $repo_root hardware constraints zybo_z7_10_audio.xdc]
set cdc_xdc [file join $repo_root hardware constraints beat_sync_cdc.xdc]
set xsa_out [file join $repo_root BEAT-SYNC.xsa]

foreach required_path [list $project_file $bd_file $hdmi_xdc $debug_xdc $btn_xdc $sw_xdc $audio_xdc $cdc_xdc] {
    if {![file exists $required_path]} {
        error "Required integration input not found: $required_path"
    }
}

# Resolve board repository if available via env or sibling directory.
set board_candidates {}
if {[info exists ::env(BEAT_SYNC_BOARD_REPO)] && $::env(BEAT_SYNC_BOARD_REPO) ne ""} {
    # Preserve space-free 8.3 short paths because Vivado splits board_part_repo_paths on spaces in child synth scripts.
    lappend board_candidates [string map {\\ /} $::env(BEAT_SYNC_BOARD_REPO)]
}
lappend board_candidates [file normalize [file join $repo_root .. vivado-boards-master new]]
lappend board_candidates [file normalize [file join $repo_root .. vivado-boards-master vivado-boards-master new]]
set chosen_board_repo ""
foreach cand $board_candidates {
    if {[file isdirectory $cand]} {
        set_param board.repoPaths [list $cand]
        set chosen_board_repo $cand
        puts "Using board repo: $cand"
        break
    }
}

open_project $project_file

if {$chosen_board_repo ne ""} {
    set_property board_part_repo_paths [list $chosen_board_repo] [current_project]
}

# Restore Zybo Z7-10 board part so PS7 / Clocking Wizard / Reset IPs unlock cleanly.
if {[get_property -quiet board_part [current_project]] eq ""} {
    set_property board_part digilentinc.com:zybo-z7-10:part0:1.2 [current_project]
}
# Clear stale external IP repo paths now that rgb2dvi is vendored locally.
set_property ip_repo_paths {} [current_project]
update_ip_catalog -rebuild

source [file join $repo_root vivado add_rtl_sources.tcl]
open_bd_design $bd_file

# Replace external locked digilentinc.com:ip:rgb2dvi cell with local vendored wrapper
# so the project builds self-contained with zero locked IPs.
set old_rgb [get_bd_cells -quiet rgb2dvi_0]
if {[llength $old_rgb] && [string match "*digilentinc.com:ip:rgb2dvi*" [get_property -quiet VLNV $old_rgb]]} {
    set old_tmds_port [get_bd_intf_ports -quiet hdmi_tx]
    if {[llength $old_tmds_port]} {
        foreach n [get_bd_intf_nets -quiet -of_objects $old_tmds_port] { delete_bd_objs $n }
        delete_bd_objs $old_tmds_port
    }
    foreach p [get_bd_pins -quiet -of_objects $old_rgb] {
        foreach n [get_bd_nets -quiet -of_objects $p] { disconnect_bd_net $n $p }
    }
    delete_bd_objs $old_rgb
    set rgb_cell [create_bd_cell -type module -reference rgb2dvi_bd_wrap rgb2dvi_0]
    foreach {pname pin_name width} {
        hdmi_tx_clk_p  TMDS_Clk_p  1
        hdmi_tx_clk_n  TMDS_Clk_n  1
        hdmi_tx_data_p TMDS_Data_p 3
        hdmi_tx_data_n TMDS_Data_n 3
    } {
        set p [get_bd_ports -quiet $pname]
        if {![llength $p]} {
            if {$width == 1} {
                set p [create_bd_port -dir O $pname]
            } else {
                set p [create_bd_port -dir O -from [expr {$width - 1}] -to 0 $pname]
            }
        }
        connect_bd_net [get_bd_pins rgb2dvi_0/$pin_name] $p
    }
    connect_bd_net [get_bd_pins clk_wiz_0/clk_out1] [get_bd_pins rgb2dvi_0/PixelClk]
    connect_bd_net [get_bd_pins rst_pixel/peripheral_reset] [get_bd_pins rgb2dvi_0/aRst]
}

proc ensure_pin_net {driver_pin target_pin} {
    set dnets [get_bd_nets -quiet -of_objects $driver_pin]
    set tnets [get_bd_nets -quiet -of_objects $target_pin]
    if {[llength $dnets] == 1 && [llength $tnets] == 1 && [lindex $dnets 0] eq [lindex $tnets 0]} {
        return
    }
    foreach n $tnets {
        disconnect_bd_net $n $target_pin
    }
    connect_bd_net $driver_pin $target_pin
}

proc ensure_intf_net {master_intf slave_intf} {
    set mnets [get_bd_intf_nets -quiet -of_objects $master_intf]
    set snets [get_bd_intf_nets -quiet -of_objects $slave_intf]
    if {[llength $mnets] == 1 && [llength $snets] == 1 && [lindex $mnets 0] eq [lindex $snets 0]} {
        return
    }
    foreach n $snets { delete_bd_objs $n }
    connect_bd_intf_net $master_intf $slave_intf
}

# 1. Remove test_pattern_0 and any stale nets so beat_sync_core_0 drives rgb2dvi_0 cleanly.
set old_tp [get_bd_cells -quiet test_pattern_0]
if {[llength $old_tp]} {
    foreach p [get_bd_pins -quiet -of_objects $old_tp] {
        foreach n [get_bd_nets -quiet -of_objects $p] {
            disconnect_bd_net $n $p
        }
    }
    delete_bd_objs $old_tp
}
foreach stale_net [get_bd_nets -quiet test_pattern_0_*] {
    delete_bd_objs $stale_net
}

foreach rgb_pin_name {vid_pData vid_pVDE vid_pHSync vid_pVSync} {
    set p [get_bd_pins -quiet rgb2dvi_0/$rgb_pin_name]
    if {[llength $p]} {
        foreach n [get_bd_nets -quiet -of_objects $p] {
            disconnect_bd_net $n $p
        }
    }
}

# 2. Expand SmartConnect to 3 master interfaces:
#    M00_AXI -> v_tc_0/ctrl
#    M01_AXI -> beat_sync_core_0/S_AXI
#    M02_AXI -> axi_bram_ctrl_0/S_AXI
set axi_smc [get_bd_cells axi_smc_0]
set_property -dict [list CONFIG.NUM_MI {3}] $axi_smc

# 3. Create or refresh beat_sync_core_0, axi_bram_ctrl_0, and chart_bram_0 (64 KiB TDP).
set core_cell [get_bd_cells -quiet beat_sync_core_0]
if {![llength $core_cell]} {
    set core_cell [create_bd_cell -type module -reference beat_sync_bd_wrapper beat_sync_core_0]
} else {
    catch { update_module_reference [get_property CONFIG.Component_Name $core_cell] }
}

set bram_ctrl [get_bd_cells -quiet axi_bram_ctrl_0]
if {![llength $bram_ctrl]} {
    set bram_ctrl [create_bd_cell -type ip -vlnv xilinx.com:ip:axi_bram_ctrl:4.1 axi_bram_ctrl_0]
}
set_property -dict [list \
    CONFIG.SINGLE_PORT_BRAM {1} \
    CONFIG.PROTOCOL {AXI4LITE} \
    CONFIG.DATA_WIDTH {32} \
    CONFIG.ECC_TYPE {0}] $bram_ctrl

set bram_mem [get_bd_cells -quiet chart_bram_0]
if {![llength $bram_mem]} {
    set bram_mem [create_bd_cell -type ip -vlnv xilinx.com:ip:blk_mem_gen:8.4 chart_bram_0]
}
set_property -dict [list \
    CONFIG.Memory_Type {True_Dual_Port_RAM} \
    CONFIG.Use_RSTB_Pin {true} \
    CONFIG.Enable_B {Use_ENB_Pin} \
    CONFIG.Register_PortA_Output_of_Memory_Primitives {false} \
    CONFIG.Register_PortB_Output_of_Memory_Primitives {false}] $bram_mem

# 4. Connect AXI4-Lite and Dual-Port BRAM interfaces.
ensure_intf_net [get_bd_intf_pins axi_smc_0/M01_AXI] [get_bd_intf_pins beat_sync_core_0/S_AXI]
ensure_intf_net [get_bd_intf_pins axi_smc_0/M02_AXI] [get_bd_intf_pins axi_bram_ctrl_0/S_AXI]
ensure_intf_net [get_bd_intf_pins axi_bram_ctrl_0/BRAM_PORTA] [get_bd_intf_pins chart_bram_0/BRAM_PORTA]
ensure_intf_net [get_bd_intf_pins beat_sync_core_0/BRAM_CHART] [get_bd_intf_pins chart_bram_0/BRAM_PORTB]

# 5. Connect 50 MHz AXI clock/reset and 74.25 MHz pixel clock/reset.
ensure_pin_net [get_bd_pins processing_system7_0/FCLK_CLK0] [get_bd_pins beat_sync_core_0/s_axi_aclk]
ensure_pin_net [get_bd_pins rst_axi/peripheral_aresetn]      [get_bd_pins beat_sync_core_0/s_axi_aresetn]
ensure_pin_net [get_bd_pins processing_system7_0/FCLK_CLK0] [get_bd_pins axi_bram_ctrl_0/s_axi_aclk]
ensure_pin_net [get_bd_pins rst_axi/peripheral_aresetn]      [get_bd_pins axi_bram_ctrl_0/s_axi_aresetn]

ensure_pin_net [get_bd_pins clk_wiz_0/clk_out1]              [get_bd_pins beat_sync_core_0/pixel_clk_i]
ensure_pin_net [get_bd_pins rst_pixel/peripheral_reset]      [get_bd_pins beat_sync_core_0/pixel_rst_i]

# 6. Connect video_timing_0 -> beat_sync_core_0 -> rgb2dvi_0.
ensure_pin_net [get_bd_pins video_timing_0/pixel_x_o]        [get_bd_pins beat_sync_core_0/pixel_x_i]
ensure_pin_net [get_bd_pins video_timing_0/pixel_y_o]        [get_bd_pins beat_sync_core_0/pixel_y_i]
ensure_pin_net [get_bd_pins video_timing_0/hsync_o]          [get_bd_pins beat_sync_core_0/hsync_i]
ensure_pin_net [get_bd_pins video_timing_0/vsync_o]          [get_bd_pins beat_sync_core_0/vsync_i]
ensure_pin_net [get_bd_pins video_timing_0/active_o]         [get_bd_pins beat_sync_core_0/active_video_i]

ensure_pin_net [get_bd_pins beat_sync_core_0/rgb_o]          [get_bd_pins rgb2dvi_0/vid_pData]
ensure_pin_net [get_bd_pins beat_sync_core_0/hsync_o]        [get_bd_pins rgb2dvi_0/vid_pHSync]
ensure_pin_net [get_bd_pins beat_sync_core_0/vsync_o]        [get_bd_pins rgb2dvi_0/vid_pVSync]
ensure_pin_net [get_bd_pins beat_sync_core_0/active_video_o] [get_bd_pins rgb2dvi_0/vid_pVDE]

# 7. Externalize 4-lane button input port, 4-bit switch port, and SSM2603 audio codec ports.
set btn_port [get_bd_ports -quiet button_i]
if {![llength $btn_port]} {
    set btn_port [create_bd_port -dir I -from 3 -to 0 button_i]
}
ensure_pin_net $btn_port [get_bd_pins beat_sync_core_0/button_i]

set sw_port [get_bd_ports -quiet sw_i]
if {![llength $sw_port]} {
    set sw_port [create_bd_port -dir I -from 3 -to 0 sw_i]
}
ensure_pin_net $sw_port [get_bd_pins beat_sync_core_0/sw_i]

foreach {pname pdir} {
    ac_mclk  O
    ac_bclk  O
    ac_pblrc O
    ac_pbdat O
    ac_muten O
    ac_scl   IO
    ac_sda   IO
} {
    set aport [get_bd_ports -quiet $pname]
    if {![llength $aport]} {
        set aport [create_bd_port -dir $pdir $pname]
    }
    ensure_pin_net $aport [get_bd_pins beat_sync_core_0/$pname]
}

# 8. Confirm reset tie-offs stay intact (aux_reset_in high, mb_debug_sys_rst low).
foreach rst_cell {rst_axi rst_pixel} {
    ensure_pin_net [get_bd_pins tie_high/dout] [get_bd_pins $rst_cell/aux_reset_in]
    ensure_pin_net [get_bd_pins tie_low/dout]  [get_bd_pins $rst_cell/mb_debug_sys_rst]
}

# 9. Assign AXI address map and size chart BRAM aperture to 64 KiB (4096 notes * 16 B).
assign_bd_address
set bram_seg [get_bd_addr_segs -quiet -of_objects [get_bd_addr_spaces processing_system7_0/Data] -filter {NAME =~ *axi_bram_ctrl_0*}]
if {[llength $bram_seg] == 1} {
    set_property range 64K $bram_seg
}
validate_bd_design
save_bd_design

puts "=== Assigned AXI Address Segments ==="
foreach seg [get_bd_addr_segs -of_objects [get_bd_addr_spaces processing_system7_0/Data]] {
    puts "  $seg : offset=[get_property offset $seg] range=[get_property range $seg]"
}

# 10. Register all XDC constraint files.
set constraints [get_filesets constrs_1]
foreach {xdc_path used_in} [list \
    $hdmi_xdc  {synthesis implementation} \
    $debug_xdc {implementation} \
    $btn_xdc   {synthesis implementation} \
    $sw_xdc    {synthesis implementation} \
    $audio_xdc {synthesis implementation} \
    $cdc_xdc   {implementation}] {
    set fobj [find_fileset_file $constraints $xdc_path]
    if {$fobj eq ""} {
        add_files -fileset constrs_1 -norecurse [list $xdc_path]
        set fobj [find_fileset_file $constraints $xdc_path]
    }
    if {$fobj eq ""} {
        error "Failed to add constraint file: $xdc_path"
    }
    set_property USED_IN $used_in $fobj
}

# 11. Use Global BD synthesis (avoids OOC child-process path-with-space bugs on Windows)
# and regenerate BD targets + top-level wrapper.
set_property synth_checkpoint_mode None [get_files [list $bd_file]]
generate_target all [get_files [list $bd_file]]
set wrapper [make_wrapper -files [get_files [list $bd_file]] -top -force]
if {![llength $wrapper]} {
    error "Vivado did not generate system_design_wrapper."
}
if {[find_fileset_file [get_filesets sources_1] $wrapper] eq ""} {
    add_files -norecurse -fileset sources_1 [list $wrapper]
}
set_property top system_design_wrapper [get_filesets sources_1]
update_compile_order -fileset sources_1

# 12. Clear any stale OOC synth runs from earlier builds, then run Global Synthesis, Implementation, and Bitstream.
foreach ooc_run [get_runs -quiet *system_design_*_synth_1] {
    catch { reset_run $ooc_run }
    catch { delete_runs $ooc_run }
}
reset_run impl_1
reset_run synth_1
launch_runs synth_1 -jobs 4
wait_on_run synth_1
set synth_status [get_property STATUS [get_runs synth_1]]
puts "Synthesis status: $synth_status"
if {![string match "*Complete*" $synth_status]} {
    error "Synthesis failed: $synth_status"
}

launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1
set impl_status [get_property STATUS [get_runs impl_1]]
puts "Implementation status: $impl_status"
if {![string match "*Complete*" $impl_status]} {
    error "Implementation/bitstream failed: $impl_status"
}

open_run impl_1
set wns [get_property SLACK [get_timing_paths -max_paths 1 -setup]]
set whs [get_property SLACK [get_timing_paths -max_paths 1 -hold]]
puts "Post-route timing: WNS=$wns ns, WHS=$whs ns"

# Verify HDMI, button, switch, and audio pin assignments in placed design.
foreach {pname pin std} {
    {hdmi_tx_clk_n} H17 TMDS_33
    {hdmi_tx_clk_p} H16 TMDS_33
    {button_i[0]}   K18 LVCMOS33
    {button_i[1]}   P16 LVCMOS33
    {button_i[2]}   K19 LVCMOS33
    {button_i[3]}   Y16 LVCMOS33
    {sw_i[0]}       G15 LVCMOS33
    {sw_i[1]}       P15 LVCMOS33
    {sw_i[2]}       W13 LVCMOS33
    {sw_i[3]}       T16 LVCMOS33
    {ac_bclk}       R19 LVCMOS33
    {ac_mclk}       R17 LVCMOS33
    {ac_muten}      P18 LVCMOS33
    {ac_pbdat}      R18 LVCMOS33
    {ac_pblrc}      T19 LVCMOS33
    {ac_scl}        N18 LVCMOS33
    {ac_sda}        N17 LVCMOS33
} {
    set pt [get_ports -quiet $pname]
    if {[llength $pt] != 1} { error "Missing top-level port $pname" }
    set actual_pin [get_property PACKAGE_PIN $pt]
    set actual_std [get_property IOSTANDARD $pt]
    if {$actual_pin ne $pin || $actual_std ne $std} {
        error "Pin mismatch for $pname: got $actual_pin/$actual_std expected $pin/$std"
    }
}

# 13. Export hardware platform (.xsa) including bitstream for Vitis.
write_hw_platform -fixed -include_bit -force -file $xsa_out
puts "Exported hardware platform with bitstream: $xsa_out"
close_project
