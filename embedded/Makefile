#   make -C embedded asm
#   make -C embedded tests
#   make -C embedded prog FILE=data_hazard.txt PORT=COM4
#   make -C embedded clean
#   V=1 make -C embedded asm

Q       := $(if $(V),,@)
BUILD   := build
AS      := $(BUILD)/assembler
FILE    ?= main.txt
PORT    ?= COM4

.PHONY: help asm tests prog clean

.DEFAULT_GOAL := help

help:
	@echo "embedded/  FILE=$(FILE)  PORT=$(PORT)  V=$(if $(V),1,0)"
	@echo "  asm     src/main.asm -> $(BUILD)/main.txt"
	@echo "  tests   tests/*.asm  -> $(BUILD)/<name>.txt"
	@echo "  prog    UART $(BUILD)/$(FILE) -> $(PORT)"
	@echo "  clean   $(BUILD)/assembler $(BUILD)/*.txt"

$(BUILD):
	mkdir -p $@

$(AS): tools/assembler.c | $(BUILD)
	$(Q)printf '  [%-6s] %s\n' CC $<
	$(Q)gcc -std=c11 -O2 $< -o $@

asm: $(AS)
	$(Q)printf '  [%-6s] src/main.asm -> $(BUILD)/main.txt\n' AS
	$(Q)$(AS) src/main.asm $(BUILD)/main.txt

$(BUILD)/%.txt: tests/%.asm $(AS) | $(BUILD)
	$(Q)printf '  [%-6s] %s -> $@\n' AS $<
	$(Q)$(AS) $< $@

tests: $(BUILD)/control_hazard.txt $(BUILD)/data_hazard.txt

prog:
	$(Q)printf '  [%-6s] $(BUILD)/$(FILE) -> $(PORT)\n' LOAD
	$(Q)python.exe tools/loader.py $(FILE) $(PORT)

clean:
	$(Q)printf '  [%-6s] $(BUILD)\n' CLEAN
	$(Q)rm -f $(AS) $(BUILD)/*.txt
