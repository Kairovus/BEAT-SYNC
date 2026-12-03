# Clock-domain crossing constraints for BEAT//SYNC.
# All transfers between PS7 FCLK_CLK0 (50 MHz) and clk_wiz_0 pixel clock (74.25 MHz)
# cross through the VSYNC 2-FF request/ack snapshot bridge in beat_sync_core.
set_clock_groups -asynchronous \
    -group [get_clocks -quiet clk_fpga_0] \
    -group [get_clocks -quiet -include_generated_clocks clk_out1_system_design_clk_wiz_0_0]

# Digilent rgb2dvi v1.4 internal SyncAsync synchronizer constraints (from rgb2dvi.xdc)
set_false_path -through [get_pins -quiet -filter {NAME =~ */SyncAsync*/oSyncStages*/PRE || NAME =~ */SyncAsync*/oSyncStages*/CLR} -hier]
set_false_path -through [get_pins -quiet -filter {NAME =~ *SyncAsync*/oSyncStages_reg[0]/D} -hier]
