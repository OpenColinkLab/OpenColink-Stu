`timescale 1ns / 1ps

module spi_master #(
    parameter integer CLK_FREQ  = 50_000_000,
    parameter integer SCLK_FREQ = 1_000_000,
    parameter integer CPOL      = 0,
    parameter integer CPHA      = 0
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire       start,
    input  wire [7:0] tx_data,
    input  wire       miso,
    output reg        mosi,
    output reg        sclk,
    output reg        cs_n,
    output reg  [7:0] rx_data,
    output wire       busy,
    output reg        done
);
    // SCLK toggles every HALF system clocks -> full SCLK period = 2*HALF clocks
    localparam integer HALF_RAW = CLK_FREQ / (2 * SCLK_FREQ);
    localparam integer HALF     = (HALF_RAW < 1) ? 1 : HALF_RAW;
    localparam [31:0]  HALF_M1  = HALF - 1;

    localparam [0:0] SCLK_IDLE   = (CPOL != 0) ? 1'b1 : 1'b0;
    localparam [0:0] SCLK_ACTIVE = (CPOL != 0) ? 1'b0 : 1'b1;

    localparam [2:0]
        S_IDLE  = 3'd0,
        S_SETUP = 3'd1,
        S_RUN   = 3'd2,
        S_HOLD  = 3'd3,
        S_DONE  = 3'd4;

    reg [2:0]  state;
    reg [31:0] cnt;
    reg [7:0]  tx_shift;
    reg [7:0]  rx_shift;
    reg [2:0]  bit_cnt;
    reg        phase;        // 0 = next edge is the leading edge

    assign busy = (state != S_IDLE);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state    <= S_IDLE;
            cnt      <= 32'd0;
            tx_shift <= 8'h00;
            rx_shift <= 8'h00;
            bit_cnt  <= 3'd0;
            phase    <= 1'b0;
            mosi     <= 1'b0;
            sclk     <= SCLK_IDLE;
            cs_n     <= 1'b1;
            rx_data  <= 8'h00;
            done     <= 1'b0;
        end else begin
            done <= 1'b0;

            case (state)
            S_IDLE: begin
                cs_n <= 1'b1;
                sclk <= SCLK_IDLE;
                if (start) begin
                    cs_n     <= 1'b0;
                    tx_shift <= tx_data;
                    rx_shift <= 8'h00;
                    bit_cnt  <= 3'd0;
                    phase    <= 1'b0;
                    cnt      <= 32'd0;
                    // CPHA=0: first bit is on the wire before the first clock edge
                    if (CPHA == 0)
                        mosi <= tx_data[7];
                    else
                        mosi <= 1'b0;
                    state    <= S_SETUP;
                end
            end

            S_SETUP: begin
                // CS setup time (and data setup time for CPHA=0)
                if (cnt == HALF_M1) begin
                    cnt   <= 32'd0;
                    state <= S_RUN;
                end else begin
                    cnt <= cnt + 1'b1;
                end
            end

            S_RUN: begin
                if (cnt == HALF_M1) begin
                    cnt <= 32'd0;
                    if (phase == 1'b0) begin
                        // leading edge
                        sclk <= SCLK_ACTIVE;
                        if (CPHA == 0) begin
                            rx_shift <= {rx_shift[6:0], miso};   // sample
                        end else begin
                            mosi     <= tx_shift[7];             // launch
                            tx_shift <= {tx_shift[6:0], 1'b0};
                        end
                        phase <= 1'b1;
                    end else begin
                        // trailing edge
                        sclk <= SCLK_IDLE;
                        if (CPHA == 0) begin
                            tx_shift <= {tx_shift[6:0], 1'b0};   // launch next bit
                            mosi     <= tx_shift[6];
                        end else begin
                            rx_shift <= {rx_shift[6:0], miso};   // sample
                        end
                        if (bit_cnt == 3'd7) begin
                            state <= S_HOLD;
                        end else begin
                            bit_cnt <= bit_cnt + 1'b1;
                            phase   <= 1'b0;
                        end
                    end
                end else begin
                    cnt <= cnt + 1'b1;
                end
            end

            S_HOLD: begin
                // CS hold time after the last SCLK edge
                if (cnt == HALF_M1) begin
                    cnt     <= 32'd0;
                    cs_n    <= 1'b1;
                    rx_data <= rx_shift;
                    state   <= S_DONE;
                end else begin
                    cnt <= cnt + 1'b1;
                end
            end

            S_DONE: begin
                done  <= 1'b1;
                state <= S_IDLE;
            end

            default: state <= S_IDLE;
            endcase
        end
    end
endmodule
