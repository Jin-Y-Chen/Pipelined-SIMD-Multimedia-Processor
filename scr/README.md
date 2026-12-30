# scr/

Vivado elab / sim / syn. The Makefile sources `lib/env.sh` and runs `bin/`. File sets: `config/<variant>.toml`. Work: `vivado/`. Sim out: `sim/`. Syn out: `syn/` (`util`, `timing`, `power`, `clock`).

```
scr/
  Makefile
  bin/     elab  sim  syn  regress
  lib/     env.sh  lib.sh
```

## Targets

| Target | What |
|--------|------|
| `elab` | `xvhdl` + `xelab` for `TEST` |
| `sim` | elab then `xsim` (`GUI=1` waveform) |
| `syn` | `synth_design`; copies reports + `.dcp` to `syn/` |
| `regress` | `sim` every alias that has a testbench |
| `env` | print Vivado env (`source scr/lib/env.sh`) |
| `clean` | `vivado/xsim.dir`, logs, journals |
| `help` | this list + `TEST` names from the toml |

## Variables

| Variable | Default | |
|----------|---------|--|
| `VARIANT` | `v1_mmu_core` | `v2_mmu_USART`, `v3_mmu_branch` |
| `TEST` | `pc` | toml heading, e.g. `Multimedia_Processor_Unit` |
| `GUI` | `0` | `1` opens the XSim waveform |
| `TIME` | `1ms` | XSim `run` length |
| `V` | unset | `V=1` prints full commands |

## Examples

```bash
make -C scr help
make -C scr sim TEST=pc
make -C scr sim TEST=Multimedia_Processor_Unit GUI=1
make -C scr syn TEST=Multimedia_Processor_Unit VARIANT=v1_mmu_core
make -C scr regress VARIANT=v1_mmu_core
make -C scr clean
V=1 make -C scr sim TEST=pc
```

Same from the repo root (`Makefile` delegates here):

```bash
make sim TEST=pc
make sim TEST=Multimedia_Processor_Unit GUI=1
make syn TEST=Multimedia_Processor_Unit
make regress
```

After `source scr/lib/env.sh`, `elab` / `sim` / `syn` / `regress` also work as PATH commands (`scr/bin`).
