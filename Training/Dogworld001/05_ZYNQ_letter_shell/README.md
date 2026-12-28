# 第 5 项 · 在 Zynq 上移植 Letter Shell

在 EBAZ4205 的 Cortex-A9 核 0 上运行 Letter Shell 3.2.4。电脑通过 UART1 发送命令，裸机程序解析参数，再通过 AXI GPIO 控制板上的红灯。

## 实板演示

| 在 PuTTY 中输入 | 串口和开发板的响应 |
| --- | --- |
| `help` | 列出可用命令 |
| `led on` | 输出 `LED ON`，红灯亮 |
| `led off` | 输出 `LED OFF`，红灯灭 |
| `clear` | 清屏，重新显示 `letter:/$` |

<img src="evidence/01-shell-led.gif" alt="PuTTY 发送 led on 和 led off，并同步拍摄板上红灯" width="350">

## 下载与运行

这套流程依赖板上已有的 U-Boot 初始化 UART1。先打开 PuTTY，开发板上电后在倒计时期间按 `d`，看到 `zynq-uboot>` 后保持该状态。以下命令在 **SDK 的 XSCT Console** 中执行。

```tcl
connect
jtag targets
```

如果已经连接可跳过 `connect`。以下示例假设 HS3 编号为 1，请按上一步输出调整编号，并把两个路径改成本机 SDK 工作区和[下载脚本](scripts/cp5_stage3.tcl)的实际路径。

```tcl
jtag targets 1
jtag frequency 1000000
targets -set -filter {name =~ "ARM*#0"}
stop
set cp5root {D:/fpga/cp5_letter_shell/cp5_letter_shell.sdk}
source -encoding utf-8 {D:/fpga/05_ZYNQ_letter_shell/scripts/cp5_stage3.tcl}
```

脚本检查 ELF、IO PLL 和 UART 时钟，调整 FCLK0 至约 50 MHz，配置 FPGA，执行 `ps7_post_config`，再复位核 0 并加载 ELF。这样能保留 U-Boot 已配置好的串口。脚本仅临时加载程序，不写入 Flash。

看到 `Stage 3 loaded. Type con in XSCT to start.` 后，在 XSCT 输入 `con`。回到 PuTTY，等 `letter:/$` 出现后逐行输入演示中的命令。若时钟检查报错，先停止下载，核对启动状态与硬件配置，不要跳过检查。

## 一条命令如何点亮红灯

1. [main.c](software/src/main.c) 的 `shell_init` 把串口收发函数交给 Shell。`SHELL_TASK_WHILE` 设为 0，主循环反复调用 `shellTask`。`uart_read` 每次最多取一个字节，没有数据就立即返回。
2. [shell.c](software/src/shell.c) 的 `shellHandler` 逐字处理输入。按回车后，`shellEnter` 调用 `shellExec`，再由 `shellParserParam` 拆分参数，`shellSeekCommand` 查表，`shellRunCommand` 调用对应函数。
3. `SHELL_EXPORT_CMD` 将 `led` 和 `led_cmd` 注册到命令表。链接脚本用 `KEEP(*(shellCommand))` 保留表项，用 `_shell_command_start` 和 `_shell_command_end` 标出表的范围。`help` 可以列出这些命令，`help led` 可以查看用法。
4. 输入 `led on` 时，`argc` 为 2，`argv[1]` 为 `"on"`。`led_cmd` 调用 `XGpio_DiscreteWrite`，通过 PS 的 `M_AXI_GP0` 和 AXI 互连写入 `axi_gpio_0`（基址 `0x41200000`，通道 1 的第 0 位）。[W14 红灯](hardware/cp5_letter_shell.srcs/constrs_1/new/led_red.xdc)低电平有效，写 0 点亮，写 1 熄灭。参数错误时仅提示用法，保持灯的状态。

## 源码说明

默认 `CP5_STAGE` 为 3，启用完整的 Shell 和 LED 命令。排查串口时可改为 1 测试回显，改为 2 测试基础 Shell。随附的下载脚本只接受第 3 阶段的 ELF。

Shell 源码来自 [Letter Shell](https://github.com/NevermindZZT/letter-shell)，保留 [MIT 许可证](software/letter-shell-LICENSE.txt)。移植时修改了 `shell_cfg.h` 的任务循环配置，并在 `shell_ext.h` 引入 `<stddef.h>` 以提供 `size_t` 定义。
