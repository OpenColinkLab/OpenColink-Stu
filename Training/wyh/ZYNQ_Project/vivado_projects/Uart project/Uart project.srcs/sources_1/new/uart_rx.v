`timescale 1ns / 1ps

module uart_rx #(
    parameter integer CLK_FREQ = 50_000_000,
    parameter integer BAUD     = 115200
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire       rxd,
    output reg  [7:0] data,
    output reg        data_valid,
    output reg        frame_err
);
    localparam integer DIV  = CLK_FREQ / BAUD;
    localparam integer HALF = DIV / 2;

    // 2-flop synchronizer + 1 delayed copy for falling-edge detection
    reg rxd_s0, rxd_s1, rxd_d;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rxd_s0 <= 1'b1;
            rxd_s1 <= 1'b1;
            rxd_d  <= 1'b1;
        end else begin
            rxd_s0 <= rxd;
            rxd_s1 <= rxd_s0;
            rxd_d  <= rxd_s1;
        end
    end
    wire start_edge = rxd_d & ~rxd_s1;

    localparam [1:0] S_IDLE  = 2'd0,
                     S_START = 2'd1,
                     S_DATA  = 2'd2,
                     S_STOP  = 2'd3;

    reg [1:0]  state;
    reg [15:0] cnt;
    reg [3:0]  bit_idx;
    reg [7:0]  shreg;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state      <= S_IDLE;
            cnt        <= 16'd0;
            bit_idx    <= 4'd0;
            shreg      <= 8'h00;
            data       <= 8'h00;
            data_valid <= 1'b0;
            frame_err  <= 1'b0;
        end else begin
            data_valid <= 1'b0;

            case (state)
            S_IDLE: begin
                if (start_edge) begin
                    state <= S_START;
                    cnt   <= 16'd0;
                end
            end

            S_START: begin
                if (cnt == HALF - 1) begin
                    cnt <= 16'd0;
                    if (rxd_s1 == 1'b0) begin      // still low at middle of start bit
                        state   <= S_DATA;
                        bit_idx <= 4'd0;
                    end else begin
                        state <= S_IDLE;           // glitch, not a start bit
                    end
                end else begin
                    cnt <= cnt + 1'b1;
                end
            end

            S_DATA: begin
                if (cnt == DIV - 1) begin
                    cnt   <= 16'd0;
                    shreg <= {rxd_s1, shreg[7:1]}; // LSB first
                    if (bit_idx == 4'd7) begin
                        state <= S_STOP;
                    end
                    bit_idx <= bit_idx + 1'b1;
                end else begin
                    cnt <= cnt + 1'b1;
                end
            end

            S_STOP: begin
                if (cnt == DIV - 1) begin
                    cnt        <= 16'd0;
                    state      <= S_IDLE;
                    data       <= shreg;
                    data_valid <= 1'b1;
                    frame_err  <= ~rxd_s1;         // stop bit must be high
                end else begin
                    cnt <= cnt + 1'b1;
                end
            end

            default: state <= S_IDLE;
            endcase
        end
    end
endmodule
