// ============================================================================
// tb_loopback.v — TX→RX LOOPBACK integration test
//
// The serial output of uart_tx is wired directly into uart_rx.
// Every byte pushed into the transmitter must emerge from the receiver
// bit-exact, with exactly one rx_valid pulse per frame — including under
// back-to-back (saturated-line) traffic.
//
// This is an INTEGRATION test: it verifies the two independently-verified
// modules agree on the protocol (bit order, timing, framing) — the class
// of bug unit tests cannot catch.
// ============================================================================
`timescale 1ns / 1ps
`default_nettype none

module tb_loopback;

    localparam integer CLK_FREQ_HZ = 1_000_000;
    localparam integer BAUD_RATE   = 100_000;
    localparam integer CLK_PERIOD  = 1000;
    localparam integer N_RANDOM    = 50;

    reg        clk = 1'b0;
    reg        rst_n;
    reg        tx_start;
    reg  [7:0] tx_data;
    wire       serial;             // the loopback wire
    wire       tx_busy;
    wire [7:0] rx_data;
    wire       rx_valid;

    integer errors = 0;
    integer sent_count = 0, recv_count = 0;

    // scoreboard FIFO of expected bytes
    reg [7:0] expected [0:255];
    integer   wr_ptr = 0, rd_ptr = 0;

    uart_tx #(.CLK_FREQ_HZ(CLK_FREQ_HZ), .BAUD_RATE(BAUD_RATE)) u_tx (
        .clk(clk), .rst_n(rst_n),
        .tx_start(tx_start), .tx_data(tx_data),
        .tx(serial), .tx_busy(tx_busy)
    );

    uart_rx #(.CLK_FREQ_HZ(CLK_FREQ_HZ), .BAUD_RATE(BAUD_RATE)) u_rx (
        .clk(clk), .rst_n(rst_n),
        .rx(serial),
        .rx_data(rx_data), .rx_valid(rx_valid)
    );

    always #(CLK_PERIOD/2) clk = ~clk;

    // ------------------------------------------------ scoreboard checker
    always @(posedge clk)
        if (rx_valid) begin
            recv_count = recv_count + 1;
            if (rd_ptr >= wr_ptr) begin
                $display("  [FAIL] rx_valid with empty scoreboard (spurious frame)");
                errors = errors + 1;
            end else begin
                if (rx_data !== expected[rd_ptr]) begin
                    $display("  [FAIL] frame %0d: expected 0x%02h, got 0x%02h",
                             rd_ptr, expected[rd_ptr], rx_data);
                    errors = errors + 1;
                end
                rd_ptr = rd_ptr + 1;
            end
        end

    // ---------------------------------------------------------- sender
    task automatic send_byte(input [7:0] data);
        begin
            wait (!tx_busy);
            @(posedge clk);
            expected[wr_ptr] = data;
            wr_ptr   = wr_ptr + 1;
            tx_data  <= data;
            tx_start <= 1'b1;
            @(posedge clk);
            tx_start <= 1'b0;
            sent_count = sent_count + 1;
            @(posedge clk);
        end
    endtask

    // ---------------------------------------------------------- main
    initial begin
        $dumpfile("tb_loopback.vcd");
        $dumpvars(0, tb_loopback);

        $display("=== TX -> RX loopback integration test ===");

        rst_n = 1'b0; tx_start = 1'b0; tx_data = 8'h00;
        repeat (5) @(posedge clk);
        rst_n = 1'b1;
        repeat (4) @(posedge clk);

        // corners, back-to-back (saturated line)
        send_byte(8'h00);
        send_byte(8'hFF);
        send_byte(8'h55);
        send_byte(8'hAA);

        // sustained random traffic, back-to-back
        begin : traffic
            integer k;
            for (k = 0; k < N_RANDOM; k = k + 1)
                send_byte($random & 8'hFF);
        end

        // drain: wait for the last frame to land
        wait (!tx_busy);
        #(CLK_PERIOD * 30);

        // ------------------------------------------------------ verdict
        $display("----------------------------------------");
        $display("sent: %0d frames, received: %0d frames", sent_count, recv_count);
        if (recv_count !== sent_count) begin
            $display("  [FAIL] frame count mismatch");
            errors = errors + 1;
        end
        if (errors == 0) begin
            $display("TEST PASSED: %0d frames looped back bit-exact, 0 errors", sent_count);
            $finish(0);
        end else begin
            $display("TEST FAILED: %0d errors", errors);
            $fatal(1);
        end
    end

    initial begin
        #200_000_000;
        $display("TEST FAILED: watchdog timeout — simulation hung");
        $fatal(1);
    end

endmodule

`default_nettype wire
