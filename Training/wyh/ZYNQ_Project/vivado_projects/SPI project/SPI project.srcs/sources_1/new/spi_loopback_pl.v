`timescale 1ns / 1ps

module spi_loopback_pl #(
    parameter integer CLK_FREQ   = 50_000_000,
    parameter integer SCLK_FREQ  = 1_000_000,
    parameter integer CPOL       = 0,
    parameter integer CPHA       = 0,
    parameter integer GAP_CYCLES = 25_000_000
)(
    input  wire clk,
    input  wire rst_n,
    input  wire miso,
    output wire mosi,
    output wire sclk,
    output wire cs_n,
    output wire pass
);
    spi_loopback_top #(
        .CLK_FREQ  (CLK_FREQ),
        .SCLK_FREQ (SCLK_FREQ),
        .CPOL      (CPOL),
        .CPHA      (CPHA),
        .GAP_CYCLES(GAP_CYCLES)
    ) u_demo (
        .clk  (clk),
        .rst_n(rst_n),
        .miso (miso),
        .mosi (mosi),
        .sclk (sclk),
        .cs_n (cs_n),
        .pass (pass)
    );
endmodule
