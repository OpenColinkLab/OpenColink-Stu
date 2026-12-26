# ---------------------------------------------------------------------------
# PL UART echo pin constraints (EBAZ4205 adapter board, DATA1-6 / DATA1-7)
#   rxd : FPGA input  <- USB-TTL adapter TXD  (H16)
#   txd : FPGA output -> USB-TTL adapter RXD  (B19)
# If you wire to different pins, change PACKAGE_PIN accordingly.
# The port names must match the top module (design_1_wrapper) ports.
# ---------------------------------------------------------------------------
set_property PACKAGE_PIN H16 [get_ports {rxd}]
set_property IOSTANDARD LVCMOS33 [get_ports {rxd}]
set_property PACKAGE_PIN B19 [get_ports {txd}]
set_property IOSTANDARD LVCMOS33 [get_ports {txd}]
