`timescale 1ns / 1ps
// ---------------------------------------------------------------------------
// tb_spi_master.v : self-checking test of spi_master against a behavioural
// SPI slave for all four SPI modes (CPOL/CPHA = 00, 01, 10, 11).
//   master -> slave : 0xA5
//   slave  -> master: 0xC3
// ---------------------------------------------------------------------------

module spi_mode_test #(
    parameter integer MODE      = 0,
    parameter integer CLK_FREQ  = 1_000_000,
    parameter integer SCLK_FREQ = 100_000
)(
    input  wire clk,
    input  wire rst_n,
    output reg  finished,
    output reg  ok
);
    localparam integer CPOL     = (MODE >= 2) ? 1 : 0;
    localparam integer CPHA     = (MODE % 2);
    localparam [7:0]   TX_BYTE  = 8'hA5;
    localparam [7:0]   SLV_BYTE = 8'hC3;

    reg         start;
    reg  [7:0]  tx_data;
    wire [7:0]  rx_data;
    wire        mosi, sclk, cs_n, busy, done;
    reg         miso;
    reg  [7:0]  slave_rx;
    reg         slave_done;
    integer     i;

    spi_master #(
        .CLK_FREQ (CLK_FREQ),
        .SCLK_FREQ(SCLK_FREQ),
        .CPOL     (CPOL),
        .CPHA     (CPHA)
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

    // Behavioural SPI slave (MSB first, 8 bits):
    //   CPHA=0: MISO driven before the leading edge / on trailing edges,
    //           MOSI sampled on leading edges
    //   CPHA=1: MISO driven on leading edges, MOSI sampled on trailing edges
    initial begin
        miso       = 1'b0;
        slave_rx   = 8'h00;
        slave_done = 1'b0;

        @(negedge cs_n);
        if (CPHA == 0) miso = SLV_BYTE[7];

        for (i = 0; i < 8; i = i + 1) begin
            if (CPHA == 0) begin
                if (CPOL == 0) @(posedge sclk); else @(negedge sclk);   // leading: sample
                slave_rx = {slave_rx[6:0], mosi};
                if (i < 7) begin
                    if (CPOL == 0) @(negedge sclk); else @(posedge sclk); // trailing: next bit
                    miso = SLV_BYTE[6-i];
                end
            end else begin
                if (CPOL == 0) @(posedge sclk); else @(negedge sclk);   // leading: drive
                miso = SLV_BYTE[7-i];
                if (CPOL == 0) @(negedge sclk); else @(posedge sclk);   // trailing: sample
                slave_rx = {slave_rx[6:0], mosi};
            end
        end
        slave_done = 1'b1;
    end

    initial begin
        start    = 1'b0;
        tx_data  = 8'h00;
        finished = 1'b0;
        ok       = 1'b0;

        @(posedge rst_n);
        @(negedge clk);
        tx_data = TX_BYTE;
        start   = 1'b1;
        @(negedge clk);
        start   = 1'b0;

        wait (done == 1'b1);
        wait (slave_done == 1'b1);
        #1;

        if ((slave_rx === TX_BYTE) && (rx_data === SLV_BYTE)) begin
            ok = 1'b1;
            $display("SPI MODE %0d OK   master->slave 0x%02x, slave->master 0x%02x",
                     MODE, slave_rx, rx_data);
        end else begin
            ok = 1'b0;
            $display("SPI MODE %0d FAIL slave got 0x%02x (exp 0x%02x), master got 0x%02x (exp 0x%02x)",
                     MODE, slave_rx, TX_BYTE, rx_data, SLV_BYTE);
        end
        finished = 1'b1;
    end
endmodule

module tb_spi_master;
    reg clk   = 1'b0;
    reg rst_n = 1'b0;
    always #500 clk = ~clk;   // 1 MHz simulation clock

    wire f0, f1, f2, f3;
    wire ok0, ok1, ok2, ok3;

    spi_mode_test #(.MODE(0), .CLK_FREQ(1_000_000), .SCLK_FREQ(100_000)) t0 (
        .clk(clk), .rst_n(rst_n), .finished(f0), .ok(ok0));
    spi_mode_test #(.MODE(1), .CLK_FREQ(1_000_000), .SCLK_FREQ(100_000)) t1 (
        .clk(clk), .rst_n(rst_n), .finished(f1), .ok(ok1));
    spi_mode_test #(.MODE(2), .CLK_FREQ(1_000_000), .SCLK_FREQ(100_000)) t2 (
        .clk(clk), .rst_n(rst_n), .finished(f2), .ok(ok2));
    spi_mode_test #(.MODE(3), .CLK_FREQ(1_000_000), .SCLK_FREQ(100_000)) t3 (
        .clk(clk), .rst_n(rst_n), .finished(f3), .ok(ok3));

    initial begin
        #2000;
        rst_n = 1'b1;
        wait (f0 && f1 && f2 && f3);
        #10;
        if (ok0 && ok1 && ok2 && ok3)
            $display("SPI MASTER MODE 0..3 TEST PASSED");
        else
            $display("SPI MASTER TEST FAILED");
        $finish;
    end

    initial begin
        #2_000_000;
        $display("SPI MASTER TEST TIMEOUT");
        $finish;
    end
endmodule
