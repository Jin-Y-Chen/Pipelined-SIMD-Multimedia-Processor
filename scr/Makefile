#   make -C scr sim TEST=pc
#   make -C scr sim TEST=Multimedia_Processor_Unit GUI=1
#   make -C scr synth TEST=pc VARIANT=v1_mmu_core
# File sets: ../config/$(VARIANT).toml  (do not edit recipes to add a DUT)

SHELL   := /bin/bash
Q       := $(if $(V),,@)
REPO    := $(abspath $(dir $(lastword $(MAKEFILE_LIST)))/..)
SCR     := $(REPO)/scr
BIN     := $(SCR)/bin

VARIANT ?= v1_mmu_core
TEST    ?= pc
GUI     ?= 0
TIME    ?= 1ms
CFG     := $(REPO)/config/$(VARIANT).toml

.PHONY: help env elab sim synth regress clean

.DEFAULT_GOAL := help

run = cd "$(REPO)" && . scr/lib/env.sh $(VARIANT) >/dev/null &&

help:
	@echo "scr/  VARIANT=$(VARIANT)  TEST=$(TEST)  GUI=$(GUI)  TIME=$(TIME)  V=$(if $(V),1,0)"
	@echo "  elab      scr/bin/elab \$$TEST"
	@echo "  sim       scr/bin/sim  \$$TEST   (GUI=1 waveform)"
	@echo "  synth     scr/bin/syn  \$$TEST"
	@echo "  regress   scr/bin/regress"
	@echo "  env       source scr/lib/env.sh"
	@echo "  clean     vivado/ xsim logs"
	@echo "  TEST names in config/$(VARIANT).toml:"
	@sed -n 's/^\[\([^]]*\)\]/    \1/p' "$(CFG)" 2>/dev/null || true

env:
	$(Q)printf '  [%-6s] %s\n' ENV "$(VARIANT)"
	$(Q)cd "$(REPO)" && . scr/lib/env.sh $(VARIANT)

elab:
	$(Q)printf '  [%-6s] %s  TEST=%s\n' ELAB "$(VARIANT)" "$(TEST)"
	$(Q)$(run) "$(BIN)/elab" "$(TEST)"

sim:
	$(Q)printf '  [%-6s] %s  TEST=%s%s\n' SIM "$(VARIANT)" "$(TEST)" "$(if $(filter 1,$(GUI)),  GUI,)"
	$(Q)$(run) MMU_TIME="$(TIME)" "$(BIN)/sim" "$(TEST)" $(if $(filter 1,$(GUI)),-gui)

synth:
	$(Q)printf '  [%-6s] %s  TEST=%s\n' SYNTH "$(VARIANT)" "$(TEST)"
	$(Q)$(run) "$(BIN)/syn" "$(TEST)"

regress:
	$(Q)printf '  [%-6s] %s\n' REGRESS "$(VARIANT)"
	$(Q)$(run) "$(BIN)/regress"

clean:
	$(Q)printf '  [%-6s] vivado/ generated\n' CLEAN
	$(Q)rm -rf "$(REPO)/vivado/xsim.dir" "$(REPO)/vivado/.Xil"
	$(Q)rm -f "$(REPO)/vivado"/*.log "$(REPO)/vivado"/*.jou "$(REPO)/vivado"/*.pb \
		"$(REPO)/vivado"/*.wdb "$(REPO)/vivado/xilinx_stdout.log"
