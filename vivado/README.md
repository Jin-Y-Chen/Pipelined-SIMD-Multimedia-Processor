# Vivado work directory

This is the compile / elaborate / simulate / synth working directory (`MMU_BUILD`). Tools run with CWD here. XSim’s default compiled-library folder is created as `xsim.dir/` inside this directory.

The install is **Vivado 2026.1** at `C:\Xilinx\2026.1\Vivado` (WSL: `/mnt/c/Xilinx/2026.1/Vivado`). License: `C:\Xilinx\Xilinx.lic`.

```
WSL  source scr/lib/env.sh
       │
       ├─ find_vivado()  →  C:\Xilinx\2026.1\Vivado\bin\*.bat
       ├─ find_license() →  C:\Xilinx\Xilinx.lic
       └─ PATH += scr/bin/   so  elab | sim | syn | regress  work
              │
              ▼
         xilinx() writes  vivado/run_xilinx.cmd
              │
              ▼
         cmd.exe /c run_xilinx.cmd
              │
              ├─ call settings64.bat
              ├─ set XILINXD_LICENSE_FILE
              ├─ cd /d  <repo>\vivado
              └─ call xvhdl.bat | xelab.bat | xsim.bat | vivado.bat
```

Why `cmd.exe`: the tools are Windows `.bat` files. Every tool run is a short Windows cmd session whose current directory is this folder.

---

## What lives here

| File / dir | Who writes it | Role |
|---|---|---|
| `run_xilinx.cmd` | `xilinx()` in `scr/lib/lib.sh` | Bridge: settings + license + `cd` + one Vivado tool |
| `sources.prj` | `elab` | `xvhdl --relax -prj sources.prj` file list |
| `run.tcl` | `sim` | XSim batch: `log_wave`, `run 1ms`, then `quit` or GUI |
| `synth.tcl` | `syn` | `read_vhdl` + `synth_design` |
| `latest_snap.txt` | `elab` | Snapshot name |
| `latest_tb.txt` | `elab` | Testbench entity |
| `latest_inst.txt` | `elab` | TB instance label(s) |
| `xsim.dir/work/` | `xvhdl` / `xelab` | Compiled `work` library (XSim default name) |
| `xsim.dir/<snap>_behav/` | `xelab` | Snapshot kernel |
| `*.wdb` | `xsim` | Waveform database (copied to `sim/waveforms/`) |
| `xvhdl.log` `xelab.log` `xsim.log` | tools | Session logs (copied to `sim/logs/`) |
| `<dut>.dcp` | `syn` | Synth checkpoint (copied to `syn/results/`) |
| `<dut>_*.rpt` | `syn` | Area, timing, power, clock, fanout, DRC (copied to `syn/reports/`) |
| `synth.log` | `syn` | Session log (copied to `syn/logs/`) |

Everything except this README and `.gitkeep` is generated and gitignored.

VHDL `file open` is relative to **this folder**. The MPU TB reads `../embedded/build/data_hazard.txt` and dumps `../embedded/debug/register_file.txt`.

Override the install: `source scr/lib/env.sh -Vivado /mnt/c/Xilinx/2026.1/Vivado`.
