# Download the generated bitstream and ELF over JTAG.
# This does not write the SPI flash; power-cycling the board removes the program.

set script_path [file normalize [info script]]
set tcl_dir [file dirname $script_path]
set project_root [file normalize [file join $tcl_dir ".."]]
set bitstream [file join $project_root "bitstream" "zynq_axi_lite_led.bit"]
set elf [file join $project_root "software_build" "zynq_axi_lite_led_app.elf"]

if {![file exists $bitstream]} {
    error "Bitstream not found: $bitstream"
}
if {![file exists $elf]} {
    error "ELF not found: $elf"
}

connect

if {[llength [targets -filter {name =~ "APU*"}]] > 0} {
    targets -set -filter {name =~ "APU*"}
    rst -system
    after 2000
}

fpga -file $bitstream
after 1000

targets -set -filter {name =~ "ARM*#0"}
dow $elf
con

puts "INFO: Bitstream and application downloaded."
puts "INFO: UART1 is 115200 8N1; send 1, 0, t, or ?."

