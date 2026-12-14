# Build a minimal EBAZ4205 / XC7Z010 design:
# PS M_AXI_GP0 -> AXI Interconnect -> AXI GPIO -> PL red LED (W14)
#
# Run with:
#   vivado.bat -mode batch -source build_vivado_project.tcl

set script_path [file normalize [info script]]
set tcl_dir [file dirname $script_path]
set project_root [file normalize [file join $tcl_dir ".."]]
set vivado_build_root "D:/CodexBuilds/zynq_axi_lite_led"
set vivado_project_dir [file join $vivado_build_root "vivado_project"]
set hw_out_dir [file join $project_root "hardware_handoff"]
set bit_out_dir [file join $project_root "bitstream"]
set report_dir [file join $project_root "reports"]

if {[file exists $vivado_project_dir]} {
    error "Project directory already exists: $vivado_project_dir"
}

file mkdir $vivado_project_dir
file mkdir $hw_out_dir
file mkdir $bit_out_dir
file mkdir $report_dir

create_project zynq_axi_lite_led $vivado_project_dir -part xc7z010clg400-1
set_property target_language Verilog [current_project]

set design_name system
create_bd_design $design_name

# Reuse the known-good PS/DDR values from the existing EBAZ4205 project.
set ps7 [create_bd_cell -type ip -vlnv xilinx.com:ip:processing_system7:5.5 ps7]
set_property -dict [list \
    CONFIG.PCW_USE_M_AXI_GP0 {1} \
    CONFIG.PCW_EN_CLK0_PORT {1} \
    CONFIG.PCW_EN_RST0_PORT {1} \
    CONFIG.PCW_FPGA_FCLK0_ENABLE {1} \
    CONFIG.PCW_FPGA0_PERIPHERAL_FREQMHZ {100} \
    CONFIG.PCW_CLK0_FREQ {100000000} \
    CONFIG.PCW_FCLK0_PERIPHERAL_DIVISOR0 {4} \
    CONFIG.PCW_FCLK0_PERIPHERAL_DIVISOR1 {4} \
    CONFIG.PCW_EN_UART1 {1} \
    CONFIG.PCW_UART1_PERIPHERAL_ENABLE {1} \
    CONFIG.PCW_UART1_UART1_IO {MIO 24 .. 25} \
    CONFIG.PCW_UART1_BAUD_RATE {115200} \
    CONFIG.PCW_MIO_24_DIRECTION {out} \
    CONFIG.PCW_MIO_24_IOTYPE {LVCMOS 3.3V} \
    CONFIG.PCW_MIO_24_PULLUP {enabled} \
    CONFIG.PCW_MIO_24_SLEW {slow} \
    CONFIG.PCW_MIO_25_DIRECTION {in} \
    CONFIG.PCW_MIO_25_IOTYPE {LVCMOS 3.3V} \
    CONFIG.PCW_MIO_25_PULLUP {enabled} \
    CONFIG.PCW_MIO_25_SLEW {slow} \
    CONFIG.PCW_DDR_RAM_HIGHADDR {0x0FFFFFFF} \
    CONFIG.PCW_UIPARAM_DDR_ENABLE {1} \
    CONFIG.PCW_UIPARAM_DDR_MEMORY_TYPE {DDR 3} \
    CONFIG.PCW_UIPARAM_DDR_BUS_WIDTH {16 Bit} \
    CONFIG.PCW_UIPARAM_DDR_DRAM_WIDTH {16 Bits} \
    CONFIG.PCW_UIPARAM_DDR_DEVICE_CAPACITY {2048 MBits} \
    CONFIG.PCW_UIPARAM_DDR_PARTNO {MT41K128M16 JT-125} \
    CONFIG.PCW_UIPARAM_DDR_SPEED_BIN {DDR3_1066F} \
    CONFIG.PCW_UIPARAM_DDR_BANK_ADDR_COUNT {3} \
    CONFIG.PCW_UIPARAM_DDR_ROW_ADDR_COUNT {14} \
    CONFIG.PCW_UIPARAM_DDR_COL_ADDR_COUNT {10} \
    CONFIG.PCW_UIPARAM_DDR_CL {7} \
    CONFIG.PCW_UIPARAM_DDR_CWL {6} \
    CONFIG.PCW_UIPARAM_DDR_T_RCD {7} \
    CONFIG.PCW_UIPARAM_DDR_T_RP {7} \
    CONFIG.PCW_UIPARAM_DDR_T_RC {48.75} \
    CONFIG.PCW_UIPARAM_DDR_T_RAS_MIN {35.0} \
    CONFIG.PCW_UIPARAM_DDR_T_FAW {40.0} \
    CONFIG.PCW_UIPARAM_DDR_ECC {Disabled} \
] $ps7

# Expose the fixed PS interfaces.
make_bd_intf_pins_external [get_bd_intf_pins $ps7/DDR]
make_bd_intf_pins_external [get_bd_intf_pins $ps7/FIXED_IO]

# A one-bit, output-only AXI GPIO. Its S_AXI interface is AXI4-Lite.
set axi_gpio [create_bd_cell -type ip -vlnv xilinx.com:ip:axi_gpio:2.0 axi_gpio_led]
set_property -dict [list \
    CONFIG.C_GPIO_WIDTH {1} \
    CONFIG.C_IS_DUAL {0} \
    CONFIG.C_ALL_OUTPUTS {1} \
    CONFIG.C_INTERRUPT_PRESENT {0} \
    CONFIG.C_DOUT_DEFAULT {0x00000000} \
    CONFIG.C_TRI_DEFAULT {0xFFFFFFFF} \
] $axi_gpio

# Create the AXI interconnect and reset explicitly so every clock/reset pin is
# deterministic across Vivado 2018.3 installations.
set axi_interconnect [create_bd_cell -type ip -vlnv xilinx.com:ip:axi_interconnect:2.1 axi_lite_interconnect]
set_property -dict [list \
    CONFIG.NUM_SI {1} \
    CONFIG.NUM_MI {1} \
] $axi_interconnect

set rst_100m [create_bd_cell -type ip -vlnv xilinx.com:ip:proc_sys_reset:5.0 rst_100m]

connect_bd_intf_net \
    [get_bd_intf_pins $ps7/M_AXI_GP0] \
    [get_bd_intf_pins $axi_interconnect/S00_AXI]
connect_bd_intf_net \
    [get_bd_intf_pins $axi_interconnect/M00_AXI] \
    [get_bd_intf_pins $axi_gpio/S_AXI]

connect_bd_net \
    [get_bd_pins $ps7/FCLK_CLK0] \
    [get_bd_pins $ps7/M_AXI_GP0_ACLK] \
    [get_bd_pins $axi_gpio/s_axi_aclk] \
    [get_bd_pins $axi_interconnect/ACLK] \
    [get_bd_pins $axi_interconnect/S00_ACLK] \
    [get_bd_pins $axi_interconnect/M00_ACLK] \
    [get_bd_pins $rst_100m/slowest_sync_clk]

connect_bd_net \
    [get_bd_pins $ps7/FCLK_RESET0_N] \
    [get_bd_pins $rst_100m/ext_reset_in]
connect_bd_net \
    [get_bd_pins $rst_100m/peripheral_aresetn] \
    [get_bd_pins $axi_gpio/s_axi_aresetn] \
    [get_bd_pins $axi_interconnect/ARESETN] \
    [get_bd_pins $axi_interconnect/S00_ARESETN] \
    [get_bd_pins $axi_interconnect/M00_ARESETN]

# Connect the AXI GPIO output to the PL red LED.
create_bd_port -dir O led_red
connect_bd_net [get_bd_pins $axi_gpio/gpio_io_o] [get_bd_ports led_red]

assign_bd_address \
    -target_address_space [get_bd_addr_spaces $ps7/Data] \
    [get_bd_addr_segs $axi_gpio/S_AXI/Reg]

validate_bd_design
save_bd_design

set bd_file [get_files $design_name.bd]
set wrapper_files [make_wrapper -files $bd_file -top]
add_files -norecurse $wrapper_files
set wrapper_file [get_files -quiet "*${design_name}_wrapper.v"]
if {[llength $wrapper_file] == 0} {
    error "Vivado did not create ${design_name}_wrapper.v"
}
set_property top ${design_name}_wrapper [current_fileset]

add_files -fileset constrs_1 -norecurse [file join $project_root "constraints" "led_red.xdc"]
update_compile_order -fileset sources_1

puts "INFO: Starting synthesis"
launch_runs synth_1 -jobs 4
wait_on_run synth_1
if {[get_property PROGRESS [get_runs synth_1]] ne "100%"} {
    error "Synthesis did not complete successfully"
}

puts "INFO: Starting implementation and bitstream generation"
launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1
if {[get_property PROGRESS [get_runs impl_1]] ne "100%"} {
    error "Implementation did not complete successfully"
}

open_run impl_1
report_timing_summary -file [file join $report_dir "timing_summary.rpt"]
report_utilization -file [file join $report_dir "utilization.rpt"]
report_io -file [file join $report_dir "io.rpt"]

set impl_dir [get_property DIRECTORY [get_runs impl_1]]
set impl_bit [glob -nocomplain [file join $impl_dir "*.bit"]]
if {[llength $impl_bit] == 0} {
    error "No bitstream was produced in $impl_dir"
}
set impl_bit [lindex $impl_bit 0]
set final_bit [file join $bit_out_dir "zynq_axi_lite_led.bit"]
file copy -force $impl_bit $final_bit

set hwdef [file join $hw_out_dir "zynq_axi_lite_led.hwdef"]
set sysdef [file join $hw_out_dir "zynq_axi_lite_led.sysdef"]
set final_hdf [file join $hw_out_dir "zynq_axi_lite_led.hdf"]

write_hwdef -force $hwdef
write_sysdef -force -hwdef $hwdef -bitfile $impl_bit -file $sysdef
file copy -force $sysdef $final_hdf

puts "INFO: Vivado project: $vivado_project_dir"
puts "INFO: Bitstream: $final_bit"
puts "INFO: Hardware handoff: $final_hdf"
puts "INFO: Timing report: [file join $report_dir timing_summary.rpt]"
close_project

