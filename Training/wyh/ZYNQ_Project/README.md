# EBAZ4205 Zynq-7000 Vivado 工程合集

在 EBAZ4205（Zynq-7000，扩展板 3.3V DATA1/DATA2/DATA3 排针）上做的三个课程小工程：
纯 PL 的 UART 回显、纯 PL 的 SPI 主机回环自测、PS 侧的 I2C 工程（SEN0670 手势传感器 / AT24C02 EEPROM）。
全部用 Vivado 2018.3 创建，PS 端程序用 Xilinx SDK 2018.3。

## 1. 三个工程一览

| 目录 | 工程内容 | 代码位置 | 状态 |
|---|---|---|---|
| `vivado_projects/Uart project` | **纯 PL UART 回显**：`rxd` 收字节、原样从 `txd` 发回；115200 8N1；PS7 只提供 50 MHz `FCLK_CLK0` 和 `FCLK_RESET0_N` | `.srcs/sources_1/new/uart_echo_pl.v`、`uart_echo_top.v`、`uart_rx.v`、`uart_tx.v` | 仿真通过；比特流已生成；上板未验证 |
| `vivado_projects/SPI project` | **纯 PL SPI 主机 + 回环自测**：`spi_master` 8 位 MSB first、支持模式 0~3；`spi_loopback_top` 每轮发 `0x55/0xA5/0x00/0xFF` 并逐字节比对，`pass` 输出结果；需要 `MOSI↔MISO` 跳线 | `.srcs/sources_1/new/spi_loopback_pl.v`、`spi_loopback_top.v`、`spi_master.v` | 仿真通过（4 种模式）；比特流已生成；上板未验证 |
| `vivado_projects/I2C gesture` | **PS 侧 I2C 工程**：Block Design = ZYNQ7 PS + PS I2C0（EMIO）+ PL AXI IIC + AXI Interconnect + Processor System Reset；PS 端 C 程序读 SEN0670 手势传感器（或 AT24C02 EEPROM） | 硬件：`I2C gesture.srcs/sources_1/bd/design_1/design_1.bd`、约束 `constrs_1/new/pin.xdc`；软件：`ps_sdk/` | 比特流已生成；C 代码交叉编译通过；上板未验证 |

## 2. 目录结构

```
EBAZ4205_Vivado_Projects/
├─ README.md
├─ .gitignore
├─ vivado_projects/
│  ├─ I2C gesture/
│  │  ├─ I2C gesture.xpr
│  │  ├─ I2C gesture.srcs/          # design_1.bd、wrapper、pin.xdc、IP 配置(hw_handoff 等)
│  │  ├─ bitstream/design_1_wrapper.bit
│  │  └─ sdk_handoff/design_1_wrapper.hdf   # 给 SDK 创建 Hardware Platform 用
│  ├─ SPI project/
│  │  ├─ SPI project.xpr
│  │  ├─ SPI project.srcs/          # RTL、XDC、两个 testbench、BD 与 IP
│  │  └─ bitstream/design_1_wrapper.bit
│  └─ Uart project/
│     ├─ Uart project.xpr
│     ├─ Uart project.srcs/         # RTL、XDC、testbench、BD 与 IP
│     └─ bitstream/design_1_wrapper.bit
├─ ps_sdk/
│  ├─ i2c_ps/src/{main.c, lscript.ld}   # PS AT24C02 EEPROM 读写 demo（XIicPs，PS I2C0 EMIO）
│  └─ sen0670/main.c + examples/        # PS SEN0670 手势传感器应用 + 4 个入门例程
├─ docs/
│  ├─ ebaz4205_pinout.md                # EBAZ4205 DATA1/2/3 引脚速查表
│  └─ spi_learn/                        # 简化版 Mode0 注释模块 + 5 道改代码练习及答案
└─ (未打包：.runs/.cache/.sim/.ip_user_files/.Xil、SDK BSP 生成代码、.elf 等生成物)
```

## 3. 引脚与接线（3.3V LVCMOS33，扩展板 DATA 排针）

| 工程 | 信号 | FPGA 引脚 | 排针 | 接法 |
|---|---|---|---|---|
| Uart project | `rxd` | H16 | DATA1-6 | 接 3.3V USB-TTL 的 **TXD** |
| Uart project | `txd` | B19 | DATA1-7 | 接 USB-TTL 的 **RXD** |
| SPI project | `cs_n` | A20 | DATA1-5 | 片选（低有效） |
| SPI project | `sclk` | H16 | DATA1-6 | SPI 时钟，默认 1 MHz |
| SPI project | `mosi` | B19 | DATA1-7 | 主机输出 |
| SPI project | `miso` | B20 | DATA1-8 | 主机输入（**跳线到 B19 做回环**） |
| SPI project | `pass` | C20 | DATA1-9 | 自测结果，1=最近一轮 4 字节全部一致 |
| I2C gesture | PS I2C0 SCL | P18 | DATA3-7 | 接 SEN0670/EEPROM 的 SCL |
| I2C gesture | PS I2C0 SDA | M17 | DATA3-8 | 接 SEN0670/EEPROM 的 SDA |
| I2C gesture | AXI IIC SCL | H16 | DATA1-6 | 备用（PL 软核 IIC，XIic 驱动） |
| I2C gesture | AXI IIC SDA | B19 | DATA1-7 | 备用 |

接线注意：

- 所有 IO 都是 **3.3V**；USB-TTL 必须用 3.3V 档，共地（GND 与板子 GND 相连），TX/RX 交叉。
- 三个比特流里同一引脚（H16、B19 等）复用给不同外设，**同一时间只下载一个比特流**。
- I2C 的 SCL/SDA 是开漏，XDC 里开了内部上拉（`PULLUP true`），接传感器时建议外接 4.7 kΩ 上拉到 3.3V。
- SPI 回环只需一根杜邦线把 B19（MOSI）和 B20（MISO）连起来；UART 回显只接 USB-TTL。
- 板子 PS 时钟/复位来自 PS7 的 `FCLK_CLK0`（50 MHz）与 `FCLK_RESET0_N`，所以**每个 PL 工程上电都需要执行 PS 初始化**（SDK 最小程序 / `ps7_init`，或用 JTAG 调试时由 SDK 自动完成）。

### 仿真结果（xvlog / xelab / xsim，Vivado 2018.3）

- UART：`uart_echo_top` 回显 `0x55 / 0xA5 / 0x00 / 0xFF` 全部一致，`TEST PASSED`。
- SPI：`tb_spi_master` 在模式 0/1/2/3 下主机发 `0xA5`、行为级从机回 `0xC3` 均正确（`SPI MASTER MODE 0..3 TEST PASSED`）；`tb_spi_loopback` 四种模式并行全部通过（`SPI LOOPBACK ALL MODES PASSED`）。

### 模块要点

- **UART（PL）**：`uart_echo_pl`（顶层包装，参数 `CLK_FREQ=50_000_000`、`BAUD=115200`）→ `uart_echo_top`（收到 `rx_valid` 锁存字节，启动 `tx_start`）→ `uart_rx` / `uart_tx`。分频 `DIV = CLK_FREQ/BAUD = 434`，位中点采样，8N1，1 字节缓冲（无 FIFO / 无流控）。
- **SPI（PL）**：`spi_loopback_pl`（BD 包装）→ `spi_loopback_top`（演示控制）→ `spi_master`（协议本体）。
  - `spi_master`：`HALF = CLK_FREQ/(2*SCLK_FREQ) = 25`（50 MHz → 1 MHz SCLK）；状态机 `S_IDLE → S_SETUP → S_RUN → S_HOLD → S_DONE`；`start` 单拍启动，`done` 单拍完成，`busy` 指示忙；按 `CPOL/CPHA` 选择空闲电平与采样/换位沿；每字节一帧片选，8 位 MSB first。
  - `spi_loopback_top`：复位后先等 `GAP_CYCLES = 25_000_000`（0.5 s @50 MHz），依次发 `0x55, 0xA5, 0x00, 0xFF` 并比较回读值，4 个全对则 `pass=1`，否则 0；循环执行。
  - 默认 Mode 0（CPOL=0，CPHA=0）；硬件回环需要 B19↔B20 跳线（或接真实 SPI 从机并把 `miso` 接从机输出、去掉跳线）。
  - 注意：这是**自环回自测演示**，不是通用 SPI 从机驱动，未实现多字节连续帧、寄存器命令序列、中断/DMA 等。

## 4. PS 端 SDK 流程

### 4.1 C 代码说明

- `ps_sdk/i2c_ps/src/main.c`：**AT24C02 EEPROM demo**（PS I2C0 EMIO，P18 SCL / M17 SDA）。7 位器件地址 `0x50`；写 `mem_addr=0x00, data=0xA5`，等待写周期后随机读回比较，`xil_printf` 打印 `OK / MISMATCH`。使用 `XIicPs` 驱动（`XPAR_XIICPS_0_DEVICE_ID`，基址 `0xE0004000`），SCL 100 kHz。EEPROM 模块 A0~A2 接地，总线加上拉。
- `ps_sdk/sen0670/main.c`：**SEN0670 手势传感器**（PS I2C0 EMIO，P18 SCL / M17 SDA，7 位地址 `0x3A`，400 kHz）。轮询方式：`XIicPs_MasterSendPolled/MasterRecvPolled` 发送 DFRobot transport 命令（AVAILABLE `10 03 00 00 00 00` 读、READ/WRITE 分块），解析二进制帧（`55 AA ...` 总长 `11+plen`，CRC16-CCITT）并解析手势结果，AT 命令配置/触发（`AT+INVOKE=1,0,1`）。根据 DFRobot_HumanPose 协议编写，**仅交叉编译通过，尚未上板验证**。
- `ps_sdk/sen0670/examples/`：`i2c_scan.c`（扫 `0x08~0x77` 找设备）、`ps_i2c_selftest.c`（读 XIicPs 寄存器自检）、`eeprom24c02.c`（字节写/随机读）、`sen0670_probe.c`（发 AT 命令并打印原始十六进制）。均为同平台、已编译但未上板。
- 基址/宏：PS I2C0（XIicPs）：`0xE0004000`；PL AXI IIC（XIic）：`0x41600000`、`XPAR_IIC_0_DEVICE_ID`，对应 `uart_echo` 等工程一样都通过 PS7 的 `M_AXI_GP0`/AXI Interconnect 访问。

### 4.2 UART 串口打印（可选）

- `ps_sdk` 里的 C 程序用 `xil_printf` 打印。要看到输出，走 **PS 硬核 UART1 MIO24/MIO25**：EBAZ4205 上 J7（4 针 2.0 mm，未焊接）从左到右：1 GND、2 TXD（MIO24，管脚 A16）、3 RXD（MIO25，管脚 F15）、4 3.3V 输出。USB-TTL：GND↔GND，TTL_TXD↔RXD 引脚（F15），TTL_RXD↔TXD 引脚（A16），115200 8N1。
- 该 UART1 必须在 PS7 的 MIO Configuration 里勾选（MIO 24..25），重新 Generate Bitstream/Export Hardware 并更新 SDK Hardware Platform/BSP；BSP 的 `stdout` 设为 `ps7_uart_1`。这和 PL 的 `uart_echo_pl` 工程是两套独立 UART。

## 5. 备注与限制

- 仓库只含源码/约束/BD/IP 配置/仿真文件，不含 `.runs`、`.cache`、`.sim`、`.ip_user_files`、`.Xil`、SDK BSP 生成文件、`.elf` 等生成物；打开后重新 Generate Bitstream / Build 即可。
- I2C gesture 工程中同时存在两套独立 I2C 通路：PS I2C0（EMIO，P18/M17，XIicPs）与 PL AXI IIC（H16/B19，XIic），接传感器时只能选一对使用，不要同时驱动。
- SPI 回环演示只为验证 SPI 时序与收发通路；接真实从机时请按其手册配置 CPOL/CPHA、SCLK 频率与命令格式。
- `docs/spi_learn/` 是学习用的精简版（只保留 Mode 0 的逐行中文注释 `spi_master_m0.v` + 配套 `tb_spi_m0.v` + 5 道练习 `spi_exercises.md`），不属于三个工程本体。
- `docs/ebaz4205_pinout.md` 汇总了 DATA1/2/3 各引脚球号及特殊功能注释，接线前请再对照原板/转接板丝印。

## 6. 参考

- EBAZ4205 引脚表：社区整理的 `EBAZ4205.xdc` 与原理图（见 `docs/ebaz4205_pinout.md` 内说明）
- DFRobot_HumanPose（SEN0670 协议参考）
- Xilinx Vivado 2018.3 / SDK 2018.3
