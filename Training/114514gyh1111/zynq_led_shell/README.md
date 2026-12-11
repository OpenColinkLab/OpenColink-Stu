# Zynq PS、AXI-Lite LED 与 letter-shell

这是一个面向 **EBAZ4205 / XC7Z010** 的最小 Vivado 2018.3 工程生成脚本。

## 数据通路

```text
ARM Cortex-A9 (PS)
    -> M_AXI_GP0
    -> AXI Interconnect
    -> AXI GPIO (S_AXI = AXI4-Lite)
    -> gpio_io_o[0]
    -> PL 红灯 W14
```

PS 端软件通过 `XGpio_DiscreteWrite()` 写 AXI GPIO 寄存器。letter-shell 3.2.4 运行在 PS 裸机上，UART1 使用 MIO24/25，参数为 `115200 8N1`。

## 硬件参数

- 器件：`xc7z010clg400-1`
- PS AXI 主口：`M_AXI_GP0`
- PL 时钟：`FCLK_CLK0 = 100 MHz`
- AXI-Lite 从设备：`axi_gpio_led`
- AXI GPIO：1 位、仅输出、通道 1
- PL 红灯：`W14`，`LVCMOS33`
- DDR：256 MiB、16 bit，复用本机已有 EBAZ4205 工程中的 PS/DDR 参数

## 生成

在 PowerShell 中运行：

```powershell
& 'D:\Xilinx\Vivado\2018.3\bin\vivado.bat' `
  -mode batch `
  -source '.\tcl\build_vivado_project.tcl'
```

硬件生成完成后运行：

```powershell
& 'D:\Xilinx\SDK\2018.3\bin\xsct.bat' `
  '.\tcl\build_sdk_workspace.tcl'
```

修改 shell 或 LED 命令后，可只重新导入并编译软件：

```powershell
& 'D:\Xilinx\SDK\2018.3\bin\xsct.bat' `
  '.\tcl\rebuild_sdk_shell.tcl'
```

Vivado 工程使用较短路径 `D:\CodexBuilds\zynq_axi_lite_led` 构建，最终产物会写回本目录：

- `D:\CodexBuilds\zynq_axi_lite_led\vivado_project\zynq_axi_lite_led.xpr`
- `zynq_axi_lite_led_vivado2018_3_project.zip`（完整 Vivado 工程归档）
- `bitstream/zynq_axi_lite_led.bit`
- `hardware_handoff/zynq_axi_lite_led.hdf`
- `sdk_workspace/zynq_axi_lite_led_app`
- `software_build/zynq_axi_lite_led_app.elf`
- `software/letter_shell`（letter-shell 3.2.4 源码）
- `software/led_axi_test.c`（UART 适配、shell 初始化和 `led` 命令）
- `reports/timing_summary.rpt`

## 串口操作

在串口终端中输入：

```text
help                    列出所有命令
help led                查看 led 命令说明
led on                  红灯点亮
led off                 红灯熄灭
led toggle              切换红灯状态
led status              查看当前软件记录的状态
```

letter-shell 使用 UART1 的阻塞式 `inbyte()` / `outbyte()` 端口，并在 `shellTask()` 内持续处理串口输入。详细移植步骤见 `LETTER_SHELL_PORTING.md`。

连接开发板后，可用 Vitis/SDK 图形界面依次下载比特流和 ELF，也可以运行：

```powershell
& 'D:\Xilinx\SDK\2018.3\bin\xsct.bat' '.\tcl\program_device.tcl'
```

## 板卡连接提醒

1. 首次上电前检查 12 V 电源极性、J7 串口与 J8 JTAG 焊接、JTAG 的 GND/Vref 方向。
2. USB-TTL 使用 3.3 V 电平，TX/RX 交叉连接，并与板卡共地。
3. 本工程输出的是 GPIO 高/低电平。如果实际板卡的 LED 驱动极性相反，可在软件中交换 `0` 和 `1` 的含义。
4. Vivado 构建成功只证明工程可综合、可实现；最终板卡点灯仍需按实物连接下载并验证。
