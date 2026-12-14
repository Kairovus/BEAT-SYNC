# Program Zybo Z7-10 bitstream, initialize PS7, and load ANY .bsyn chart
# directly into Chart BRAM over JTAG (no microSD card or Vitis rebuild needed).
#
# Usage from PowerShell:
#   & "D:\Stuff\Vivado\2026.1\Vitis\bin\xsdb.bat" scripts/run_chart_jtag.tcl assets/charts/tout_est_bien_easy.bsyn

set repo_root [file normalize [file join [file dirname [info script]] ..]]
if {$argc >= 1} {
    set bsyn_file [file normalize [lindex $argv 0]]
} else {
    set bsyn_file [file join $repo_root assets charts tout_est_bien_easy.bsyn]
}

set bit_file [file join $repo_root BEAT-SYNC.runs impl_1 system_design_wrapper.bit]
set ps7_init [file join $repo_root vitis_ws beat_sync_plat hw sdt ps7_init.tcl]
if {![file exists $ps7_init]} {
    set ps7_init [file join $repo_root vitis_ws beat_sync_plat export beat_sync_plat hw ps7_init.tcl]
}

foreach req [list $bsyn_file $bit_file $ps7_init] {
    if {![file exists $req]} {
        error "Missing required file: $req"
    }
}

# Read and parse 64-byte BSYN v1 header + packed 16-byte note records
set fp [open $bsyn_file rb]
set raw [read $fp]
close $fp

set total_bytes [string length $raw]
if {$total_bytes < 64} {
    error "BSYN file too small ($total_bytes bytes): $bsyn_file"
}

binary scan [string range $raw 0 63] {a4 su su iu cu cu su iu iu} magic version hdr_bytes flags key_count rec_bytes res0 note_count duration_ms
if {$magic ne "BSYN" || $version != 1 || $hdr_bytes != 64} {
    error "Invalid BSYN v1 header in $bsyn_file (magic=$magic version=$version hdr=$hdr_bytes)"
}
if {$note_count < 1 || $note_count > 4096} {
    error "Unsupported note_count=$note_count (must be 1..4096)"
}
set expected_bytes [expr {64 + ($note_count * 16)}]
if {$total_bytes != $expected_bytes} {
    error "BSYN size mismatch: got $total_bytes bytes, expected $expected_bytes bytes"
}

set payload [string range $raw 64 end]
binary scan $payload iu* note_words
puts "Parsed BSYN: $bsyn_file ($note_count notes, ${duration_ms} ms, [llength $note_words] u32 words)"

set REGS_BASE 0x40000000
set BRAM_BASE 0x42000000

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
# Stop core and assert STOP | LOAD_BEGIN (0x0C)
mwr -force [expr {$REGS_BASE + 0x00}] 0x0000000C
after 10

puts "Uploading $note_count notes ([expr {$note_count * 16}] bytes) to Chart BRAM @ 0x42000000..."
mwr -force -size w $BRAM_BASE $note_words

# Write CHART_COUNT and commit chart
mwr -force [expr {$REGS_BASE + 0x10}] $note_count
mwr -force [expr {$REGS_BASE + 0x00}] 0x00000010
after 10

set status_val [mrd -force -value [expr {$REGS_BASE + 0x04}]]
puts [format "PL STATUS after LOAD_COMMIT: 0x%08X" $status_val]
if {($status_val & 0x8) == 0} {
    error [format "PL did not assert CHART_READY (STATUS=0x%08X)" $status_val]
}

# Start gameplay!
mwr -force [expr {$REGS_BASE + 0x00}] 0x00000001
configparams force-mem-access 0
puts "BEAT//SYNC chart started over JTAG! ($note_count notes, ${duration_ms} ms)"
