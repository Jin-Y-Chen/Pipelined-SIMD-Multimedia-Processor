# Windows COM. From repo root:
#   python.exe embedded/tools/loader.py main.txt COM4
# Relative names are read from embedded/build/.
import os, sys, time
from serial import Serial

path = sys.argv[1]
if not os.path.isabs(path):
    path = os.path.join(os.path.dirname(__file__), "..", "build", path)

ser = Serial(sys.argv[2] if len(sys.argv) > 2 else "COM4", 921600, timeout=1)
time.sleep(2)

with open(path) as f:
    for line in f:
        line = line.strip()
        if not line:
            continue
        for b in int(line, 2).to_bytes(4, "big"):
            ser.write(bytes([b]))
            print(hex(b))
            time.sleep(0.01)

ser.close()
