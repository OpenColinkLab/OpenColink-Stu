`timescale 1ns / 1ps
// ---------------------------------------------------------------------------
// tb_spi_loopback.v : self-checking test of the PL SPI loopback demo.
//   MOSI is wired back to MISO (miso = mosi) - the same jumper wire used on
//   the board.  Four instances run SPI mode 0..3 in parallel; each must send
//   0x55, 0xA5, 0x00, 0xFF and receive the same bytes back.
// ---------------------------------------------------------------------------
module tb_spi_loopback;
    localparam integer CLK_FREQ  = 1_000_000;
    localparam integer SCLK_FREQ = 100_000;
    localparam integer GAP       = 200;

    reg clk   = 1'b0;
    reg rst_n = 1'b0;
    always #500 clk = ~clk;   // 1 MHz

    wire [3:0] mosi;
    wire [3:0] sclk;
    wire [3:0] cs_n;
    wire [3:0] pass;
    wire [3:0] miso;
    assign miso = mosi;       // external loopback: MOSI -> MISO

    spi_loopback_pl #(
        .CLK_FREQ(CLK_FREQ), .SCLK_FREQ(SCLK_FREQ),
        .CPOL(0), .CPHA(0), .GAP_CYCLES(GAP)
    ) dut0 (
        .clk(clk), .rst_n(rst_n), .miso(miso[0]), .mosi(mosi[0]),
        .sclk(sclk[0]), .cs_n(cs_n[0]), .pass(pass[0]));

    spi_loopback_pl #(
        .CLK_FREQ(CLK_FREQ), .SCLK_FREQ(SCLK_FREQ),
        .CPOL(0), .CPHA(1), .GAP_CYCLES(GAP)
    ) dut1 (
        .clk(clk), .rst_n(rst_n), .miso(miso[1]), .mosi(mosi[1]),
        .sclk(sclk[1]), .cs_n(cs_n[1]), .pass(pass[1]));

    spi_loopback_pl #(
        .CLK_FREQ(CLK_FREQ), .SCLK_FREQ(SCLK_FREQ),
        .CPOL(1), .CPHA(0), .GAP_CYCLES(GAP)
    ) dut2 (
        .clk(clk), .rst_n(rst_n), .miso(miso[2]), .mosi(mosi[2]),
        .sclk(sclk[2]), .cs_n(cs_n[2]), .pass(pass[2]));

    spi_loopback_pl #(
        .CLK_FREQ(CLK_FREQ), .SCLK_FREQ(SCLK_FREQ),
        .CPOL(1), .CPHA(1), .GAP_CYCLES(GAP)
    ) dut3 (
        .clk(clk), .rst_n(rst_n), .miso(miso[3]), .mosi(mosi[3]),
        .sclk(sclk[3]), .cs_n(cs_n[3]), .pass(pass[3]));

    initial begin
        #2000;
        rst_n = 1'b1;
    end

    initial begin
        wait (rst_n == 1'b1);
        wait (pass === 4'b1111);
        #1000;
        if (pass === 4'b1111)
            $display("SPI LOOPBACK ALL MODES PASSED");
        else
            $display("SPI LOOPBACK FAILED pass=%b", pass);
        $finish;
    end

    initial begin
        #5_000_000;
        $display("SPI LOOPBACK TIMEOUT pass=%b", pass);
        $finish;
    end
endmodule
