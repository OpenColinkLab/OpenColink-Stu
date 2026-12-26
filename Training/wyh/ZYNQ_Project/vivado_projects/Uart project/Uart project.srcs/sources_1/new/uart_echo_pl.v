`timescale 1ns / 1ps

module uart_echo_pl #(
    parameter integer CLK_FREQ = 50_000_000,
    parameter integer BAUD     = 115200
)(
    input  wire clk,
    input  wire rst_n,
    input  wire rxd,
    output wire txd
);
    uart_echo_top #(
        .CLK_FREQ(CLK_FREQ),
        .BAUD    (BAUD)
    ) u_echo (
        .clk      (clk),
        .rst_n    (rst_n),
        .rxd      (rxd),
        .txd      (txd),
        .dbg_data (),
        .dbg_valid()
    );
endmodule
