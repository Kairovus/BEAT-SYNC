# Configure the existing BEAT-SYNC project and extend system_design in place.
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

# Board files must be registered before the existing XPR is opened.
set_param board.repoPaths [list $board_repo]
open_project $project_file
set_property ip_repo_paths [list $ip_repo] [current_project]
update_ip_catalog -rebuild

if {[get_property PART [current_project]] ne "xc7z010clg400-1"} {
    error "Unexpected FPGA part in existing project: [get_property PART [current_project]]"
}
if {[current_board_part] ne "digilentinc.com:zybo-z7-10:part0:1.2"} {
    error "Unexpected board part in existing project: [current_board_part]"
}

open_bd_design $bd_file
set ps [get_bd_cells processing_system7_0]
set clk_wiz [get_bd_cells clk_wiz_0]
if {![llength $ps] || ![llength $clk_wiz]} {
    error "The existing system_design BD must retain its PS7 and Clocking Wizard instances."
}

# Preserve the existing Zybo board preset and 50 MHz PS FCLK0.
if {[get_property CONFIG.PCW_PERIPHERAL_BOARD_PRESET $ps] ne "part0"} {
    error "The existing PS7 is not using the Zybo Z7-10 part0 preset."
}
if {[get_property CONFIG.PCW_FPGA0_PERIPHERAL_FREQMHZ $ps] ne "50"} {
    error "The existing PS7 FCLK0 is not 50 MHz; refusing to replace the board configuration."
}
if {[get_property CONFIG.PCW_USE_M_AXI_GP0 $ps] ne "1"} {
    error "The existing PS7 M_AXI_GP0 is not enabled."
}

set_property -dict [list \
    CONFIG.PRIM_IN_FREQ {50.000} \
    CONFIG.CLKOUT1_REQUESTED_OUT_FREQ {74.250} \
    CONFIG.NUM_OUT_CLKS {1} \
    CONFIG.USE_RESET {true} \
    CONFIG.USE_LOCKED {true}] $clk_wiz

proc ensure_ip_cell {instance vlnv} {
    set cell [get_bd_cells -quiet $instance]
    if {[llength $cell]} {
        if {![string match "${vlnv}*" [get_property VLNV $cell]]} {
            error "Existing cell $instance has unexpected VLNV [get_property VLNV $cell]"
        }
        return $cell
    }
    return [create_bd_cell -type ip -vlnv $vlnv $instance]
}

proc connect_bd_net_once {args} {
    set existing_nets {}
    foreach object $args {
        foreach net [get_bd_nets -quiet -of_objects $object] {
            if {[lsearch -exact $existing_nets $net] < 0} {
                lappend existing_nets $net
            }
        }
    }
    if {[llength $existing_nets] > 1} {
        error "Cannot merge already-connected nets: $args"
    }
    if {![llength $existing_nets]} {
        connect_bd_net {*}$args
        return
    }
    set net [lindex $existing_nets 0]
    foreach object $args {
        set object_nets [get_bd_nets -quiet -of_objects $object]
        if {![llength $object_nets]} {
            connect_bd_net -net $net $object
        } elseif {[lindex $object_nets 0] ne $net} {
            error "Object $object is connected to an unexpected net."
        }
    }
}

proc ensure_pin_connected_to_driver {driver_pin target_pin} {
    set driver_nets [get_bd_nets -quiet -of_objects $driver_pin]
    set target_nets [get_bd_nets -quiet -of_objects $target_pin]
    if {[llength $target_nets] == 1 && [llength $driver_nets] == 1 && [lindex $target_nets 0] eq [lindex $driver_nets 0]} {
        return
    }
    foreach net $target_nets {
        disconnect_bd_net $net $target_pin
    }
    connect_bd_net_once $driver_pin $target_pin
}

proc assert_pin_tied_to {pin_path expected_driver_path expected_polarity} {
    set pin [get_bd_pins -quiet $pin_path]
    set driver [get_bd_pins -quiet $expected_driver_path]
    if {[llength $pin] != 1} {
        error "Reset check failed: missing BD pin $pin_path"
    }
    if {[llength $driver] != 1} {
        error "Reset check failed: missing driver BD pin $expected_driver_path"
    }
    set pin_nets [get_bd_nets -quiet -of_objects $pin]
    set driver_nets [get_bd_nets -quiet -of_objects $driver]
    if {[llength $pin_nets] != 1 || [llength $driver_nets] != 1 || [lindex $pin_nets 0] ne [lindex $driver_nets 0]} {
        error "Reset check failed: $pin_path is not connected to $expected_driver_path (pin nets: $pin_nets, driver nets: $driver_nets)"
    }
    if {$expected_polarity ne ""} {
        set actual_polarity [get_property -quiet CONFIG.POLARITY $pin]
        if {$actual_polarity ne "" && $actual_polarity ne $expected_polarity} {
            error "Reset check failed: $pin_path has polarity $actual_polarity (expected $expected_polarity)"
        }
    }
}

proc connect_bd_intf_once {master slave} {
    set master_nets [get_bd_intf_nets -quiet -of_objects $master]
    set slave_nets [get_bd_intf_nets -quiet -of_objects $slave]
    if {![llength $master_nets] && ![llength $slave_nets]} {
        connect_bd_intf_net $master $slave
    } elseif {[llength $master_nets] == 1 && $master_nets eq $slave_nets} {
        return
    } else {
        error "AXI interface $master or $slave is already connected incompatibly."
    }
}

set reset_axi [ensure_ip_cell rst_axi xilinx.com:ip:proc_sys_reset:5.0]
set reset_pixel [ensure_ip_cell rst_pixel xilinx.com:ip:proc_sys_reset:5.0]
set reset_polarity [ensure_ip_cell reset_polarity xilinx.com:ip:util_vector_logic:2.0]
set vtc [ensure_ip_cell v_tc_0 xilinx.com:ip:v_tc:6.2]
set rgb [ensure_ip_cell rgb2dvi_0 digilentinc.com:ip:rgb2dvi:1.4]
set axi [ensure_ip_cell axi_smc_0 xilinx.com:ip:smartconnect:1.0]
set tie_high [ensure_ip_cell tie_high xilinx.com:ip:xlconstant:1.1]
set tie_low [ensure_ip_cell tie_low xilinx.com:ip:xlconstant:1.1]

set_property -dict [list CONFIG.C_OPERATION {not} CONFIG.C_SIZE {1}] $reset_polarity
set_property -dict [list \
    CONFIG.VIDEO_MODE {720p} \
    CONFIG.enable_generation {true} \
    CONFIG.enable_detection {false} \
    CONFIG.auto_generation_mode {false} \
    CONFIG.GEN_VIDEO_FORMAT {RGB}] $vtc
set_property -dict [list \
    CONFIG.kGenerateSerialClk {true} \
    CONFIG.kClkPrimitive {PLL} \
    CONFIG.kClkRange {2} \
    CONFIG.kRstActiveHigh {true}] $rgb
set_property -dict [list CONFIG.NUM_SI {1} CONFIG.NUM_MI {1} CONFIG.NUM_CLKS {1} CONFIG.HAS_ARESETN {1}] $axi
set_property -dict [list CONFIG.CONST_WIDTH {1} CONFIG.CONST_VAL {1}] $tie_high
set_property -dict [list CONFIG.CONST_WIDTH {1} CONFIG.CONST_VAL {0}] $tie_low

set ps_clk [get_bd_pins processing_system7_0/FCLK_CLK0]
set ps_reset_n [get_bd_pins processing_system7_0/FCLK_RESET0_N]
set pixel_clk [get_bd_pins clk_wiz_0/clk_out1]
set pixel_locked [get_bd_pins clk_wiz_0/locked]

connect_bd_net_once $ps_clk [get_bd_pins clk_wiz_0/clk_in1]
connect_bd_net_once $ps_clk [get_bd_pins processing_system7_0/M_AXI_GP0_ACLK]
connect_bd_net_once $ps_clk [get_bd_pins rst_axi/slowest_sync_clk]
connect_bd_net_once $ps_reset_n [get_bd_pins reset_polarity/Op1]
connect_bd_net_once [get_bd_pins reset_polarity/Res] [get_bd_pins rst_axi/ext_reset_in]
connect_bd_net_once [get_bd_pins tie_high/dout] [get_bd_pins rst_axi/dcm_locked]
connect_bd_net_once [get_bd_pins rst_axi/peripheral_reset] [get_bd_pins clk_wiz_0/reset]

connect_bd_net_once $pixel_clk [get_bd_pins rst_pixel/slowest_sync_clk]
connect_bd_net_once [get_bd_pins reset_polarity/Res] [get_bd_pins rst_pixel/ext_reset_in]
connect_bd_net_once $pixel_locked [get_bd_pins rst_pixel/dcm_locked]
connect_bd_net_once $pixel_clk [get_bd_pins v_tc_0/clk]
connect_bd_net_once $pixel_clk [get_bd_pins rgb2dvi_0/PixelClk]
connect_bd_net_once $ps_clk [get_bd_pins axi_smc_0/aclk]
connect_bd_net_once [get_bd_pins rst_axi/interconnect_aresetn] [get_bd_pins axi_smc_0/aresetn]
connect_bd_net_once $ps_clk [get_bd_pins v_tc_0/s_axi_aclk]
connect_bd_net_once [get_bd_pins rst_axi/peripheral_aresetn] [get_bd_pins v_tc_0/s_axi_aresetn]
connect_bd_net_once [get_bd_pins rst_pixel/peripheral_aresetn] [get_bd_pins v_tc_0/resetn]
connect_bd_net_once [get_bd_pins rst_pixel/peripheral_reset] [get_bd_pins rgb2dvi_0/aRst]

foreach pin_name {clken gen_clken} {
    set pin [get_bd_pins -quiet v_tc_0/$pin_name]
    if {[llength $pin]} { connect_bd_net_once [get_bd_pins tie_high/dout] $pin }
}
foreach pin_name {det_clken} {
    set pin [get_bd_pins -quiet v_tc_0/$pin_name]
    if {[llength $pin]} { connect_bd_net_once [get_bd_pins tie_low/dout] $pin }
}
set axi_enable [get_bd_pins -quiet v_tc_0/s_axi_aclken]
if {[llength $axi_enable]} { connect_bd_net_once [get_bd_pins tie_high/dout] $axi_enable }
# proc_sys_reset aux_reset_in is active-low by default (C_AUX_RESET_HIGH=0), so
# tie it high to keep reset deasserted. mb_debug_sys_rst is active-high, so keep
# it tied low.
foreach reset_name {rst_axi rst_pixel} {
    set aux_pin [get_bd_pins -quiet $reset_name/aux_reset_in]
    if {[llength $aux_pin]} {
        ensure_pin_connected_to_driver [get_bd_pins tie_high/dout] $aux_pin
    }
    set dbg_pin [get_bd_pins -quiet $reset_name/mb_debug_sys_rst]
    if {[llength $dbg_pin]} {
        ensure_pin_connected_to_driver [get_bd_pins tie_low/dout] $dbg_pin
    }
}

connect_bd_intf_once \
    [get_bd_intf_pins processing_system7_0/M_AXI_GP0] \
    [get_bd_intf_pins axi_smc_0/S00_AXI]
connect_bd_intf_once \
    [get_bd_intf_pins axi_smc_0/M00_AXI] \
    [get_bd_intf_pins v_tc_0/ctrl]

foreach {port_name intf_pin} {
    vtc_timing v_tc_0/vtiming_out
    rgb_source rgb2dvi_0/RGB
    hdmi_tx rgb2dvi_0/TMDS
} {
    if {![llength [get_bd_intf_ports -quiet $port_name]]} {
        make_bd_intf_pins_external -name $port_name [get_bd_intf_pins $intf_pin]
    }
}

assign_bd_address
validate_bd_design

# Verify reset tie-offs after validation so regeneration cannot silently hold
# either reset controller asserted.
if {[get_property CONFIG.CONST_VAL $tie_high] ne "1"} {
    error "Reset check failed: tie_high CONST_VAL must be 1."
}
if {[get_property CONFIG.CONST_VAL $tie_low] ne "0"} {
    error "Reset check failed: tie_low CONST_VAL must be 0."
}
foreach reset_name {rst_axi rst_pixel} {
    assert_pin_tied_to "$reset_name/aux_reset_in" "tie_high/dout" "ACTIVE_LOW"
    assert_pin_tied_to "$reset_name/mb_debug_sys_rst" "tie_low/dout" "ACTIVE_HIGH"
}
assert_pin_tied_to "rst_axi/dcm_locked" "tie_high/dout" ""

save_bd_design
puts "Milestone 1 saved: [llength [get_bd_cells -hier]] BD cells; PS FCLK0=50 MHz; pixel clock=74.25 MHz; reset tie-offs verified."
