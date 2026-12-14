# Program the Zybo Z7-10 FPGA bitstream, initialize PS7 (FCLK_CLK0 = 50 MHz),
# download beat_sync_app.elf, and start gameplay over JTAG.
# Run from PowerShell:
#   & "C:\AMD\2026.1\Vitis\bin\xsdb.bat" scripts/run_on_zybo.tcl

set repo_root [file normalize [file join [file dirname [info script]] ..]]
set bit_file  [file join $repo_root BEAT-SYNC.runs impl_1 system_design_wrapper.bit]
set elf_file  [file join $repo_root vitis_ws beat_sync_app build beat_sync_app.elf]
set ps7_init  [file join $repo_root vitis_ws beat_sync_plat hw sdt ps7_init.tcl]
if {![file exists $ps7_init]} {
    set ps7_init [file join $repo_root vitis_ws beat_sync_plat export beat_sync_plat hw ps7_init.tcl]
}

foreach req [list $bit_file $elf_file $ps7_init] {
    if {![file exists $req]} {
        error "Missing required deployment artifact: $req"
    }
}

puts "Connecting to Zybo Z7-10 JTAG target..."
connect

puts "Resetting system and programming FPGA bitstream: $bit_file"
targets -set -filter {name =~ "APU*"}
rst -system
after 500
fpga -file $bit_file

puts "Initializing PS7 (ps7_init + ps7_post_config)..."
targets -set -filter {name =~ "APU*"}
configparams force-mem-access 1
source $ps7_init
ps7_init
ps7_post_config

puts "Downloading PS application ELF: $elf_file"
targets -set -filter {name =~ "ARM*#0"}
rst -processor
after 100
dow $elf_file
configparams force-mem-access 0
con

puts "BEAT//SYNC is now running on Zybo Z7-10! Connect HDMI monitor and UART (115200 baud)."
