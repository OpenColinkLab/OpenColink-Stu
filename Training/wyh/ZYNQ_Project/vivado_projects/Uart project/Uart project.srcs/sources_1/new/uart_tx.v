`timescale 1ns / 1ps

module uart_tx #(
    parameter integer CLK_FREQ = 50_000_000,
    parameter integer BAUD     = 115200
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire       start,
    input  wire [7:0] data,
    output reg        txd,
    output wire       busy
);
    localparam integer DIV    = CLK_FREQ / BAUD;   // clocks per bit
    localparam [15:0]  DIV_M1 = DIV - 1;

    reg        active;
    reg [15:0] cnt;
    reg [9:0]  shreg;        // {stop, data[7:0], start}
    reg [3:0]  bits_left;

    assign busy = active;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            active    <= 1'b0;
            txd       <= 1'b1;
            cnt       <= 16'd0;
            shreg     <= 10'h3FF;
            bits_left <= 4'd0;
        end else if (!active) begin
            txd <= 1'b1;
            if (start) begin
                active    <= 1'b1;
                shreg     <= {1'b1, data, 1'b0};
                txd       <= 1'b0;            // start bit
                bits_left <= 4'd10;
                cnt       <= 16'd0;
            end
        end else if (cnt == DIV_M1) begin
            cnt <= 16'd0;
            if (bits_left == 4'd1) begin
                active <= 1'b0;               // stop bit finished
                txd    <= 1'b1;
            end else begin
                txd       <= shreg[1];
                shreg     <= {1'b0, shreg[9:1]};
                bits_left <= bits_left - 1'b1;
            end
        end else begin
            cnt <= cnt + 1'b1;
        end
    end
endmodule
