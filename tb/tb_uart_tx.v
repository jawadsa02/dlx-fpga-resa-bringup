// ============================================================================
// tb_uart_tx.v — SELF-CHECKING testbench for uart_tx
//
// DV-style methodology:
//   * Reference model: an independent "UART receiver" task samples the tx
//     line at mid-bit and reconstructs the byte — it does NOT peek at DUT
//     internals, only the serial pin (black-box verification).
//   * Checks: start bit, all 8 data bits, stop bit, idle level, tx_busy
//     behavior, and back-to-back transmissions.
//   * Verdict: prints "TEST PASSED"/"TEST FAILED" and returns a non-zero
//     exit code on failure so CI (GitHub Actions) fails the build.
// ============================================================================
`timescale 1ns / 1ps
`default_nettype none

module tb_uart_tx;

    // Small ratio keeps simulation fast; functionality is ratio-independent.
    localparam integer CLK_FREQ_HZ  = 1_000_000;
    localparam integer BAUD_RATE    = 100_000;
    localparam integer CLKS_PER_BIT = CLK_FREQ_HZ / BAUD_RATE;  // = 10
    localparam integer CLK_PERIOD   = 1000;                     // 1 MHz -> 1000 ns

    reg        clk = 1'b0;
    reg        rst_n;
    reg        tx_start;
    reg  [7:0] tx_data;
    wire       tx;
    wire       tx_busy;

    integer errors = 0;
    integer n_tests = 0;

    // ------------------------------------------------------------------ DUT
    uart_tx #(
        .CLK_FREQ_HZ (CLK_FREQ_HZ),
        .BAUD_RATE   (BAUD_RATE)
    ) dut (
        .clk      (clk),
        .rst_n    (rst_n),
        .tx_start (tx_start),
        .tx_data  (tx_data),
        .tx       (tx),
        .tx_busy  (tx_busy)
    );

    always #(CLK_PERIOD/2) clk = ~clk;

    // ------------------------------------------------- reference receiver
    // Samples the serial line like a real UART RX would: waits for the
    // falling edge (start bit), then samples each bit at its midpoint.
    task automatic uart_receive_byte(output [7:0] rx_byte);
        integer i;
        begin
            @(negedge tx);                          // start-bit edge
            #(CLK_PERIOD * CLKS_PER_BIT / 2);       // middle of start bit
            if (tx !== 1'b0) begin
                $display("  [FAIL] start bit not low at midpoint");
                errors = errors + 1;
            end
            for (i = 0; i < 8; i = i + 1) begin
                #(CLK_PERIOD * CLKS_PER_BIT);       // middle of data bit i
                rx_byte[i] = tx;                    // LSB first
            end
            #(CLK_PERIOD * CLKS_PER_BIT);           // middle of stop bit
            if (tx !== 1'b1) begin
                $display("  [FAIL] stop bit not high at midpoint");
                errors = errors + 1;
            end
        end
    endtask

    // -------------------------------------------------------- test driver
    task automatic send_and_check(input [7:0] data);
        reg [7:0] received;
        begin
            n_tests = n_tests + 1;
            @(posedge clk);
            tx_data  <= data;
            tx_start <= 1'b1;
            @(posedge clk);
            tx_start <= 1'b0;

            fork
                uart_receive_byte(received);
            join

            // wait for DUT to release busy
            wait (tx_busy == 1'b0);
            @(posedge clk);

            if (received !== data) begin
                $display("  [FAIL] sent 0x%02h, received 0x%02h", data, received);
                errors = errors + 1;
            end else begin
                $display("  [PASS] byte 0x%02h transmitted correctly", data);
            end

            if (tx !== 1'b1) begin
                $display("  [FAIL] line not idle-high after frame");
                errors = errors + 1;
            end
        end
    endtask

    // ---------------------------------------------------------- main test
    initial begin
        $dumpfile("tb_uart_tx.vcd");
        $dumpvars(0, tb_uart_tx);

        $display("=== uart_tx self-checking testbench ===");

        // reset
        rst_n    = 1'b0;
        tx_start = 1'b0;
        tx_data  = 8'h00;
        repeat (5) @(posedge clk);
        rst_n = 1'b1;
        repeat (2) @(posedge clk);

        // check idle conditions after reset
        if (tx !== 1'b1) begin
            $display("  [FAIL] tx not idle-high after reset");
            errors = errors + 1;
        end
        if (tx_busy !== 1'b0) begin
            $display("  [FAIL] tx_busy asserted while idle");
            errors = errors + 1;
        end

        // directed patterns: corners + walking bits
        send_and_check(8'h00);
        send_and_check(8'hFF);
        send_and_check(8'h55);
        send_and_check(8'hAA);
        send_and_check(8'h01);
        send_and_check(8'h80);

        // back-to-back random bytes
        begin : random_block
            integer k;
            for (k = 0; k < 10; k = k + 1)
                send_and_check($random & 8'hFF);
        end

        // ------------------------------------------------------- verdict
        $display("----------------------------------------");
        if (errors == 0) begin
            $display("TEST PASSED: %0d transmissions verified, 0 errors", n_tests);
            $finish(0);
        end else begin
            $display("TEST FAILED: %0d errors across %0d transmissions", errors, n_tests);
            $fatal(1);   // non-zero exit code -> CI job fails
        end
    end

    // watchdog: kill a hung simulation (also fails CI)
    initial begin
        #50_000_000;
        $display("TEST FAILED: watchdog timeout — simulation hung");
        $fatal(1);
    end

endmodule

`default_nettype wire
