// Formal wrapper: instantiate uart_tx with a tiny CLKS_PER_BIT so a whole
// frame fits inside the BMC bound (functionality is ratio-independent).
`default_nettype none
module uart_tx_wrapper (input wire clk);
    reg rst_n = 1'b0;
    always @(posedge clk) rst_n <= 1'b1;

    (* anyseq *) wire       tx_start;
    (* anyseq *) wire [7:0] tx_data;
    wire tx, tx_busy;

    uart_tx #(.CLK_FREQ_HZ(2), .BAUD_RATE(1)) dut (   // CLKS_PER_BIT = 2
        .clk(clk), .rst_n(rst_n),
        .tx_start(tx_start), .tx_data(tx_data),
        .tx(tx), .tx_busy(tx_busy)
    );
endmodule
`default_nettype wire
