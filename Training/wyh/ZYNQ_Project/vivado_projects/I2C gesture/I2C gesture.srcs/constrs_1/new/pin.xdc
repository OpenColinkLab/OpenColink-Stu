# PS EMIO I2C0  -> DATA3 : pin7 = SCL(P18), pin8 = SDA(M17)
set_property PACKAGE_PIN P18 [get_ports IIC_0_0_scl_io]
set_property IOSTANDARD LVCMOS33 [get_ports IIC_0_0_scl_io]
set_property PULLUP true [get_ports IIC_0_0_scl_io]
set_property PACKAGE_PIN M17 [get_ports IIC_0_0_sda_io]
set_property IOSTANDARD LVCMOS33 [get_ports IIC_0_0_sda_io]
set_property PULLUP true [get_ports IIC_0_0_sda_io]

# PL AXI IIC -> DATA1 : pin6 = SCL(H16), pin7 = SDA(B19)
set_property PACKAGE_PIN H16 [get_ports iic_rtl_0_scl_io]
set_property IOSTANDARD LVCMOS33 [get_ports iic_rtl_0_scl_io]
set_property PULLUP true [get_ports iic_rtl_0_scl_io]
set_property PACKAGE_PIN B19 [get_ports iic_rtl_0_sda_io]
set_property IOSTANDARD LVCMOS33 [get_ports iic_rtl_0_sda_io]
set_property PULLUP true [get_ports iic_rtl_0_sda_io]