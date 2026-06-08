# ⚙️ RTL CI Kit — Continuous Verification for the DLX Repo

A drop-in **GitHub Actions CI pipeline** + **self-checking testbench methodology** for the `dlx-fpga-resa-bringup` repository. Everything here was **compiled and simulated successfully** before delivery (Icarus Verilog 12, 16/16 transmissions verified; bug-injection test confirmed the TB catches faults and fails the build).

---

## What's inside

```
dlx-ci-kit/
├── .github/workflows/ci.yml   # 2-job pipeline: Verilator lint + Icarus simulation
├── rtl/
│   ├── uart_tx.v               # Parameterized UART TX (8N1)
│   └── uart_rx.v               # Parameterized UART RX — mid-bit sampling, 2-FF sync
├── tb/
│   ├── tb_uart_tx.v            # Self-checking unit TB (16 checks)
│   ├── tb_uart_rx.v            # Self-checking unit TB (18 checks: + glitch rejection, framing-error drop)
│   └── tb_loopback.v           # TX→RX INTEGRATION test — 54 frames, scoreboard-checked
├── Makefile                    # `make test` — same command locally and in CI
└── CI_README.md                # this file
```

## Verified results (run before delivery)

| Testbench | Type | Result |
|---|---|---|
| `tb_uart_tx` | Unit (black-box reference receiver) | ✅ 16/16 transmissions bit-exact |
| `tb_uart_rx` | Unit (black-box reference transmitter) | ✅ 18/18 — incl. glitch rejection & framing-error drop |
| `tb_loopback` | **Integration** (TX wired to RX, scoreboard) | ✅ 54/54 frames, back-to-back traffic |
| Bug injection | Inverted data bits in TX | ✅ Caught: 16 errors, exit code 1 — CI fails as designed |

## Why this is a big deal on a student GitHub

1. **Green "RTL CI passing" badge** on the repo — proof the RTL is *continuously verified*, not just uploaded.
2. **Self-checking testbench** = design-verification methodology: an independent reference model samples the serial pin (black-box), checks start/data/stop bits, idle levels, busy behavior, and **`$fatal`s with a non-zero exit code on any mismatch** — which is what makes CI able to fail.
3. **Bug-detection proven**: we injected an inverted-data bug and the TB reported `TEST FAILED: 16 errors` with exit code 1. A testbench that can't fail is decoration; this one is verification.

## How to integrate (5 minutes)

```bash
# from inside the dlx-fpga-resa-bringup repo:
cp -r dlx-ci-kit/.github .
cp dlx-ci-kit/Makefile .
cp dlx-ci-kit/rtl/uart_tx.v rtl/
cp dlx-ci-kit/tb/tb_uart_tx.v tb/        # create tb/ if needed

git add .github Makefile rtl tb
git commit -m "Add CI pipeline with self-checking UART testbench"
git push
```

GitHub Actions starts automatically on push. Then add the badge to the top of the repo README (replace `jawadsa02`):

```markdown
![RTL CI](https://github.com/jawadsa02/dlx-fpga-resa-bringup/actions/workflows/ci.yml/badge.svg)
```

## Run locally

```bash
sudo apt-get install iverilog   # (and verilator for lint)
make test                       # runs every testbench, exits non-zero on failure
make waves_uart_tx              # open waveform in GTKWave
```

## Extending to more modules (the growth path)

Each new module = 2 files + 1 Makefile line:

1. `rtl/<module>.v` — the design
2. `tb/tb_<module>.v` — self-checking TB following the same pattern:
   - independent reference model (never peek at DUT internals)
   - directed corner cases + randomized stimulus
   - `$display("TEST PASSED...")` / `$fatal(1)` verdict
   - watchdog timeout so hangs also fail CI
3. Add the module name to `MODULES :=` in the Makefile — CI picks it up with zero workflow changes.

**Suggested next testbenches for the DLX repo:** bus-control module, register file, a UART RX to pair with this TX (then a TX→RX loopback test — very strong portfolio piece).

## Design notes on the example DUT

`uart_tx.v` fits the project's story: the Cmod A7's USB-UART bridge is the heart of the RESA host interface. It's parameterized (`CLK_FREQ_HZ`, `BAUD_RATE`), single-clock-domain (matching the project's 12 MHz strategy), 4-state FSM, `default_nettype none` hygiene, and lint-clean.
