# SPI 小练习（5 道，配套精简版 Mode 0 主机）

配套文件（都在本目录）：

| 文件 | 作用 |
|---|---|
| [spi_master_m0.v](<D:/Deepseek/verilog_pl/spi/learn/spi_master_m0.v>) | 精简版 SPI 主机，只支持 Mode 0，逐行中文注释 |
| [tb_spi_m0.v](<D:/Deepseek/verilog_pl/spi/learn/tb_spi_m0.v>) | 精简版的仿真（含行为级从机模型，回 0xC3） |
| 上级目录 `../spi_master.v` 等 | 原来的完整版（支持 Mode 0~3） |

## 先跑通仿真

在 PowerShell 里（工作目录 `D:\Deepseek\verilog_pl\spi\learn`）：

```powershell
cd D:\Deepseek\verilog_pl\spi\learn
& 'C:\Xilinx\Vivado\2018.3\bin\xvlog.bat' spi_master_m0.v tb_spi_m0.v
& 'C:\Xilinx\Vivado\2018.3\bin\xelab.bat' tb_spi_m0 -s sim_m0
& 'C:\Xilinx\Vivado\2018.3\bin\xsim.bat' sim_m0 -runall
```

应该看到两行 `BYTE1/BYTE2 PASS` 和 `SPI MODE0 SIMPLE TEST PASSED`。

想用图形看波形，在 Vivado 里建工程后把 `tb_spi_m0` 设为仿真顶层，Run Simulation；或者用下面的 Tcl 让 xsim 生成 wdb 再用 `xsim --gui sim_m0.wdb`：

```powershell
& 'C:\Xilinx\Vivado\2018.3\bin\xsim.bat' sim_m0 -view sim_m0.wdb -gui
```
（`-view` 的波形文件名以 xsim 实际生成的 .wdb 为准；也能直接用 Vivado 的 Add Sources 把这两个文件加进工程跑 Simulation。）

---

## 五道题（先做，再看文末参考答案）

### 练习 1：改波特率，算分频
在 50 MHz 输入时钟下，把 `spi_master_m0` 的 `SCLK_FREQ` 从 `1_000_000` 改成 `500_000`：

1. `HALF_RAW`、`HALF`、`HALF_M1` 各是多少？
2. `sclk` 的一个周期是多少微秒？占多少个 `clk`？

### 练习 2：换掉 loopback 的测试字节
打开 `../spi_loopback_top.v`，把每轮发送的 4 个字节 `0x55, 0xA5, 0x00, 0xFF` 改成 `0xAA, 0x0F, 0xF0, 0x81`。

1. 需要改哪个函数/哪一行？
2. `idx` 的位宽（2 位）和 `pass` 的判断逻辑要不要改？为什么？

### 练习 3：把完整版砍成只有 Mode 0
在 `../spi_master.v` 里只保留 CPOL=0、CPHA=0 的行为（可强制让 `SCLK_IDLE=0`、采样/换位只走 `CPHA==0` 分支；或者写死等价逻辑），然后跑原来的 `tb_spi_master.v`：

1. 4 个 MODE 中哪些能 PASS，哪些会 FAIL 或 TIMEOUT？
2. 用一两句话说明为什么它们会失败（从 sclk 空闲电平、采样沿/换位沿两个角度说）。

### 练习 4：去掉片选保持时间（S_HOLD）
在 `spi_master_m0.v` 里，把第 8 位下降沿后的收尾直接写在 `S_TRAIL` 里：不再等半周期，而是立刻 `cs_n<=1; rx_data<=rx_shift; done<=1; state<=S_IDLE;`（把 `S_HOLD` 绕过）。

1. 跑 `tb_spi_m0.v`，仿真还能 PASS 吗？
2. 对一台真实从机（例如一片 SPI Flash/传感器）可能有什么影响？这与 SPI 手册里的哪个参数有关？

### 练习 5：读波形/算时间
用 `tb_spi_m0.v` 的参数（CLK_FREQ=1_000_000，SCLK_FREQ=100_000）看仿真：

1. `cs_n` 拉低到第一个 `sclk` 上升沿，中间隔了多少个 `clk` 周期？对应多少微秒？
2. 从第 1 个到第 8 个 `sclk` 上升沿，总共经过多少时间？
3. 如果把参数换回 50 MHz / 1 MHz，发完一个完整字节（含 setup 和 hold）一共要多久？

---

## 参考答案（先做完再看）

### 答案 1
- `HALF_RAW = 50_000_000 / (2 * 500_000) = 50`
- `HALF = max(50, 1) = 50`，`HALF_M1 = 49`
- `sclk` 每 50 个 `clk` 翻转一次 → 周期 = 100 个 `clk` = 100 × 20 ns = **2 μs**（即 500 kHz，每次翻转 1 μs）。
- 原 1 MHz 时是 25/24，周期 1 μs。记住：`sclk 周期 = CLK_FREQ / SCLK_FREQ` 个 clk。

### 答案 2
- 只改 `spi_loopback_top.v` 里的 `function [7:0] test_byte`（`case (idx)` 的 4 个分支：`2'd0: 0xAA; 2'd1: 0x0F; 2'd2: 0xF0; 2'd3: 0x81;`），其它都不用动。
- `idx` 还是 2 位（0~3 刚好 4 个字节）；`pass` 只在 `idx==3` 时用最后一个比较结果判断，不需要改。
- 注意：在纯仿真里没有外部跳线，靠 `spi_loopback_pl` 行不行？不行——`spi_loopback_top` 需要外部把 MOSI 接回 MISO（板上跳线 B19↔B20，仿真里的 `tb_spi_loopback` 用 `assign miso=mosi`），否则 `rx_data` 读到的不是自己发的字节，pass=0。

### 答案 3
- 只有 `MODE=0` 的测试能 PASS；`MODE=1/2/3` 会 FAIL 或 TIMEOUT。
- 原因：`tb_spi_master.v` 里的从机模型是**按每种 MODE 的 CPOL/CPHA 去采样/驱动的**。
  - 主机被砍成只有 Mode 0（空闲低、上升沿采样），而 MODE=1 的从机在后沿（下降沿）采样、MODE=2 的从机空闲为高且沿位置也不同、MODE=3 的从机是上升沿驱动+后沿采样——沿对不上，采到的位全错。
  - MODE=2 还会遇到 sclk 空闲电平不对，从机会按上升沿/下降沿的约定错位，通常表现为收到错误字节或等不到 done（超时）。
- 结论：协议两端的 CPOL/CPHA 必须一致。

### 答案 4
1. **仿真大概率仍然 PASS。** 因为从机在 sclk 上升沿（第 8 个）就已经把 MOSI 采走了，主机的 `rx_shift` 也在同一拍采到了 miso 第 8 位；`cs_n` 立刻拉高后，从机这边也不再有 sclk 边沿，`slave_cap` 不会变少。对测试平台这种“行为级从机”来说，多等半个周期的 hold 只是“不必要”。
2. 对真实从机：`cs_n` 在第 8 个 sclk 下降沿后立刻变高，片选保持时间 t_CSH（CS hold after last SCLK）可能不满足从机手册要求（有的器件需要 0.5~几个 sclk 周期，甚至更长），从机可能会忽略最后一帧/无法完成内部写操作，表现为数据偶发错误或时好时坏。setup（t_CSS，S_IDLE→S_LEAD 的半周期）同理也重要。因此完整版保留 S_SETUP/S_HOLD 是稳妥做法。

### 答案 5
1. `HALF = CLK_FREQ/(2*SCLK_FREQ) = 1_000_000/200_000 = 5` 个 `clk`（计数器 0~4），即 **5 μs**。（50 MHz/1 MHz 时是 25 个 clk = 0.5 μs。）
2. 第 1 个上升沿到第 8 个上升沿 = **7 个完整 sclk 周期** = 7 × 10 μs = **70 μs**（100 kHz 下 sclk 周期 10 μs）。
3. 50 MHz/1 MHz 时：`HALF=25` clk = 0.5 μs。setup 0.5 μs + 8 位（8 × 1 μs）+ hold 0.5 μs = **9 μs**。按分频公式 `8 * (CLK_FREQ/SCLK_FREQ) + CLK_FREQ/SCLK_FREQ = 9 * 50` 个 clk = 450 个 clk = 9 μs，一致。

---

## 做完之后的“自测清单”

能不看代码回答下面 6 个问题，这份 SPI 你就是“懂了”：

1. 顶层 7 个端口分别做什么？
2. `clk` 和 `sclk` 谁是输入、谁是输出？谁由谁分频出来？
3. 状态机的 4 个状态（完整版 5 个）叫什么，每个状态做什么？
4. `HALF = CLK_FREQ/(2*SCLK_FREQ)` 的含义是什么？
5. Mode 0 中 CPOL、CPHA 各决定什么？（空闲电平 / 第一个沿采样还是第二个沿采样）
6. 为什么需要 MOSI↔MISO 跳线？`pass` 在什么条件下为 1？
