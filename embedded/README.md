# Assemble and program

```
embedded/
  tools/   assembler.c, loader.py
  src/     main.asm
  tests/   data_hazard.asm, control_hazard.asm
  build/   assembler + <name>.txt  (generated, named after the .asm)
  debug/   sim register dump
```

From the repo root. `foo.asm` → `build/foo.txt` → UART into the FPGA.

**Example:** assemble `src/main.asm` and send it on `COM4`.

```bash
make asm
make prog FILE=main.txt PORT=COM4
```

Same steps by hand:

```bash
gcc -std=c11 -O2 embedded/tools/assembler.c -o embedded/build/assembler
embedded/build/assembler embedded/src/main.asm embedded/build/main.txt
python.exe embedded/tools/loader.py main.txt COM4
```

`loader.py` reads files from `build/`. Baud is **921600**. Use Device Manager → Ports (USB serial, not Bluetooth). From WSL, `python.exe` is Windows Python so `COM4` works. Needs `pip install pyserial`.

---

**Hazard tests** (`data_hazard.asm` → `data_hazard.txt`, `control_hazard.asm` → `control_hazard.txt`):

```bash
make tests
make prog FILE=data_hazard.txt PORT=COM4
make prog FILE=control_hazard.txt PORT=COM4
```

**Sim** — TB reads `embedded/build/data_hazard.txt` and writes `embedded/debug/register_file.txt` (sim-only; UART does not write `debug/`).

```bash
make tests
make sim TEST=Multimedia_Processor_Unit GUI=1
```
