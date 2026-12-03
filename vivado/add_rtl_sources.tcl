# Run from Vivado with BEAT-SYNC.xpr open. This imports existing RTL in place;
# it does not copy sources into the staging directories or touch constraints.
set project_root [file normalize [file join [file dirname [info script]] ..]]
set source_set [get_filesets -quiet sources_1]

if {![llength $source_set]} {
    error "Open the BEAT-SYNC project before sourcing this script."
}

proc find_fileset_file {fileset target_path} {
    set norm_target [file normalize $target_path]
    foreach f [get_files -quiet -all -of_objects $fileset] {
        if {[string equal -nocase [file normalize $f] $norm_target]} {
            return $f
        }
    }
    return ""
}

proc collect_rtl_files {directory extensions} {
    set files {}
    foreach path [glob -nocomplain -directory $directory *] {
        if {[file isdirectory $path]} {
            set files [concat $files [collect_rtl_files $path $extensions]]
        } elseif {[string tolower [file extension $path]] in $extensions} {
            lappend files [file normalize $path]
        }
    }
    return $files
}

set vhdl_files {}
set verilog_files {}
foreach rtl_dir [list \
    [file join $project_root rtl] \
    [file join $project_root hardware video] \
    [file join $project_root hardware ip rgb2dvi]] {
    if {[file isdirectory $rtl_dir]} {
        set vhdl_files [concat $vhdl_files [collect_rtl_files $rtl_dir {.vhd .vhdl}]]
        set verilog_files [concat $verilog_files [collect_rtl_files $rtl_dir {.v}]]
    }
}
set vhdl_files [lsort -unique $vhdl_files]
set verilog_files [lsort -unique $verilog_files]
set all_rtl_files [concat $vhdl_files $verilog_files]

if {[llength $all_rtl_files] == 0} {
    error "No RTL files found under $project_root/rtl, $project_root/hardware/video, or $project_root/hardware/ip/rgb2dvi"
}

set files_to_add {}
foreach rtl_file $all_rtl_files {
    if {[find_fileset_file $source_set $rtl_file] eq ""} {
        lappend files_to_add $rtl_file
    }
}

if {[llength $files_to_add]} {
    add_files -norecurse -fileset $source_set $files_to_add
}

set registered_vhdl {}
foreach rtl_file $vhdl_files {
    set file_object [find_fileset_file $source_set $rtl_file]
    if {$file_object ne ""} {
        if {[string match "*hardware/ip/rgb2dvi/*" $rtl_file]} {
            set_property file_type {VHDL} $file_object
        } else {
            set_property file_type {VHDL 2008} $file_object
        }
        lappend registered_vhdl $file_object
    }
}

set registered_verilog {}
foreach rtl_file $verilog_files {
    set file_object [find_fileset_file $source_set $rtl_file]
    if {$file_object ne ""} {
        set_property file_type {Verilog} $file_object
        lappend registered_verilog $file_object
    }
}

update_compile_order -fileset sources_1
puts "Discovered [llength $vhdl_files] VHDL + [llength $verilog_files] Verilog files; added [llength $files_to_add]; registered [llength $registered_vhdl] VHDL-2008 + [llength $registered_verilog] Verilog."
