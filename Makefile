# =============================================================================
# RTL simulation Makefile — Icarus Verilog
#
#   make test          run ALL self-checking testbenches (what CI runs)
#   make test_uart_tx  run a single testbench
#   make waves_<tb>    open waveform in GTKWave (local use)
#   make clean
#
# Adding a new testbench:
#   1. put the design in rtl/, the self-checking TB in tb/tb_<name>.v
#   2. add <name> to TESTS below — CI picks it up automatically
# =============================================================================

IVERILOG := iverilog -g2012 -Wall
VVP      := vvp

TESTS    := uart_tx uart_rx loopback

.PHONY: test clean synth formal

test: $(addprefix test_,$(TESTS))
	@echo ""
	@echo "ALL TESTBENCHES PASSED ✔"

test_%: tb/tb_%.v $(wildcard rtl/*.v)
	@echo ""
	@echo "=== Running tb_$* ==="
	$(IVERILOG) -o sim_$* tb/tb_$*.v rtl/*.v
	$(VVP) sim_$*

waves_%: test_%
	gtkwave tb_$*.vcd &

clean:
	rm -f sim_* *.vcd

synth:
	yosys -p "read_verilog rtl/uart_tx.v; synth -top uart_tx; stat" | tee /tmp/s1.log
	yosys -p "read_verilog rtl/uart_rx.v; synth -top uart_rx; stat" | tee /tmp/s2.log
	grep -q "Number of cells" /tmp/s1.log && grep -q "Number of cells" /tmp/s2.log

formal:
	$(or $(SBY),sby) -f formal/uart_tx.sby
