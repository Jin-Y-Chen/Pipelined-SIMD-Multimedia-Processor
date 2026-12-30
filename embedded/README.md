# embedded/

C assembler and UART loader. `foo.asm` → `build/foo.txt` → serial into the FPGA.

```
embedded/
  tools/   assembler.c, loader.py
  src/     main.asm
  tests/   data_hazard.asm, control_hazard.asm
  build/   assembler + <name>.txt  (generated)
  debug/   sim register dump (sim-only; UART does not write here)
```

## Targets

| Target | What |
|--------|------|
| `asm` | `src/main.asm` → `build/main.txt` |
| `tests` | `tests/*.asm` → `build/<name>.txt` |
| `prog` | UART `build/$(FILE)` → `$(PORT)` |
| `clean` | assembler binary and `build/*.txt` |
| `help` | this list |

GNU make reserves `load`, so the UART target is **`prog`**.

## Variables

| Variable | Default | |
|----------|---------|--|
| `FILE` | `main.txt` | name under `build/` |
| `PORT` | `COM4` | Windows COM (Device Manager → USB serial, not Bluetooth) |
| `V` | unset | `V=1` prints full commands |

Baud is **921600**. From WSL, `python.exe` is Windows Python so `COM4` works (`pip install pyserial`).

## Examples

```bash
make -C embedded help
make -C embedded asm
make -C embedded prog FILE=main.txt PORT=COM4
make -C embedded tests
make -C embedded prog FILE=data_hazard.txt PORT=COM4
make -C embedded prog FILE=control_hazard.txt PORT=COM4
make -C embedded clean
V=1 make -C embedded asm
```

Same from the repo root:

```bash
make asm
make prog FILE=main.txt PORT=COM4
make tests
make prog FILE=data_hazard.txt PORT=COM4
```

By hand:

```bash
gcc -std=c11 -O2 embedded/tools/assembler.c -o embedded/build/assembler
embedded/build/assembler embedded/src/main.asm embedded/build/main.txt
python.exe embedded/tools/loader.py main.txt COM4
```

Sim TBs read `embedded/build/data_hazard.txt` and write `embedded/debug/register_file.txt`:

```bash
make tests
make sim TEST=Multimedia_Processor_Unit GUI=1
```
