# Run from Vivado with BEAT-SYNC.xpr open. This imports existing RTL in place;
# it does not copy sources into the staging directories or touch constraints.
set project_root [file normalize [file join [file dirname [info script]] ..]]
set source_set [get_filesets -quiet sources_1]

if {![llength $source_set]} {
    error "Open the BEAT-SYNC project before sourcing this script."
}

proc collect_vhdl_files {directory} {
    set files {}
    foreach path [glob -nocomplain -directory $directory *] {
        if {[file isdirectory $path]} {
            set files [concat $files [collect_vhdl_files $path]]
        } elseif {[string tolower [file extension $path]] in {.vhd .vhdl}} {
            lappend files [file normalize $path]
        }
    }
    return $files
}

set rtl_files {}
foreach rtl_dir [list \
    [file join $project_root rtl] \
    [file join $project_root hardware rtl] \
    [file join $project_root hardware video]] {
    if {[file isdirectory $rtl_dir]} {
        set rtl_files [concat $rtl_files [collect_vhdl_files $rtl_dir]]
    }
}
set rtl_files [lsort -unique $rtl_files]

if {[llength $rtl_files] == 0} {
    error "No VHDL files found under $project_root/rtl, $project_root/hardware/rtl, or $project_root/hardware/video"
}

set files_to_add {}
foreach rtl_file $rtl_files {
    if {![llength [get_files -quiet -all -of_objects $source_set $rtl_file]]} {
        lappend files_to_add $rtl_file
    }
}

if {[llength $files_to_add]} {
    add_files -norecurse -fileset $source_set $files_to_add
}

set registered_files {}
foreach rtl_file $rtl_files {
    set file_object [get_files -quiet -all -of_objects $source_set $rtl_file]
    if {[llength $file_object]} {
        set_property file_type {VHDL 2008} $file_object
        lappend registered_files $file_object
    }
}

update_compile_order -fileset sources_1
puts "Discovered [llength $rtl_files] VHDL files; added [llength $files_to_add]; registered [llength [lsort -unique $registered_files]]."
