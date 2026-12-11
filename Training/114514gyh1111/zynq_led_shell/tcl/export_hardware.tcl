# Resume an already implemented project and export the bitstream/HDF.

set script_path [file normalize [info script]]
set tcl_dir [file dirname $script_path]
set project_root [file normalize [file join $tcl_dir ".."]]
set vivado_project [file join "D:/CodexBuilds/zynq_axi_lite_led/vivado_project" "zynq_axi_lite_led.xpr"]
set hw_out_dir [file join $project_root "hardware_handoff"]
set bit_out_dir [file join $project_root "bitstream"]

open_project $vivado_project
open_run impl_1

set impl_dir [get_property DIRECTORY [get_runs impl_1]]
set impl_bit [glob -nocomplain [file join $impl_dir "*.bit"]]
if {[llength $impl_bit] == 0} {
    error "No bitstream found in $impl_dir"
}
set impl_bit [lindex $impl_bit 0]

set hwdef [file join $hw_out_dir "zynq_axi_lite_led.hwdef"]
set sysdef [file join $hw_out_dir "zynq_axi_lite_led.sysdef"]
set final_hdf [file join $hw_out_dir "zynq_axi_lite_led.hdf"]
set final_bit [file join $bit_out_dir "zynq_axi_lite_led.bit"]

write_hwdef -force $hwdef
write_sysdef -force -hwdef $hwdef -bitfile $impl_bit -file $sysdef
file copy -force $sysdef $final_hdf
file copy -force $impl_bit $final_bit

puts "INFO: Bitstream: $final_bit"
puts "INFO: Hardware handoff: $final_hdf"
close_project

