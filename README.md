<div align="center">

# DLX Microprocessor on FPGA — RTL Design & Bring-up

**Migrating and bringing up a simplified DLX processor on the Digilent Cmod A7 (Artix-7), with a full upgrade of the RESA host software stack**

![Verilog](https://img.shields.io/badge/HDL-Verilog%20%2F%20VHDL-1ABC9C?style=flat-square)
![Vivado](https://img.shields.io/badge/Toolchain-AMD%20Vivado%202024.2-E74C3C?style=flat-square)
![FPGA](https://img.shields.io/badge/Target-Artix--7%20(Cmod%20A7)-9B59B6?style=flat-square)
![Status](https://img.shields.io/badge/Validation-ACSL%20Labs%201--7%20PASS-2ECC71?style=flat-square)
![RTL CI](https://github.com/jawadsa02/dlx-fpga-resa-bringup/actions/workflows/ci.yml/badge.svg)

*Tel Aviv University · Project 24-1-1-3087 · Advisor: Moris Ender*
*Team: Jawad Saied Ahmed, Anas Azem*

</div>

---

## 📌 Overview

The Computer Structure Lab's DLX processor flow was built around the legacy **Spartan-6 / Xilinx ISE 14.x** toolchain. This project performed a **complete platform migration and bring-up** onto the modern **Digilent Cmod A7** board (Artix-7 15T/35T, USB-UART bridge, 512 KB on-board SRAM), including:

1. **Toolchain migration** — Xilinx ISE 14.x → **AMD Vivado 2024.2**, retargeting all RTL for Artix-7.
2. **RESA Hardware Interface module** — new USB-UART communication layer between the host PC and the FPGA.
3. **Standalone host applications** (MS-DOS-style CLI) to send instructions, read/write FPGA memory, and drive control signals (`RESET`, `IN_INIT`, `STEP_EN`).
4. **I/O logic & bus control in Verilog** — my core RTL contribution: designing the processor's I/O datapath and bus arbitration.
5. **End-to-end validation** — full system verified by running **ACSL Labs 1–7** on real hardware.

## 🏗️ System Architecture

```mermaid
flowchart LR
    subgraph PC["Host PC"]
        RESA["RESA Software<br/>+ Hardware Interface module"]
        CLI["Standalone CLI apps<br/>(memory R/W, RESET, STEP_EN)"]
    end

    subgraph BOARD["Digilent Cmod A7"]
        UART["USB–UART<br/>Bridge"]
        subgraph FPGA["Artix-7 FPGA (12 MHz single clock domain)"]
            IO["I/O Logic &<br/>Bus Control (Verilog)"]
            DLX["DLX Core"]
            MEMIF["Memory<br/>Interface"]
        end
        SRAM["512 KB SRAM"]
        BTN["BTN0 → RESET<br/>BTN1 → STEP_EN"]
    end

    RESA <--> UART
    CLI <--> UART
    UART <--> IO
    IO <--> DLX
    DLX <--> MEMIF
    MEMIF <--> SRAM
    BTN --> DLX
```

**Clocking:** all RTL blocks (DLX core, memory interface, UART bridge) are synthesized into a **single 12 MHz clock domain** driven by the board oscillator — eliminating CDC complexity for a deterministic bring-up.

## 📷 Hardware & Block Diagram

| | |
|---|---|
| ![DLX block diagram](docs/images/dlx_block_diagram.png) | ![Cmod A7](docs/images/cmod_a7_board_annotated.png) |
| *DLX processor block diagram* | *Digilent Cmod A7 — Artix-7 35T, USB-UART, 512 KB SRAM (image: Digilent reference manual)* |
| ![RESA GUI](docs/images/resa_software_gui.png) | ![Bus timing](docs/images/bus_timing_diagram.png) |
| *RESA host software — memory R/W over USB-UART* | *Bus timing diagram* |

Full project poster: [`docs/project-poster.pdf`](docs/project-poster.pdf)

## 🧠 My Contributions

| Area | Work |
|---|---|
| **RTL Design** | Designed and implemented the processor's **I/O logic and bus control** in Verilog |
| **Bring-up** | Led bring-up on the new FPGA platform; debug of HW–SW integration on real silicon |
| **SW Stack** | Drove the **RESA upgrade** — Hardware Interface module for USB host↔FPGA communication |
| **Migration** | Ported the Spartan-6 / ISE project to **Vivado 2024.2** / Artix-7 |
| **Verification** | End-to-end functional validation via **ACSL Labs 1–7** |

## ✅ Continuous Verification (CI)

Every push runs a 4-stage pipeline: **Verilator lint** (zero warnings) → **Icarus simulation** of self-checking testbenches → **Yosys synthesis gate** (proves the RTL synthesizes; uart_tx 129 cells, uart_rx 303 cells) → **formal verification** (SymbiYosys + z3: FSM legality, busy/idle invariants and line-idle properties of `uart_tx` are *proven*, not just simulated — plus a cover proof that a complete frame is transmittable).

| Testbench | Type | Coverage |
|---|---|---|
| `tb_uart_tx` | Unit | 16 transmissions — corners, walking bits, random; black-box reference receiver |
| `tb_uart_rx` | Unit | 18 checks — incl. **glitch rejection** and **framing-error drop** |
| `tb_loopback` | **Integration** | 54 back-to-back frames TX→RX, scoreboard-checked, bit-exact |

![Loopback waveform](docs/images/loopback_waveform.png)
*Actual simulation output: `tx_start` pulses, the serial line carrying 0x00 / 0xFF / 0x55 / 0xAA frames back-to-back, and `rx_valid` asserting as each byte is recovered bit-exact.*

Run locally: `make test` (exits non-zero on any failure — same command CI runs).

## 📁 Repository Structure

```
.
├── rtl/            # Verilog sources — DLX core, I/O logic, bus control, UART TX/RX
├── tb/             # Self-checking testbenches (unit + loopback integration)
├── sw/             # RESA Hardware Interface module + standalone CLI apps
├── constraints/    # XDC constraints for Cmod A7 (pins, 12 MHz clock)
├── docs/           # Project poster (PDF), board & GUI images, bring-up notes
├── .github/        # CI workflow — lint + simulation on every push
├── Makefile        # make test — run the full verification suite
└── README.md
```

## 🔬 Skills Demonstrated

`RTL Design` · `FPGA Bring-up` · `HW–SW Co-design` · `Bus Architecture` · `UART Protocol` · `Toolchain Migration` · `Design Verification` · `Debug on Real Hardware`

## 📚 References

- [Digilent Cmod A7 Reference Manual](https://digilent.com/reference/programmable-logic/cmod-a7/reference-manual)
- Guy Even, Marko Markov & Moti Medina — *Implementing a DLX Processor on an FPGA* (Computer Structure Lab Notes, TAU)

---

<div align="center">

**Jawad Saied Ahmed** · [Portfolio](https://jawad-saied-ahmed.netlify.app) · [LinkedIn](https://linkedin.com/in/jawadsaidahmed)

</div>
