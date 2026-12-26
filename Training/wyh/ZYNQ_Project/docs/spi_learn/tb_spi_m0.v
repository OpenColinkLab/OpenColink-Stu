`timescale 1ns / 1ps
// ============================================================================
// tb_spi_m0.v : 精简版 spi_master_m0 的仿真测试平台（只测 Mode 0）
//
// 作用：
//   - 给 DUT 提供 1 MHz 时钟（CLK_FREQ=1_000_000）
//   - 行为级从机（只用 always 块模拟，不是真实硬件）：
//       片选拉低时把 0xC3 的最高位放到 MISO；
//       sclk 上升沿采样 MOSI；
//       sclk 下降沿换下一位。
//   - 连续发两个字节 0xA5、0x3C，检查：
//       主机收到的 = 0xC3；
//       从机收到的 = 主机发的。
// ============================================================================
module tb_spi_m0;

    localparam integer CLK_FREQ  = 1_000_000;  // 仿真用 1 MHz，跑得快
    localparam integer SCLK_FREQ = 100_000;    // sclk = 100 kHz

    reg        clk = 1'b0;
    reg        rst_n = 1'b0;
    reg        start = 1'b0;
    reg  [7:0] tx_data = 8'h00;
    reg        miso = 1'b0;

    wire       mosi, sclk, cs_n, busy, done;
    wire [7:0] rx_data;

    // 从机模型用的变量
    reg  [7:0] slave_shift = 8'h00;
    reg  [7:0] slave_cap   = 8'h00;

    // DUT：参数按 CLK_FREQ/SCLK_FREQ 覆盖
    spi_master_m0 #(
        .CLK_FREQ  (CLK_FREQ),
        .SCLK_FREQ (SCLK_FREQ)
    ) dut (
        .clk     (clk),
        .rst_n   (rst_n),
        .start   (start),
        .tx_data (tx_data),
        .miso    (miso),
        .mosi    (mosi),
        .sclk    (sclk),
        .cs_n    (cs_n),
        .rx_data (rx_data),
        .busy    (busy),
        .done    (done)
    );

    // 1 MHz 时钟：半周期 500 ns
    always #500 clk = ~clk;

    // ------------------------------------------------------------------
    // 行为级从机（Mode 0）
    // 注意：这里用 = （阻塞赋值）只是简化仿真模型，综合代码里不这么写
    // ------------------------------------------------------------------
    // 片选下降沿：装入要回给主机的字节，先放最高位
    always @(negedge cs_n) begin
        slave_shift = 8'hC3;
        miso        = slave_shift[7];   // 0xC3 的 D7 = 1
    end

    // sclk 上升沿（采样沿）：从机采样 MOSI，相当于收到主机的字节
    always @(posedge sclk) begin
        if (!cs_n)
            slave_cap = {slave_cap[6:0], mosi};
    end

    // sclk 下降沿（换位沿）：从机把下一位放到 MISO 上
    always @(negedge sclk) begin
        if (!cs_n) begin
            slave_shift = {slave_shift[6:0], 1'b0};
            miso        = slave_shift[7];
        end
    end

    // ------------------------------------------------------------------
    // 测试激励
    // ------------------------------------------------------------------
    integer errors = 0;

    initial begin
        // 复位
        rst_n   = 1'b0;
        start   = 1'b0;
        tx_data = 8'h00;
        #2000;
        rst_n = 1'b1;

        // ---------------- 第 1 个字节：发 0xA5 ----------------
        @(negedge clk);
        tx_data = 8'hA5;
        start   = 1'b1;              // start 拉高，保持一个 clk 周期
        @(negedge clk);
        start   = 1'b0;              // 拉低，等 done
        wait (done);
        #1;
        if (rx_data === 8'hC3 && slave_cap === 8'hA5)
            $display("BYTE1 PASS: master sent %02h, slave got %02h, master got %02h",
                     tx_data, slave_cap, rx_data);
        else begin
            errors = errors + 1;
            $display("BYTE1 FAIL: master got %02h (exp C3), slave got %02h (exp A5)",
                     rx_data, slave_cap);
        end
        @(negedge clk);

        // ---------------- 第 2 个字节：发 0x3C ----------------
        tx_data = 8'h3C;
        start   = 1'b1;
        @(negedge clk);
        start   = 1'b0;
        wait (done);
        #1;
        if (rx_data === 8'hC3 && slave_cap === 8'h3C)
            $display("BYTE2 PASS: master sent %02h, slave got %02h, master got %02h",
                     tx_data, slave_cap, rx_data);
        else begin
            errors = errors + 1;
            $display("BYTE2 FAIL: master got %02h (exp C3), slave got %02h (exp 3C)",
                     rx_data, slave_cap);
        end

        if (errors == 0)
            $display("SPI MODE0 SIMPLE TEST PASSED");
        else
            $display("SPI MODE0 SIMPLE TEST FAILED (%0d errors)", errors);
        $finish;
    end

    // 看门狗：仿真跑太久直接结束，避免死循环
    initial begin
        #500000;
        $display("TIMEOUT: done 没有出现");
        $finish;
    end

endmodule
