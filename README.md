# Pipelined SIMD Multimedia Processor (RTL, VHDL)
**Pipelined multimedia processor core implemented in VHDL, featuring a SIMD-style register file, reduced multimedia/MMU instruction subset, and a full IF/ID/EX/WB datapath with forwarding.**

<div align="center">

[![HDL - VHDL](https://img.shields.io/badge/HDL-VHDL-blue?style=for-the-badge)](https://en.wikipedia.org/wiki/VHDL)
[![Design - RTL](https://img.shields.io/badge/RTL-gray?style=for-the-badge)](https://en.wikipedia.org/wiki/Logic_simulation)
[![Pipeline - 4%20Stage](https://img.shields.io/badge/Pipeline-4%20Stage-teal?style=for-the-badge)](https://en.wikipedia.org/wiki/Instruction_pipelining)
[![FPGA - Artix-7](https://img.shields.io/badge/FPGA-Artix--7-red?style=for-the-badge)](https://www.xilinx.com/products/silicon-devices/fpga/artix-7.html)
[![Board - Basys3](https://img.shields.io/badge/Board-Basys3-green?style=for-the-badge)](https://digilent.com/reference/programmable-logic/basys-3/start)
[![Tool - Vivado](https://img.shields.io/badge/Tool-Vivado-orange?style=for-the-badge)](https://www.xilinx.com/products/design-tools/vivado.html)
[![Loader - USART](https://img.shields.io/badge/Loader-USART-brightgreen?style=for-the-badge)](rtl/mmu_simple_v2/bus/USART_unit.vhd)

**May 2026 | Jin Yuan Chen**

</div>

---

<p align="center">
  <img src="docs/architecture/mmu_simple_rtl_v1.png" alt="Simple MMU Structural RTL" style="max-width:100%; height:auto;"/>
</p>
<p align="center">
  <em>Figure 1: Main structural RTL diagram of the 4-stage pipeline datapath (IF/ID/EX/WB) including inter-stage registers, forwarding path, and MMU execution block.</em>
</p>

## Overview

This repository contains an RTL implementation of a **four-stage pipelined multimedia processor** written in VHDL. The design models a compact, SIMD-inspired execution core (conceptually similar to subsets of Cell SPU / Intel SSE-style operations) where each instruction traverses:

- **IF**: instruction fetch
- **ID**: instruction decode + register file read
- **EX**: multimedia execution unit (MMU/ALU)
- **WB**: write-back to the register file

The emphasis is on **verification-first RTL development**: each stage/block has a dedicated testbench, then the full IF→ID→EX→WB pipeline is validated end-to-end with a top-level integration test. The `mmu_simple_v2` flow also supports **terminal-programmable instruction loading** via **UART-over-JTAG**.

---

## Repository layout

RTL variants stay under `rtl/<variant>/`. File sets: `config/<variant>.toml`. Make usage: this README, `embedded/README.md`, `scr/README.md`.

```
docs/                 datasheets, specifications, architecture diagrams, images
rtl/<variant>/        pkg/{ISA_op,common_op}, core/{stage,unit,control}, mem, interfaces, top
verify/               directed testbenches, UVM skeleton, assertions, reference models
sim/                  waveforms, logs, results (copied from vivado/)
syn/                  reports, logs, results (.dcp) (copied from vivado/)
fpga/                 Basys 3 constraints + tracked bitstreams
embedded/             src, tests, tools, build, debug — see embedded/README.md
scr/                  Makefile, bin/{elab,sim,syn,regress}, lib/{env.sh,lib.sh} — see scr/README.md
vivado/               compile/elab/synth work (xvhdl, xelab, xsim → xsim.dir/)
```

## Make

Thin root `Makefile` delegates to `embedded/` and `scr/`. `V=1` prints full commands.

| Target | Directory | Variables |
|--------|-----------|-----------|
| `asm` `tests` `prog` | `embedded/` | `FILE` `PORT` |
| `elab` `sim` `syn` `regress` `env` | `scr/` | `TEST` version (`1`/`2`/`3`), or `VARIANT` `TEST` `GUI` `TIME` |
| `clean` | both | |
| `help` | both | |

```bash
make help
make asm
make tests
make prog FILE=data_hazard.txt PORT=COM4
make sim pc
make sim Multimedia_Processor_Unit 3
make sim Multimedia_Processor_Unit 1 GUI=1
make syn Multimedia_Processor_Unit 1
make regress 3
V=1 make sim pc
```

Same via the domain Makefiles: `make -C embedded asm`, `make -C scr sim Multimedia_Processor_Unit 3`.

---

## Architecture (RTL hierarchy)

The primary core entity is `Multimedia_Processor_Unit` (see `rtl/mmu_simple_v2/core/Multimedia_Processor_Unit.vhd` and `rtl/mmu_simple_v1/core/Multimedia_Processor_Unit.vhd`). The FPGA wrapper is `rtl/mmu_simple_v2/top/Processor_Controller.vhd`.

At a high level, the core is built as a structural hierarchy:

```
Multimedia_Processor_Unit (top)
├── s1_instruction_fetch/
│   ├── instruction_file      — Instruction memory / BRAM interface (v2 supports external muxed BRAM)
│   └── pc / pc_count         — Program counter (present in v1 flow)
├── s2_instruction_decode/
│   ├── if_id                 — IF→ID inter-stage register
│   ├── decoder               — Opcode + operand pointer decode
│   └── register_file         — SIMD-style register file read/write + debug readout hooks
├── s3_execution/
│   ├── id_ex                 — ID→EX inter-stage register
│   ├── forward               — WB→EX bypass network for data hazards
│   ├── mmu                   — Multimedia execution core (opcode dispatch)
│   └── pkg/                  — Behavioral procedures implementing instruction groups
│       ├── load_immediate.vhd
│       ├── saturate_math.vhd
│       └── rest_instruction.vhd
└── s4_wback/
    └── ex_wb                 — EX→WB inter-stage register (dest reg pointer + data + write-enable)
```

---

## RTL design logic

This section summarizes the implementation as documented in the course report: [`docs/datasheets/ESE345_Project_Report_2.pdf`](docs/datasheets/ESE345_Project_Report_2.pdf).

### `pc` + `instruction_file` — Instruction fetch (IF stage)
The program counter increments on each enabled rising clock edge and addresses a 64-deep instruction storing 25-bit instructions word and fetch into the IF/ID register. A practical convention used in the documentation is to keep the last instruction as a **NOP** to avoid unintended behavior once the PC reaches its max count.

### `decoder` — Instruction field decode (ID stage)
Parses the 25-bit instruction into the **opcode**, register pointers (`rs*`, `rd`), 16-bit immediate, and control signals (notably **write-back enable**) for the downstream register file / execute stage.

### `register_file` — SIMD register file (ID/WB boundary)
Implements the processor’s register storage and access patterns:

- **ID read**: supplies 128-bit `rs1/rs2/rs3` operand vectors (32 registers × 128-bit)
- **WB write**: commits `rd` on `wb_wback` (via the EX/WB stage register)
- **Debug readout**: exposes a probe-style interface (e.g., `reg_tog`, address/segment selection) to observe register contents

### `if_id`, `id_ex`, `ex_wb` — Inter-stage pipeline registers
Buffers each clock cycle between pipeline stages (IF/ID, ID/EX, EX/WB). This enforces deterministic stage boundaries and prevents long combinational paths.

### `forward` — WB→EX hazard bypass
Compares EX source pointers (`ex_rs*_ptr`) against the WB destination pointer (`wb_rd_ptr`) and, when `wb_wback = '1'`, forwards the newest `wb_rd` into the EX operands (`fw_rs*`) to avoid RAW hazards.

### `mmu` — Multimedia execution core (EX stage)
Dispatches instruction behavior based on opcode groups. In `mmu_simple_v2`, the EX logic delegates to procedure packages such as:

- `rtl/<variant>/pkg/ISA_op/load_immediate.vhd`
- `rtl/<variant>/pkg/ISA_op/saturate_math.vhd`
- `rtl/<variant>/pkg/ISA_op/rest_instruction.vhd`

This keeps the EX datapath readable while allowing the instruction set to be extended by adding/adjusting procedures.

---

## Synthesis & verification

### Verification (waveforms + testbenches)

![Write-back waveform](docs/images/Register_Write_Back.png)
> Simulation waveform illustrating write-back behavior and destination register updates across pipeline stages.

![Forwarding waveform](docs/images/Forward_to_ALU.png)
> Simulation waveform showing WB→EX forwarding in action (operand matches `wb_rd_ptr`, forwarded data aligns with the write-back value).


**Test-Bench** — bottom-up RTL simulation (VHDL testbenches):

| Level | Where | What was validated |
|-------|--------|-------------------|
| **Block** | `verify/directed/v1_mmu_core/`, `verify/directed/v2_mmu_USART/`, `verify/directed/v3_mmu_branch/` | Each pipeline stage and MMU opcode group in isolation |
| **Core** | `verify/directed/v1_mmu_core/Multimedia_Processor_Unit_tb.vhd`, `verify/directed/v2_mmu_USART/Multimedia_Processor_Unit_tb.vhd` | Full 4-stage IF→WB datapath (v1 & v2) |
| **Peripheral** | `verify/directed/v2_mmu_USART/usart_rx/` | UART program loader |
| **System** | `verify/directed/v2_mmu_USART/Processor_Controller_tb.vhd` | FPGA top: CPU + memory + USART load FSM |

---

## Notes

- This project intentionally prioritizes **clarity and module boundaries** over micro-optimizations.
- The EX stage is structured so new operations can be added by extending the `pkg/` procedures and wiring decode fields consistently.
