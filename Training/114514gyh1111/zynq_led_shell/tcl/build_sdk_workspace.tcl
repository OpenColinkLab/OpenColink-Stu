# Build the standalone application from the exported hardware handoff.
#
# Run with:
#   xsct.bat build_sdk_workspace.tcl

set script_path [file normalize [info script]]
set tcl_dir [file dirname $script_path]
set project_root [file normalize [file join $tcl_dir ".."]]
set workspace_dir [file join $project_root "sdk_workspace"]
set hdf [file join $project_root "hardware_handoff" "zynq_axi_lite_led.hdf"]
set source_dir [file join $project_root "software"]
set output_dir [file join $project_root "software_build"]

if {![file exists $hdf]} {
    error "Hardware handoff not found: $hdf"
}
if {[file exists $workspace_dir]} {
    error "SDK workspace already exists: $workspace_dir"
}

file mkdir $workspace_dir
file mkdir $output_dir
setws $workspace_dir

createhw -name hw_platform_0 -hwspec $hdf
createbsp \
    -name zynq_axi_lite_led_bsp \
    -hwproject hw_platform_0 \
    -proc ps7_cortexa9_0 \
    -os standalone

createapp \
    -name zynq_axi_lite_led_app \
    -app {Empty Application} \
    -bsp zynq_axi_lite_led_bsp \
    -hwproject hw_platform_0 \
    -proc ps7_cortexa9_0 \
    -os standalone \
    -lang C

importsources -name zynq_axi_lite_led_app -path $source_dir -linker-script
projects -build

set elf [file join $workspace_dir "zynq_axi_lite_led_app" "Debug" "zynq_axi_lite_led_app.elf"]
if {![file exists $elf]} {
    error "Application ELF was not produced: $elf"
}
file copy -force $elf [file join $output_dir "zynq_axi_lite_led_app.elf"]

puts "INFO: SDK workspace: $workspace_dir"
puts "INFO: ELF: [file join $output_dir zynq_axi_lite_led_app.elf]"

