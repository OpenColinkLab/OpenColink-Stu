`timescale 1ns / 1ps

module spi_loopback_top #(
    parameter integer CLK_FREQ   = 50_000_000,
    parameter integer SCLK_FREQ  = 1_000_000,
    parameter integer CPOL       = 0,
    parameter integer CPHA       = 0,
    parameter integer GAP_CYCLES = 25_000_000   // idle time between rounds (0.5 s @50MHz)
)(
    input  wire clk,
    input  wire rst_n,
    input  wire miso,
    output wire mosi,
    output wire sclk,
    output wire cs_n,
    output reg  pass
);
    localparam [1:0]
        S_WAIT      = 2'd0,
        S_SEND      = 2'd1,
        S_WAIT_DONE = 2'd2;

    reg [1:0]  state;
    reg        start;
    reg [7:0]  tx_data;
    reg [1:0]  idx;
    reg        error;
    reg [31:0] gap_cnt;

    wire [7:0] rx_data;
    wire       done;
    wire       busy;

    function [7:0] test_byte;
        input [1:0] i;
        begin
            case (i)
                2'd0:    test_byte = 8'h55;
                2'd1:    test_byte = 8'hA5;
                2'd2:    test_byte = 8'h00;
                default: test_byte = 8'hFF;
            endcase
        end
    endfunction

    spi_master #(
        .CLK_FREQ (CLK_FREQ),
        .SCLK_FREQ(SCLK_FREQ),
        .CPOL     (CPOL),
        .CPHA     (CPHA)
    ) u_spi (
        .clk    (clk),
        .rst_n  (rst_n),
        .start  (start),
        .tx_data(tx_data),
        .miso   (miso),
        .mosi   (mosi),
        .sclk   (sclk),
        .cs_n   (cs_n),
        .rx_data(rx_data),
        .busy   (busy),
        .done   (done)
    );

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state   <= S_WAIT;
            start   <= 1'b0;
            tx_data <= 8'h00;
            idx     <= 2'd0;
            error   <= 1'b0;
            pass    <= 1'b0;
            gap_cnt <= 32'd0;
        end else begin
            start <= 1'b0;

            case (state)
            S_WAIT: begin
                if (gap_cnt >= GAP_CYCLES - 1) begin
                    gap_cnt <= 32'd0;
                    idx     <= 2'd0;
                    error   <= 1'b0;
                    state   <= S_SEND;
                end else begin
                    gap_cnt <= gap_cnt + 1'b1;
                end
            end

            S_SEND: begin
                tx_data <= test_byte(idx);
                start   <= 1'b1;
                state   <= S_WAIT_DONE;
            end

            S_WAIT_DONE: begin
                if (done) begin
                    if (rx_data != tx_data)
                        error <= 1'b1;

                    if (idx == 2'd3) begin
                        pass    <= (~error) && (rx_data == tx_data);
                        gap_cnt <= 32'd0;
                        state   <= S_WAIT;
                    end else begin
                        idx   <= idx + 1'b1;
                        state <= S_SEND;
                    end
                end
            end

            default: state <= S_WAIT;
            endcase
        end
    end
endmodule
