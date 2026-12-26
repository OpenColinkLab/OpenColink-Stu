`timescale 1ns / 1ps
// Self-checking testbench for uart_echo_top.
// Small clock/baud numbers keep the simulation short.
module tb_uart_echo;
    localparam integer CLK_FREQ = 1_000_000;
    localparam integer BAUD     = 100_000;
    localparam integer BIT_NS   = 1_000_000_000 / BAUD;   // 10000 ns

    reg clk   = 1'b0;
    reg rst_n = 1'b0;
    reg rxd   = 1'b1;
    wire txd;
    wire [7:0] dbg_data;
    wire dbg_valid;

    always #500 clk = ~clk;   // 1 MHz

    uart_echo_top #(
        .CLK_FREQ(CLK_FREQ), .BAUD(BAUD)
    ) dut (
        .clk(clk), .rst_n(rst_n), .rxd(rxd), .txd(txd),
        .dbg_data(dbg_data), .dbg_valid(dbg_valid)
    );

    // Emulate a UART transmitter talking to DUT.rxd
    task send_byte;
        input [7:0] b;
        integer i;
        begin
            rxd = 1'b0;
            #(BIT_NS);
            for (i = 0; i < 8; i = i + 1) begin
                rxd = b[i];
                #(BIT_NS);
            end
            rxd = 1'b1;
            #(BIT_NS);
        end
    endtask

    // Decode DUT.txd
    task recv_byte;
        output [7:0] b;
        integer i;
        begin
            @(negedge txd);
            #(BIT_NS / 2);
            if (txd !== 1'b0) $display("ERROR: start bit not low");
            for (i = 0; i < 8; i = i + 1) begin
                #(BIT_NS);
                b[i] = txd;
            end
            #(BIT_NS);
            if (txd !== 1'b1) $display("ERROR: stop bit not high");
        end
    endtask

    integer errors = 0;

    task send_and_check;
        input [7:0] val;
        reg   [7:0] got;
        begin
            fork
                send_byte(val);
                recv_byte(got);
            join
            if (got !== val) begin
                $display("MISMATCH: sent 0x%02x, got 0x%02x", val, got);
                errors = errors + 1;
            end else begin
                $display("OK: echoed 0x%02x", got);
            end
            #(BIT_NS);   // inter-byte gap
        end
    endtask

    initial begin
        repeat (20) @(posedge clk);
        rst_n = 1'b1;
        repeat (20) @(posedge clk);
        $display("UART echo test: CLK_FREQ=%0d BAUD=%0d", CLK_FREQ, BAUD);

        send_and_check(8'h55);
        send_and_check(8'hA5);
        send_and_check(8'h00);
        send_and_check(8'hFF);

        if (errors == 0)
            $display("TEST PASSED");
        else
            $display("TEST FAILED (%0d errors)", errors);
        $finish;
    end

    initial begin
        #20_000_000;   // 20 ms timeout
        $display("TEST TIMEOUT");
        $finish;
    end
endmodule
