// ============================================================================
// tb_uart_rx.v — SELF-CHECKING testbench for uart_rx
//
// Reference model: an independent transmitter TASK wiggles the rx pin with
// correctly-timed 8N1 frames (black-box — never touches DUT internals).
// Checks: received byte, rx_valid pulse width (exactly 1 cycle),
// glitch rejection (short low pulse must NOT produce a frame),
// framing-error drop (bad stop bit must NOT assert rx_valid).
// Verdict via $fatal(1) on failure -> CI fails.
// ============================================================================
`timescale 1ns / 1ps
`default_nettype none

module tb_uart_rx;

    localparam integer CLK_FREQ_HZ  = 1_000_000;
    localparam integer BAUD_RATE    = 100_000;
    localparam integer CLKS_PER_BIT = CLK_FREQ_HZ / BAUD_RATE;   // = 10
    localparam integer CLK_PERIOD   = 1000;                      // ns
    localparam integer BIT_NS       = CLK_PERIOD * CLKS_PER_BIT;

    reg        clk = 1'b0;
    reg        rst_n;
    reg        rx;
    wire [7:0] rx_data;
    wire       rx_valid;

    integer errors  = 0;
    integer n_tests = 0;

    uart_rx #(
        .CLK_FREQ_HZ (CLK_FREQ_HZ),
        .BAUD_RATE   (BAUD_RATE)
    ) dut (
        .clk      (clk),
        .rst_n    (rst_n),
        .rx       (rx),
        .rx_data  (rx_data),
        .rx_valid (rx_valid)
    );

    always #(CLK_PERIOD/2) clk = ~clk;

    // ------------------------------------------- reference transmitter task
    task automatic uart_drive_byte(input [7:0] data, input bad_stop);
        integer i;
        begin
            rx = 1'b0;                       // start bit
            #(BIT_NS);
            for (i = 0; i < 8; i = i + 1) begin
                rx = data[i];                // LSB first
                #(BIT_NS);
            end
            rx = bad_stop ? 1'b0 : 1'b1;     // stop bit (or framing error)
            #(BIT_NS);
            rx = 1'b1;                       // back to idle
            #(BIT_NS);
        end
    endtask

    // ------------------------------------------------------- valid monitor
    integer valid_count = 0;
    reg [7:0] captured_byte = 8'h00;
    always @(posedge clk)
        if (rx_valid) begin
            valid_count   = valid_count + 1;
            captured_byte = rx_data;
        end

    task automatic send_and_check(input [7:0] data);
        begin
            n_tests     = n_tests + 1;
            valid_count = 0;
            uart_drive_byte(data, 1'b0);
            repeat (4) @(posedge clk);       // settle

            if (valid_count !== 1) begin
                $display("  [FAIL] byte 0x%02h: rx_valid pulsed %0d times (expected 1)", data, valid_count);
                errors = errors + 1;
            end else if (captured_byte !== data) begin
                $display("  [FAIL] sent 0x%02h, DUT captured 0x%02h", data, captured_byte);
                errors = errors + 1;
            end else
                $display("  [PASS] byte 0x%02h received, single valid pulse", data);
        end
    endtask

    // ---------------------------------------------------------- main test
    initial begin
        $dumpfile("tb_uart_rx.vcd");
        $dumpvars(0, tb_uart_rx);

        $display("=== uart_rx self-checking testbench ===");

        rst_n = 1'b0; rx = 1'b1;
        repeat (5) @(posedge clk);
        rst_n = 1'b1;
        repeat (4) @(posedge clk);

        // directed corners + walking bits
        send_and_check(8'h00);
        send_and_check(8'hFF);
        send_and_check(8'h55);
        send_and_check(8'hAA);
        send_and_check(8'h01);
        send_and_check(8'h80);

        // randomized
        begin : rand_blk
            integer k;
            for (k = 0; k < 10; k = k + 1)
                send_and_check($random & 8'hFF);
        end

        // --- glitch rejection: 2-clock low pulse must not start a frame ---
        n_tests = n_tests + 1;
        valid_count = 0;
        rx = 1'b0; #(CLK_PERIOD*2); rx = 1'b1;
        #(BIT_NS * 12);
        if (valid_count !== 0) begin
            $display("  [FAIL] glitch produced a frame (valid_count=%0d)", valid_count);
            errors = errors + 1;
        end else
            $display("  [PASS] short glitch correctly rejected");

        // --- framing error: bad stop bit must be silently dropped ---
        n_tests = n_tests + 1;
        valid_count = 0;
        uart_drive_byte(8'h3C, 1'b1);        // bad_stop = 1
        repeat (4) @(posedge clk);
        if (valid_count !== 0) begin
            $display("  [FAIL] framing error was accepted as valid frame");
            errors = errors + 1;
        end else
            $display("  [PASS] framing error correctly dropped");

        // ------------------------------------------------------- verdict
        $display("----------------------------------------");
        if (errors == 0) begin
            $display("TEST PASSED: %0d checks, 0 errors", n_tests);
            $finish(0);
        end else begin
            $display("TEST FAILED: %0d errors across %0d checks", errors, n_tests);
            $fatal(1);
        end
    end

    initial begin
        #80_000_000;
        $display("TEST FAILED: watchdog timeout — simulation hung");
        $fatal(1);
    end

endmodule

`default_nettype wire
