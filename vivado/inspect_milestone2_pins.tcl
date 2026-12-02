set repo_root [file normalize [file join [file dirname [info script]] ..]]
set project_file [file join $repo_root BEAT-SYNC.xpr]
set bd_file [file join $repo_root BEAT-SYNC.srcs sources_1 bd system_design system_design.bd]

open_project $project_file
open_bd_design $bd_file

puts "=== VTC PINS ==="
foreach pin [get_bd_pins -quiet v_tc_0/*] {
    puts "$pin"
}
puts "=== RGB2DVI PINS ==="
foreach pin [get_bd_pins -quiet rgb2dvi_0/*] {
    puts "$pin"
}
puts "=== VIDEO TIMING PINS ==="
foreach pin [get_bd_pins -quiet video_timing_0/*] {
    puts "$pin"
}
puts "=== TEST PATTERN PINS ==="
foreach pin [get_bd_pins -quiet test_pattern_0/*] {
    puts "$pin"
}
puts "=== RGB2DVI INTERFACE PINS ==="
foreach pin [get_bd_intf_pins -quiet rgb2dvi_0/*] {
    puts "$pin"
}
puts "=== VTC INTERFACE PINS ==="
foreach pin [get_bd_intf_pins -quiet v_tc_0/*] {
    puts "$pin"
}
quit
