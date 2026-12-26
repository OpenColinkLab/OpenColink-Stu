`timescale 1ns / 1ps
// ============================================================================
// spi_master_m0.v : 精简版 SPI 主机（逐行中文注释）
//
// 和完整版 spi_master.v 的关系：
//   - 完整版支持 CPOL/CPHA 四种模式，状态多、分支多；
//   - 这份只保留 Mode 0（CPOL=0, CPHA=0）：
//         sclk 空闲为低；上升沿采样 miso；下降沿更新 mosi。
//   - 其余行为与完整版一致：8 位、MSB 先发、每字节一帧片选、
//     拉高 done 的同时给出 rx_data。
//
// 时间轴（一个字节）：
//   cs_n  ___/~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~\___
//   sclk  _____________/‾‾‾‾\_____/‾‾‾‾\ ... /‾‾‾‾\_______________
//   mosi  ----D7--------D6---------D5-- ... --D0------------------
//             |<-- setup -->|<-- bit7 -->|   |<- bit0 ->|<- hold ->|
//   miso  ---------------D7（上升沿被采样）-------------------------
//
// 分频：HALF = CLK_FREQ / (2 * SCLK_FREQ)
//   50 MHz, 1 MHz 时 HALF = 25：每 25 个 clk 翻转一次 sclk。
// ============================================================================
module spi_master_m0 #(
    parameter integer CLK_FREQ  = 50_000_000,   // 输入 clk 频率（Hz）
    parameter integer SCLK_FREQ = 1_000_000     // 目标 sclk 频率（Hz）
)(
    input  wire       clk,      // 系统时钟（PS 给的 FCLK_CLK0，50 MHz）
    input  wire       rst_n,    // 异步复位，低有效
    input  wire       start,    // 启动脉冲（空闲时为 1 且只持续 1 个 clk）
    input  wire [7:0] tx_data,  // 要发送的字节（start 那一拍有效）
    input  wire       miso,     // 从机返回的数据（上升沿采样）
    output reg        mosi,     // 主机发出的数据（下降沿更新）
    output reg        sclk,     // SPI 时钟（空闲低）
    output reg        cs_n,     // 片选，低有效
    output reg  [7:0] rx_data,  // 收到的字节（done 那一拍起有效）
    output wire       busy,     // 1 = 正在收发
    output reg        done      // 完成脉冲，只持续 1 个 clk
);

    // ------------------------------------------------------------------
    // 分频常量（编译期就确定，不占任何硬件）
    // ------------------------------------------------------------------
    localparam integer HALF_RAW = CLK_FREQ / (2 * SCLK_FREQ);
    localparam integer HALF     = (HALF_RAW < 1) ? 1 : HALF_RAW;
    localparam [31:0]  HALF_M1  = HALF - 1;   // 计数器从 0 数到 HALF_M1

    // ------------------------------------------------------------------
    // 状态机的 4 个状态（Verilog 里用 localparam 给状态编码起名字）
    // ------------------------------------------------------------------
    localparam [2:0]
        S_IDLE  = 3'd0,   // 空闲：cs_n=1, sclk=0, 等 start
        S_LEAD  = 3'd1,   // sclk 拉低半周期（片选建立时间 / 位与位之间）
        S_TRAIL = 3'd2,   // sclk 拉高半周期（等待主机采样、从机换位）
        S_HOLD  = 3'd3;   // 8 位收完，等半周期后释放片选

    // ------------------------------------------------------------------
    // 内部寄存器（都用 reg，因为它们要在 always 里被赋值）
    // ------------------------------------------------------------------
    reg [2:0]  state;       // 当前状态
    reg [31:0] cnt;         // 分频计数器
    reg [7:0]  tx_shift;    // 发送移位寄存器
    reg [7:0]  rx_shift;    // 接收移位寄存器
    reg [2:0]  bit_cnt;     // 已经收发了几位（0~7）

    // busy 是组合逻辑：只要不在 IDLE 就是忙
    assign busy = (state != S_IDLE);

    // ------------------------------------------------------------------
    // 整个模块只有一个时序 always：所有寄存器都在 clk 上升沿更新
    // 复位用异步复位（negedge rst_n）
    // ------------------------------------------------------------------
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            // ---------------- 复位：回到安全空闲电平 ----------------
            state    <= S_IDLE;      // 状态 = 空闲
            cnt      <= 32'd0;       // 计数器清零
            tx_shift <= 8'h00;       // 移位寄存器清零
            rx_shift <= 8'h00;
            bit_cnt  <= 3'd0;
            mosi     <= 1'b0;        // 不输出
            sclk     <= 1'b0;        // Mode 0 空闲为低
            cs_n     <= 1'b1;        // 片选无效（高）
            rx_data  <= 8'h00;
            done     <= 1'b0;
        end else begin
            // 默认值：每一拍先把 done 清 0，只有完成那一拍才置 1
            // （非阻塞赋值 = 本拍先记下、时钟沿后生效）
            done <= 1'b0;

            case (state)
            // ======================================================
            S_IDLE: begin
                cs_n <= 1'b1;               // 片选保持无效
                sclk <= 1'b0;               // SPI 时钟保持空闲低
                if (start) begin            // 收到启动脉冲，开始一帧
                    cs_n     <= 1'b0;       // 1) 片选拉低
                    tx_shift <= tx_data;    // 2) 装入要发的字节
                    rx_shift <= 8'h00;      // 3) 清空接收移位寄存器
                    bit_cnt  <= 3'd0;       // 4) 位计数从 0 开始
                    mosi     <= tx_data[7]; // 5) Mode 0：时钟第一个沿之前
                                            //    就把最高位 D7 放到 MOSI 上
                    cnt      <= 32'd0;      // 6) 分频计数器清零
                    state    <= S_LEAD;     // 7) 进入“等半个周期”状态
                end
            end
            // ======================================================
            S_LEAD: begin
                // 在 sclk=0 的状态下等半周期
                if (cnt == HALF_M1) begin
                    cnt  <= 32'd0;          // 半周期到了，计数器清零
                    sclk <= 1'b1;           // 产生 sclk 上升沿（采样沿）
                    // 在上升沿把 miso 采进接收移位寄存器（左移，低位进）
                    rx_shift <= {rx_shift[6:0], miso};
                    state <= S_TRAIL;       // 转到“高电平半周期”状态
                end else begin
                    cnt <= cnt + 32'd1;     // 还没到，继续数
                end
            end
            // ======================================================
            S_TRAIL: begin
                // 在 sclk=1 的状态下等半周期
                if (cnt == HALF_M1) begin
                    cnt  <= 32'd0;
                    sclk <= 1'b0;           // 产生 sclk 下降沿（换位沿）
                    // 把发送移位寄存器左移一位，准备下一位
                    tx_shift <= {tx_shift[6:0], 1'b0};
                    // 注意：这里用的是“旧”的 tx_shift[6]（非阻塞赋值）
                    // 即下一位数据 D6/D5/.../D0
                    mosi <= tx_shift[6];
                    if (bit_cnt == 3'd7) begin
                        // 第 8 位（D0）已经发完，收尾
                        state <= S_HOLD;
                    end else begin
                        bit_cnt <= bit_cnt + 3'd1;
                        state   <= S_LEAD;  // 继续下一位
                    end
                end else begin
                    cnt <= cnt + 32'd1;
                end
            end
            // ======================================================
            S_HOLD: begin
                // 8 位都收发完，sclk 已回到低；再等半周期作为片选保持时间
                if (cnt == HALF_M1) begin
                    cnt     <= 32'd0;
                    cs_n    <= 1'b1;            // 释放片选
                    rx_data <= rx_shift;        // 把收到的字节交出去
                    done    <= 1'b1;            // 打一个完成脉冲
                    state   <= S_IDLE;          // 回到空闲
                end else begin
                    cnt <= cnt + 32'd1;
                end
            end
            // ======================================================
            default: state <= S_IDLE;        // 意外状态，回到空闲
            endcase
        end
    end

endmodule
