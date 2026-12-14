# Program Zybo Z7-10 bitstream, initialize PS7, upload chart (.bsyn) + song audio (.pcm)
# directly to DDR3 RAM over JTAG (NO microSD card needed!), and run beat_sync_app.elf.
#
# Usage from PowerShell:
#   & "D:\Stuff\Vivado\2026.1\Vitis\bin\xsdb.bat" scripts/run_song_jtag.tcl `
#       assets/charts/tout_est_bien_easy.bsyn `
#       assets/songs/tout_est_bien_easy.pcm

set repo_root [file normalize [file join [file dirname [info script]] ..]]
if {$argc >= 1} {
    set bsyn_file [file normalize [lindex $argv 0]]
} else {
    set bsyn_file [file join $repo_root assets charts tout_est_bien_easy.bsyn]
}
if {$argc >= 2} {
    set pcm_file [file normalize [lindex $argv 1]]
} else {
    set pcm_file [file join $repo_root assets songs tout_est_bien_easy.pcm]
}

set bit_file [file join $repo_root BEAT-SYNC.runs impl_1 system_design_wrapper.bit]
set elf_file [file join $repo_root vitis_ws beat_sync_app build beat_sync_app.elf]
set ps7_init [file join $repo_root vitis_ws beat_sync_plat hw sdt ps7_init.tcl]
if {![file exists $ps7_init]} {
    set ps7_init [file join $repo_root vitis_ws beat_sync_plat export beat_sync_plat hw ps7_init.tcl]
}

foreach req [list $bsyn_file $bit_file $elf_file $ps7_init] {
    if {![file exists $req]} {
        error "Missing required file: $req"
    }
}

set chart_bytes [file size $bsyn_file]
set audio_samples 0
set has_audio 0
if {$pcm_file ne "" && [file exists $pcm_file]} {
    set pcm_bytes [file size $pcm_file]
    set audio_samples [expr {$pcm_bytes / 4}]
    set has_audio 1
}

set HDR_ADDR   0x0FF00000
set CHART_ADDR 0x0FF10000
set AUDIO_ADDR 0x10000000
set JTAG_MAGIC 0x42534155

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

targets -set -filter {name =~ "ARM*#0"}
rst -processor
after 100

puts "Uploading chart ($chart_bytes bytes) to DDR3 @ $CHART_ADDR..."
dow -data $bsyn_file $CHART_ADDR

if {$has_audio} {
    puts "Uploading song PCM ($audio_samples stereo samples, [expr {$audio_samples * 4 / 1048576}] MiB) to DDR3 @ $AUDIO_ADDR..."
    dow -data $pcm_file $AUDIO_ADDR
} else {
    puts "No PCM audio file found ($pcm_file); running hitsound-only mode."
}

# Write JTAG staging header so main.c loads chart + streams PCM audio from DDR3
mwr -force $HDR_ADDR [list $JTAG_MAGIC $chart_bytes $audio_samples 0]

puts "Downloading PS application ELF: $elf_file"
dow $elf_file
configparams force-mem-access 0
con

puts "BEAT//SYNC is now running on Zybo Z7-10 with song audio on HPH OUT (3.5mm jack)!"
