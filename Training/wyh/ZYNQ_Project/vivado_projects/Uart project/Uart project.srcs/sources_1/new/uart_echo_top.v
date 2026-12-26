`timescale 1ns / 1ps

module uart_echo_top #(
    parameter integer CLK_FREQ = 50_000_000,
    parameter integer BAUD     = 115200
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire       rxd,
    output wire       txd,
    output wire [7:0] dbg_data,
    output wire       dbg_valid
);
    wire [7:0] rx_data;
    wire       rx_valid;
    wire       tx_busy;
    reg  [7:0] hold_data;
    reg        pending;
    wire       tx_start = pending & ~tx_busy;

    uart_rx #(
        .CLK_FREQ(CLK_FREQ), .BAUD(BAUD)
    ) u_rx (
        .clk   (clk),
        .rst_n (rst_n),
        .rxd   (rxd),
        .data  (rx_data),
        .data_valid(rx_valid),
        .frame_err ()
    );

    uart_tx #(
        .CLK_FREQ(CLK_FREQ), .BAUD(BAUD)
    ) u_tx (
        .clk   (clk),
        .rst_n (rst_n),
        .start (tx_start),
        .data  (hold_data),
        .txd   (txd),
        .busy  (tx_busy)
    );

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            hold_data <= 8'h00;
            pending   <= 1'b0;
        end else if (rx_valid) begin
            hold_data <= rx_data;
            pending   <= 1'b1;
        end else if (tx_start) begin
            pending   <= 1'b0;
        end
    end

    assign dbg_data  = hold_data;
    assign dbg_valid = rx_valid;
endmodule
