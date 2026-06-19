<div align="center">

# DLX Processor on FPGA — Migration & Bring-up

Moving the Computer Structure Lab's DLX flow from Spartan-6 / ISE to the Digilent Cmod A7 (Artix-7), and getting it running on real hardware.

![Verilog](https://img.shields.io/badge/HDL-Verilog-1ABC9C?style=flat-square)
![Vivado](https://img.shields.io/badge/Vivado-2024.2-E74C3C?style=flat-square)
![FPGA](https://img.shields.io/badge/Artix--7-Cmod%20A7-9B59B6?style=flat-square)
![Labs](https://img.shields.io/badge/ACSL%20Labs%201--7-PASS-2ECC71?style=flat-square)
![RTL CI](https://github.com/jawadsa02/dlx-fpga-resa-bringup/actions/workflows/ci.yml/badge.svg)

*Tel Aviv University · Project 24-1-1-3087 · Advisor: Moris Ender*  
*Team: Jawad Saied Ahmed, Anas Azem*

</div>

---

## Background

The lab's DLX setup targeted **Spartan-6** and **Xilinx ISE 14.x**. Our team retargeted it to the **Cmod A7** (Artix-7, USB-UART, 512 KB SRAM) and **Vivado 2024.2**.

My main contributions were the **I/O logic and bus control** in Verilog, the **RESA host interface** over USB-UART, and leading bring-up/debug until ACSL Labs 1–7 passed on hardware.

## System overview

```mermaid
flowchart LR
    subgraph PC["Host PC"]
        RESA[RESA + HW interface]
        CLI[CLI tools — mem R/W, RESET, STEP]
    end
    subgraph BOARD["Cmod A7"]
        UART[USB-UART]
        subgraph FPGA["Artix-7 @ 12 MHz"]
            IO[I/O & bus control]
            DLX[DLX core]
            MEM[Memory IF]
        end
        SRAM[(512 KB SRAM)]
    end
    RESA & CLI <--> UART <--> IO <--> DLX <--> MEM <--> SRAM
```

Everything runs in a **single 12 MHz clock domain** — deliberate choice for a clean first bring-up without CDC headaches.

## Visual walkthrough

<table>
<tr>
<td width="50%" align="center">
<img src="docs/images/dlx_block_diagram.png" alt="DLX block diagram" width="100%"/><br/>
<sub>DLX processor block diagram</sub>
</td>
<td width="50%" align="center">
<img src="docs/images/cmod_a7_board_annotated.png" alt="Cmod A7 board" width="100%"/><br/>
<sub>Cmod A7 — Artix-7, USB-UART, SRAM (Digilent manual)</sub>
</td>
</tr>
<tr>
<td align="center">
<img src="docs/images/resa_software_gui.png" alt="RESA GUI" width="100%"/><br/>
<sub>RESA host — memory read/write over USB-UART</sub>
</td>
<td align="center">
<img src="docs/images/bus_timing_diagram.png" alt="Bus timing" width="100%"/><br/>
<sub>Bus timing diagram</sub>
</td>
</tr>
</table>

Full poster: [`docs/project-poster.pdf`](docs/project-poster.pdf)

## What I worked on

| Area | Detail |
|---|---|
| RTL | I/O datapath and bus arbitration in Verilog |
| Bring-up | Platform migration, HW–SW integration debug on silicon |
| Host software | RESA Hardware Interface module + standalone CLI apps |
| Toolchain | ISE 14.x → Vivado 2024.2, Artix-7 retarget |
| Validation | ACSL Labs 1–7 on real hardware |

## RTL verification (in this repo)

The UART blocks from this project are reused in the [buffered UART subsystem](https://github.com/jawadsa02/uart-buffered-subsystem). Here they are verified standalone. For a browser-based walkthrough of golden-model scoreboarding and fault injection, see [ai-verification-copilot](https://github.com/jawadsa02/ai-verification-copilot).

```mermaid
flowchart LR
    L[Verilator lint] --> S[Icarus sim] --> Y[Yosys synth] --> F[SymbiYosys formal]
```

| Testbench | Checks |
|---|---|
| `tb_uart_tx` | 16 transmissions — corners, walking bits, random |
| `tb_uart_rx` | 18 checks — glitch rejection, framing-error drop |
| `tb_loopback` | 54 back-to-back frames, scoreboard, bit-exact |

<p align="center">
  <img src="docs/images/loopback_waveform.png" alt="UART loopback waveform" width="85%"/>
</p>

<p align="center"><em>Loopback sim: back-to-back frames on the serial line, each byte recovered bit-exact at `rx_valid`.</em></p>

```bash
make test    # same suite CI runs — exits non-zero on failure
```

## Layout

```
.
├── rtl/            # DLX core, I/O logic, bus control, UART TX/RX
├── tb/             # Unit + loopback testbenches
├── sw/             # RESA interface + CLI host apps
├── constraints/    # Cmod A7 XDC (pins, 12 MHz clock)
├── docs/           # Poster, diagrams, waveforms
└── Makefile · .github/workflows/ci.yml
```

## References

- [Digilent Cmod A7 Reference Manual](https://digilent.com/reference/programmable-logic/cmod-a7/reference-manual)
- Guy Even, Marko Markov & Moti Medina — *Implementing a DLX Processor on an FPGA* (TAU Computer Structure Lab)

---

<div align="center">

[Portfolio](https://jawad-saied-ahmed.netlify.app) · [LinkedIn](https://linkedin.com/in/jawadsaidahmed) · [GitHub](https://github.com/jawadsa02)

</div>
