# EBAZ4205 引脚速查（DATA1/DATA2/DATA3 连接器）

> 适用：EBAZ4205（矿机控制板，Zynq-7010/7020 CLG400）。原板右侧 3 个 2.0 mm 间距 2×10P 的 DATA1/DATA2/DATA3 连接器，把 PL 的 I/O 引到排母；转接板把它们引到 2.54 mm 排针，丝印上印的就是 Zynq 的焊球号（如 B20、H16）。

## 一句话看懂

- **焊球号（A20、H16、B19、B20、C20…）是硬件固定的**：H16 永远在原板 DATA1 的第 6 脚，改不了。
- **焊球上跑什么信号是软件决定的**：在 XDC 里写 `set_property PACKAGE_PIN H16 [get_ports {rxd}]`，H16 就是 UART 的 rxd；写 `PACKAGE_PIN H16 [get_ports {sclk}]`，它就是 SPI 的 sclk。两者只是不同工程的不同分配。
- 所以"MISO 为什么是 B20"——因为我在 SPI 工程的 `spi_loopback_pl.xdc` 里把 `miso` 分给了 B20（DATA1-8）；换别的空闲 PL IO 也行，改 XDC 一行 + 改实际接线即可。选 B20 只是因为：它和 MOSI 用的 B19（DATA1-7）挨着，杜邦线一插就能做回环；同组 5 个脚 A20/H16/B19/B20/C20 都是 3.3V 的普通 PL IO，正好够 SPI 的 4 根线 + 1 个 pass。
- 板子上印的脚**不是"功能各不相同"**：绝大多数都是通用 PL IO；少数带特殊能力（MRCC/SRCC 时钟输入、DQS、专用 34 脚），另有少量是 3.3V/GND/空脚；转接板上还有 KEY/LED/SD 卡座可能占用部分脚（使用前查转接板原理图或用万用表量一下）。

## DATA1 / DATA2 / DATA3 公共脚位（每个 2×10P 连接器相同）

| 脚号 | 作用 |
|---|---|
| 1、2 | Vcc（转接板丝印 3.3V 对应引脚，用前以丝印为准） |
| 3、4、12 | GND |
| 10 | 空脚（NC） |
| 5–9、11、13–20 | 14 个 PL I/O（下表） |

每个连接器 14 个 I/O × 3 = 42 个可用 PL 脚。

## DATA1（全部 3.3V LVCMOS33，可用作普通 PL IO）

| 脚号 | 焊球 | 能力备注 |
|---|---|---|
| DATA1-5 | A20 | 普通 IO（AD8N） |
| DATA1-6 | H16 | MRCC 时钟输入脚 |
| DATA1-7 | B19 | 普通 IO |
| DATA1-8 | B20 | 普通 IO ← SPI MISO（本工程） |
| DATA1-9 | C20 | 普通 IO ← SPI pass（本工程） |
| DATA1-11 | H17 | MRCC 时钟输入脚 |
| DATA1-13 | D20 | 普通 IO |
| DATA1-14 | D18 | DQS 脚 |
| DATA1-15 | H18 | SRCC 时钟输入脚 |
| DATA1-16 | D19 | 普通 IO |
| DATA1-17 | F20 | DQS 脚 |
| DATA1-18 | E19 | 普通 IO |
| DATA1-19 | F19 | DQS 脚 |
| DATA1-20 | K17 | MRCC 时钟输入脚 |

## DATA2

| 脚号 | 焊球 | 能力备注 |
|---|---|---|
| DATA2-5 | G20 | 普通 IO |
| DATA2-6 | J18 | SRCC 时钟输入脚 |
| DATA2-7 | G19 | 普通 IO |
| DATA2-8 | H20 | 普通 IO |
| DATA2-9 | J19 | 普通 IO |
| DATA2-11 | K18 | MRCC 时钟输入脚 |
| DATA2-13 | K19 | 普通 IO |
| DATA2-14 | J20 | 普通 IO |
| DATA2-15 | L16 | SRCC 时钟输入脚 |
| DATA2-16 | L19 | DQS 脚 |
| DATA2-17 | M18 | 普通 IO |
| DATA2-18 | L20 | DQS 脚 |
| DATA2-19 | M20 | 普通 IO |
| DATA2-20 | L17 | SRCC 时钟输入脚 |

## DATA3

| 脚号 | 焊球 | 能力备注 |
|---|---|---|
| DATA3-5 | M19 | 普通 IO |
| DATA3-6 | N20 | SRCC 时钟输入脚 |
| DATA3-7 | P18 | 普通 IO ← PS I2C0 EMIO 的 SCL（I2C 工程） |
| DATA3-8 | M17 | 普通 IO ← PS I2C0 EMIO 的 SDA（I2C 工程） |
| DATA3-9 | N17 | 普通 IO |
| DATA3-11 | P20 | SRCC 时钟输入脚 |
| DATA3-13 | R18 | 普通 IO |
| DATA3-14 | R19 | 专用 IO（IO_0_34） |
| DATA3-15 | P19 | MRCC 时钟输入脚 |
| DATA3-16 | T20 | DQS 脚 |
| DATA3-17 | U20 | DQS 脚 |
| DATA3-18 | T19 | 专用 IO（IO_25_34） |
| DATA3-19 | V20 | 普通 IO |
| DATA3-20 | U19 | MRCC 时钟输入脚 |

## 板上其他常用引脚（不在 DATA 排针上）

| 功能 | 焊球/引脚 | 说明 |
|---|---|---|
| 绿灯 LED | W13 | PL IO，原板板载 LED |
| 红灯 LED | W14 | PL IO，原板板载 LED |
| 风扇 J5_SPEED / J5_PWM | V15 / V12 | 原板 J5 接口（需改动/未焊接时无引出） |
| 风扇 J3_SPEED / J3_PWM | V13 / U12 | 原板 J3 接口 |
| X5 晶振输入 | N18 | 仅当 X5 焊了 50MHz 晶振时可用作 `clk`，XDC 另加 `create_clock -period 10.000` |
| ENET0 GMII | U14 U15 W19 W16 Y17 V17 V16 Y16 Y19 V18 Y18 W18 | 板载以太网 PHY（IP101GA）占用，不建议当普通 IO |
| PS UART1 | MIO24 = A16 (TXD)，MIO25 = F15 (RXD) | 在 J7 排针（默认未焊），115200 8N1；纯 PS 串口用这组 |
| PS 配置/启动 | R2577 / R2584 等 | 启动模式拨码/电阻；JTAG 调试前确认处于 JTAG 模式 |
| JTAG | J8（2×7 2.0mm） | 原板未焊排针；某 XVC 远程调试设计把 DATA1-15/16/19/20 当 TCK/TMS/TDI/TDO 用，属该工程自定义，不是固定功能 |

## 三个工程实际用到的脚（都在 DATA 排针上，LVCMOS33）

| 工程 | 信号 → 焊球（连接器脚号） |
|---|---|
| PL UART 回显（Verilog） | rxd → H16（DATA1-6），txd → B19（DATA1-7） |
| PL SPI 主机回环（Verilog） | cs_n → A20（DATA1-5），sclk → H16（DATA1-6），mosi → B19（DATA1-7），miso → B20（DATA1-8），pass → C20（DATA1-9） |
| PS I2C0（EMIO，PS 硬核 + PL 引脚） | SCL → P18（DATA3-7），SDA → M17（DATA3-8），SCL/SDA 各 4.7k 上拉到 3.3V |

> 三个工程是独立的，复用同一物理脚没问题（同一时刻只下载一个比特流）。如果要在同一个设计里同时用 UART 和 SPI，就要给它们分不同的脚，例如 UART 用 DATA1-11(H17)/DATA1-13(D20)，SPI 保持 DATA1-5~9。

## 参考来源

- xjtuecho/EBAZ4205 — Development/EBAZ4205.xdc（焊球↔DATA 脚号权威对照，42 个 IO + 其他板载脚）: https://raw.githubusercontent.com/xjtuecho/EBAZ4205/master/Development/EBAZ4205.xdc
- Tom's computer pages — EBAZ4205 IO connectors（每连接器 1/2=Vcc、3/4/12=GND、10=NC，及 42 脚焊球/IO 名）: http://kofa.mmto.arizona.edu/zynq/ebaz/io.html
- Qiita（Takaraya）— 从原板 CSV 统计 60 脚中 42 个信号脚、示例 DATA1-5 A20 …: https://qiita.com/Takaraya/items/166b8e0cd1779d43d207
- embed-me/ebaz4205_fpga README — DATA1-15/16/20/19 做 XVC JTAG 的用法: https://github.com/embed-me/ebaz4205_fpga/tree/rel-v2020.1-xvc
- kan573 Qiita — EBAZ4205 板卡介绍（J7=UART 等）: https://qiita.com/kan573/items/e951a0b2e26e19372800
