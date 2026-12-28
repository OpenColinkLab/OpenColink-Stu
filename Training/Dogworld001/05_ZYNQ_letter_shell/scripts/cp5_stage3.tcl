# 仅用于本次 CP5 板上测试。先在 U-Boot 停止自动引导，保持 XSCT 已连接、CPU0 已暂停。
# 只在板上临时配置 PL 和运行 ELF。保留现有的 IO PLL、UART1 和 MIO 设置。
if {![info exists cp5root] || $cp5root eq ""} {
    error "Set cp5root to the SDK workspace before sourcing this script."
}
set cp5root [file normalize $cp5root]
set cp5hw [file join $cp5root system_wrapper_hw_platform_0]
set cp5bit [file join $cp5hw system_wrapper.bit]
set cp5elf [file join $cp5root cp5_shell Debug cp5_shell.elf]
set cp5init [file join $cp5hw ps7_init.tcl]
foreach cp5file [list $cp5bit $cp5elf $cp5init] {
    if {![file isfile $cp5file]} {error "Missing file: $cp5file"}
}
set cp5fd [open $cp5elf rb]
set cp5bytes [read $cp5fd]
close $cp5fd
if {[string first "shellCommandled" $cp5bytes] < 0 || [string first "U-Boot settings" $cp5bytes] < 0} {
    unset cp5bytes
    error "Expected CP5 Stage 3 ELF with U-Boot UART settings. Check the build."
}
unset cp5bytes

# 只加载过程定义。不要调用会重写 PLL、UART 等配置的 ps7_init。
source $cp5init
targets -set -filter {name =~ "ARM*#0"}
puts "CPU0: [rrd pc]"
set cp5pll [mrd -value 0xF8000108]
set cp5status [mrd -value 0xF800010C]
set cp5boot [mrd -value 0xF800025C]
set cp5uart [mrd -value 0xF8000154]
set cp5clk [mrd -value 0xF8000170]
puts [format "IO_PLL=%08X STATUS=%08X BOOT=%08X UART=%08X FCLK0=%08X" $cp5pll $cp5status $cp5boot $cp5uart $cp5clk]
if {($cp5pll & 0x7F01B) != 0x1E008 || ($cp5status & 4) == 0 || ($cp5boot & 0x10) != 0} {
    error "Unexpected IO PLL or bypass state. No clock changes made."
}
if {($cp5uart & 0x3F32) != 0x1402 || (($cp5clk & 0x03F03F30) != 0x00200400 && ($cp5clk & 0x03F03F30) != 0x00500400)} {
    error "Unexpected UART or FCLK0 settings. No clock changes made."
}

# 本工程使用 33.333 MHz 参考时钟。IO PLL 倍频 30，FCLK0 两级分频 4 和 5。
# 在复位下调整 FCLK0，保留其他时钟。发生异常也要重新锁定 SLCR。
puts "Holding PL reset 0 and setting FCLK0 divider to 4 x 5..."
mwr -force 0xF8000008 0x0000DF0D
set cp5fail [catch {
    mask_write 0xF8000240 0x1 0x1
    if {([mrd -value 0xF8000240] & 1) == 0} {error "PL reset not asserted"}
    mask_write 0xF8000170 0x03F00000 0x00500000
    if {([mrd -value 0xF8000170] & 0x03F03F30) != 0x00500400} {error "FCLK0 readback mismatch"}
} cp5msg]
mwr -force 0xF8000004 0x0000767B
if {$cp5fail} {error $cp5msg}

puts "Programming xc7z010..."
targets -set -filter {name =~ "xc7z010*"}
fpga -file $cp5bit
targets -set -filter {name =~ "ARM*#0"}
puts "Enabling PS-PL level shifters and releasing resets..."
set cp5saved [configparams force-mem-accesses]
set cp5fail [catch {ps7_post_config} cp5msg]
configparams force-mem-accesses $cp5saved
if {$cp5fail} {
    catch {mwr -force 0xF8000004 0x0000767B}
    error $cp5msg
}
after 100
if {([mrd -value 0xF8000240] & 1) != 0 || ([mrd -value 0xF8000900] & 15) != 15} {
    error "Check PS-PL reset and level shifters before continuing."
}
if {[mrd -value 0xF8000154] != $cp5uart || ([mrd -value 0xF8000170] & 0x03F03F30) != 0x00500400} {
    error "Clock check failed after FPGA programming."
}

# 仅复位 CPU0，清除上一版裸机程序的处理器状态，保留系统时钟。
puts "Resetting CPU0 and loading the Stage 3 ELF..."
rst -processor
targets -set -filter {name =~ "ARM*#0"}
dow $cp5elf
puts "Stage 3 loaded. Type con in XSCT to start."
