# Edits report

Date: 2026-12-31  
Scope: current uncommitted implementation vs `HEAD`  
Tools: Vivado / XSim 2026.1

## Summary

v3 is a 4-stage IF/ID/EX/WB core with branch prediction. Execute is the existing combinational `mmu`. Forwarding is WB-only. Directed v3 simulation passed **14/14**, including `control_hazard`.

RTL edits are limited to existing files in `rtl/v3_mmu_branch/`. Verify folders now match the RTL variant names. The v3 core testbench loads `control_hazard`, dumps architectural state through helper functions, and checks all 32 registers.

## Files modified

`rtl/v1_mmu_core/`, `rtl/v2_mmu_USART/`, and `verify/directed/v1_mmu_core/` are unchanged. `verify/directed/mmu_simple_v1/` is unused by the current make flow and was not renamed.

### RTL (`rtl/v3_mmu_branch/`)

| File | Change |
|---|---|
| `core/Multimedia_Processor_Unit.vhd` | Slice `id_immed`, pass `flush_ctrl` to ID/EX, drive `id_brch` |
| `core/stages/if_id.vhd` | Async reset; clocked flush NOP |
| `core/stages/pc_select.vhd` | Hold recovery PC on flush |
| `core/stages/id_ex.vhd` | Add `flush_ctrl`; squash wrong-path instruction to NOP |
| `core/stages/decoder.vhd` | Default-assign combinational outputs |
| `core/units/mmu.vhd` | Default-assign ALU outputs |
| `core/units/target_correct.vhd` | PC-width immediate; default outputs; signed add |
| `core/units/register_file.vhd` | Write on rising edge |
| `core/units/state_buffer.vhd` | Read sensitivity includes `TSB`; write on rising edge |
| `core/units/target_buffer.vhd` | Drop unused `iff_valid`; rising-edge write; always-assigned debug bus |
| `mem/instruction_file.vhd` | Wire `INSTRUC_FILE` to `in_file`; clear `if_instruc` on reset |

Unchanged v3 RTL: `pc.vhd`, `ex_wb.vhd`, `flush_control.vhd`, `fsm.vhd`, `branch_predictor.vhd`, `forward.vhd`, `predictor.vhd`, and the arithmetic packages.

Each edited RTL file keeps the `HEAD` code as comments, then a `Learn:` sentence.

### Verify rename

| Old folder | New folder |
|---|---|
| `verify/directed/mmu_simple_v2/` | `verify/directed/v2_mmu_USART/` |
| `verify/directed/mmu_branch_v1/` | `verify/directed/v3_mmu_branch/` |

`verify/directed/v1_mmu_core/` already matched the RTL name.

### Verify content

| File | Change |
|---|---|
| `verify/directed/v3_mmu_branch/Multimedia_Processor_Unit_tb.vhd` | Rewritten: `control_hazard`, helper functions, 32-register check |
| `verify/directed/v3_mmu_branch/s2_decode/if_id_tb.vhd` | Connect `flush_ctrl` |
| `verify/directed/v3_mmu_branch/s3_execute/id_ex_tb.vhd` | Connect `flush_ctrl` |
| `verify/directed/v3_mmu_branch/s1_fetch/instruction_file_tb.vhd` | Path / port updates after the rename |
| `verify/directed/v3_mmu_branch/s1_fetch/target_buffer_tb.vhd` | Drop `iff_valid`; connect `iff_target` |
| `verify/directed/v3_mmu_branch/s2_decode/decoder_tb.vhd` | Path / port updates after the rename |
| `verify/directed/v3_mmu_branch/s2_decode/predictor_tb.vhd` | Path / port updates after the rename |
| `verify/directed/v3_mmu_branch/s2_decode/register_file_tb.vhd` | Path / port updates after the rename |
| `verify/directed/v3_mmu_branch/s3_execute/load_immediate_tb.vhd` | Path / port updates after the rename |
| `verify/directed/v3_mmu_branch/s3_execute/rest_instruction_tb.vhd` | Path / port updates after the rename |
| `verify/directed/v3_mmu_branch/s3_execute/saturation_math_tb.vhd` | Path / port updates after the rename |
| `verify/directed/v3_mmu_branch/s3_execute/state_fsm_tb.vhd` | Path / port updates after the rename |
| `verify/directed/v3_mmu_branch/s4_wback/ex_wb_tb.vhd` | Path / port updates after the rename |
| `verify/directed/v2_mmu_USART/Multimedia_Processor_Unit_tb.vhd` | Path / port updates after the rename |
| `verify/directed/v2_mmu_USART/s1_instruction_fetch/instruction_file_tb.vhd` | Path / port updates after the rename |
| `verify/directed/v2_mmu_USART/s2_instruction_decode/register_file_tb.vhd` | Path / port updates after the rename |
| `verify/directed/v2_mmu_USART/s2_instruction_decode/write_back_tb.vhd` | Path / port updates after the rename |
| `verify/directed/v2_mmu_USART/s3_execution/load_immediate_tb.vhd` | Path / port updates after the rename |
| `verify/directed/v2_mmu_USART/s3_execution/rest_instruction_tb.vhd` | Path / port updates after the rename |
| `verify/directed/v2_mmu_USART/s3_execution/saturation_math_tb.vhd` | Path / port updates after the rename |
| `verify/directed/v2_mmu_USART/usart_rx/USART_unit_tb.vhd` | Path / port updates after the rename |

Rename-only v2 files: `Multimedia_Processor_Unit_tb_vivado.vhd`, `Processor_Controller_tb.vhd`, `pc_tb.vhd`, `if_id_tb.vhd`, `id_ex_tb.vhd`, `ex_wb_tb.vhd`.  
Rename-only v3 files: `s1_fetch/pc_tb.vhd`.

### Config, docs, harness

| File | Change |
|---|---|
| `config/v2_mmu_USART.toml` | Point verify paths at `verify/directed/v2_mmu_USART` |
| `config/v3_mmu_branch.toml` | Point verify paths at `verify/directed/v3_mmu_branch` |
| `Makefile` | Shorthand `make sim TEST version`, e.g. `make sim Multimedia_Processor_Unit 3` |
| `scr/Makefile` | Same shorthand for `make -C scr` |
| `scr/bin/sim` | Wait until `xsimk.exe` is ready before the first XSim launch |
| `scr/lib/ready_xsimk.ps1` | Unblock the freshly linked `xsimk.exe` without starting it |
| `scr/lib/lib.sh` | Longer XSim kill wait; copy synth log; skip same-file dump copies |
| `README.md` | Update directed-test paths and the short make examples |
| `scr/README.md` | Short make examples |
| `embedded/README.md` | Short make sim example |
| `docs/edits_report.md` | This report (new) |

`config/v1_mmu_core.toml` already pointed at `verify/directed/v1_mmu_core`.

## Current v3 architecture

| Stage | Blocks |
|---|---|
| IF | `pc`, `pc_select`, `instruction_file`, `target_buffer` |
| ID | `if_id`, `decoder`, `register_file`, `target_correct`, `state_buffer`, `branch_predictor` |
| EX | `id_ex`, `forward`, `mmu`, `flush_control`, `fsm` |
| WB | `ex_wb` |

`Multimedia_Processor_Unit` instantiates `work.mmu`. Branch resolve uses the EX-stage operands. On a mispredict, `flush_control` asserts `flush_ctrl`, `pc_select` holds the recovery PC, `if_id` inserts a NOP, and `id_ex` squashes the wrong-path instruction.

## Verify layout

| Folder | RTL |
|---|---|
| `verify/directed/v1_mmu_core` | `rtl/v1_mmu_core` |
| `verify/directed/v2_mmu_USART` | `rtl/v2_mmu_USART` |
| `verify/directed/v3_mmu_branch` | `rtl/v3_mmu_branch` |

`config/v1_mmu_core.toml`, `config/v2_mmu_USART.toml`, and `config/v3_mmu_branch.toml` point at those folders.

## Testbench

`verify/directed/v3_mmu_branch/Multimedia_Processor_Unit_tb.vhd`:

- `load_instr` reads `embedded/build/control_hazard.txt`
- Testbench drives only `clk` and the initial `reset_bar`
- `enable` stays high; flush and the other pipeline signals stay inside the DUT
- After a fixed run, `dump_regs`, `dump_btb`, and `dump_state` write the debug files

## Verification

```bash
make regress 3
```

Program: `embedded/build/control_hazard.txt`  
Result: **14 passed, 0 failed**

Register dump:

- `r0=3`, `r1=1`, `r2=2`, `r3=3`, `r4=1`, `r5=0x4000`
- `r6`–`r31` = 0

BTB dump records the `control_hazard` targets at PC 5, 7, 9, 11, 13, 15, and 16.

## Open items

1. Place-and-route, v3 XDC, and a board wrapper were not done.
2. `docs/v3_mmu_branch_final_report.md` and `docs/finalv3_v2.md` still describe an earlier execute-pipe design.
