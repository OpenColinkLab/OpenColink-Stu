# Refresh an existing SDK application from the sources in ../software.

set script_path [file normalize [info script]]
set tcl_dir [file dirname $script_path]
set project_root [file normalize [file join $tcl_dir ".."]]
set workspace_dir [file join $project_root "sdk_workspace"]
set source_dir [file join $project_root "software"]
set output_dir [file join $project_root "software_build"]
set app_shell_dir [file join $workspace_dir "zynq_axi_lite_led_app" "src" "letter_shell"]

setws $workspace_dir
if {[file exists $app_shell_dir]} {
    # The imported copy is generated; ../software/letter_shell is the source of truth.
    file delete -force $app_shell_dir
}
importsources -name zynq_axi_lite_led_app -path $source_dir -linker-script
projects -build

set elf [file join $workspace_dir "zynq_axi_lite_led_app" "Debug" "zynq_axi_lite_led_app.elf"]
if {![file exists $elf]} {
    error "Application ELF was not produced: $elf"
}
file copy -force $elf [file join $output_dir "zynq_axi_lite_led_app.elf"]

puts "INFO: ELF: [file join $output_dir zynq_axi_lite_led_app.elf]"

