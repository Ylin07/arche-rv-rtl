<div align="center">

# Arche-RV-RTL

**A minimal, readable RV32I 5-stage pipelined CPU in SystemVerilog**

[![HDL](https://img.shields.io/badge/HDL-SystemVerilog-blue?style=flat-square)](makefile)
[![ISA](https://img.shields.io/badge/ISA-RV32I-2ea44f?style=flat-square)](#features)
[![Tests](https://img.shields.io/badge/rv32ui-41%2F41-2ea44f?style=flat-square)](#quick-start)
[![FPGA](https://img.shields.io/badge/FPGA-Zynq--7020-orange?style=flat-square)](#fpga-results)
[![Fmax](https://img.shields.io/badge/Fmax-100.9%20MHz-blue?style=flat-square)](#fpga-results)

</div>

---

## Highlights

- **5-Stage In-Order Pipeline**: `IF → ID → EX → MEM → WB` with full data forwarding (`MEM/WB → EX`, `WB → ID`), 1-cycle load-use stall, and branch/jump flush.
- **BRAM-Friendly Harvard Memory**: Separate 32 KiB synchronous-read `imem` and `dmem` banks with an external write-first bypass so Vivado infers native Xilinx `RAMB36E1` Block RAM.
- **Small & Readable**: ~485 lines of synthesizable SystemVerilog across 7 modules; zero Verilator `-Wall` warnings.
- **Verified**: Passes **41/41** official `riscv-tests` `rv32ui` suites (excluding self-modifying `fence_i` under the Harvard memory split).

## Features

| Category | Support |
| :--- | :--- |
| **ISA** | `RV32I` (37 base instructions + `EBREAK`) |
| **Pipeline** | `IF / ID / EX / MEM / WB` · forwarding · load-use stall · branch flush |
| **Memory** | Harvard 32 KiB `imem` + 32 KiB `dmem` · synchronous read · write-first bypass |
| **Target FPGA** | Alientek Navigator Zynq-7020 (`xc7z020clg400-2`) |
| **Companion** | [`arche-rv-iss`](https://github.com/Ylin07/arche-rv-iss) |
| **Architecture** | See [`docs/arch.md`](docs/arch.md) |

## FPGA Results

Implemented in **Vivado 2026.2** on **`xc7z020clg400-2`** (`fpga/synth_top.sv`, 100 MHz target clock, post-route):

| Metric | Used | Utilization |
| :--- | ---: | ---: |
| **Slice LUTs** | `1,708` | `3.21%` (of 53,200) |
| **LUT as Memory** | `0` | `0.00%` (of 17,400) |
| **Block RAM (`RAMB36`)** | `8` | `5.71%` (of 140) |
| **Slice Registers (FF)** | `1,434` | `1.35%` (of 106,400) |
| **Bonded IOB** | `3` | `2.40%` (of 125) |
| **WNS (@ 100 MHz)** | `+0.092 ns` | 0 failing endpoints |
| **Estimated $F_{\max}$** | `~100.9 MHz` | — |

## Quick Start

Requires `verilator`, `g++`, `make`, and `riscv64-linux-gnu-gcc` (`objcopy`). Formatting uses `verible-verilog-format` and `clang-format`.

```sh
make lint                 # Verilator -Wall static check
make unit MODULE=alu      # Run unit test (alu / regfile / decode / lsu)
make test                 # Build & run rv32ui regression (41 tests)
make format               # Format SystemVerilog and C++ sources
make format-check         # Verify formatting without modifying files
make clean                # Remove build/
```

## License

This project's own source code (`rtl/`, `sim/`, `fpga/`, `sw/test.mk`) is licensed under the [MIT License](LICENSE).

Third-party code included in `sw/riscv-tests/` remains under its respective upstream license:

- `sw/riscv-tests/`: BSD-3-Clause — see [`sw/riscv-tests/LICENSE`](sw/riscv-tests/LICENSE).
