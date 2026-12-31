#   make -C scr sim pc
#   make -C scr sim Multimedia_Processor_Unit 3
#   make -C scr syn Multimedia_Processor_Unit 1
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

# Shorthand: make -C scr sim Multimedia_Processor_Unit 3
KNOWN   := help env elab sim syn regress clean
ARGS    := $(filter-out $(KNOWN),$(MAKECMDGOALS))
ver_of   = $(if $(filter 1 v1 v1_mmu_core,$1),v1_mmu_core,$(if $(filter 2 v2 v2_mmu_USART,$1),v2_mmu_USART,$(if $(filter 3 v3 v3_mmu_branch,$1),v3_mmu_branch,)))

ifneq ($(filter elab sim syn regress env,$(MAKECMDGOALS)),)
  ifneq ($(call ver_of,$(word 1,$(ARGS))),)
    ifeq ($(origin VARIANT),file)
      VARIANT := $(call ver_of,$(word 1,$(ARGS)))
    endif
  else ifneq ($(word 1,$(ARGS)),)
    ifeq ($(origin TEST),file)
      TEST := $(word 1,$(ARGS))
    endif
    ifneq ($(call ver_of,$(word 2,$(ARGS))),)
      ifeq ($(origin VARIANT),file)
        VARIANT := $(call ver_of,$(word 2,$(ARGS)))
      endif
    endif
  endif
endif

CFG     := $(REPO)/config/$(VARIANT).toml

.PHONY: help env elab sim syn regress clean $(ARGS)

# Extra words on the command line are TEST / version, not real targets.
$(ARGS):
	@:

.DEFAULT_GOAL := help

run = cd "$(REPO)" && . scr/lib/env.sh $(VARIANT) >/dev/null &&

help:
	@echo "scr/  VARIANT=$(VARIANT)  TEST=$(TEST)  GUI=$(GUI)  TIME=$(TIME)  V=$(if $(V),1,0)"
	@echo "  elab      make elab TEST [1|2|3]"
	@echo "  sim       make sim TEST [1|2|3]   e.g. make sim Multimedia_Processor_Unit 3"
	@echo "  syn       make syn TEST [1|2|3]"
	@echo "  regress   make regress [1|2|3]"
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

syn:
	$(Q)printf '  [%-6s] %s  TEST=%s\n' SYN "$(VARIANT)" "$(TEST)"
	$(Q)$(run) "$(BIN)/syn" "$(TEST)"

regress:
	$(Q)printf '  [%-6s] %s\n' REGRESS "$(VARIANT)"
	$(Q)$(run) "$(BIN)/regress"

clean:
	$(Q)printf '  [%-6s] vivado/ generated\n' CLEAN
	$(Q)rm -rf "$(REPO)/vivado/xsim.dir" "$(REPO)/vivado/.Xil"
	$(Q)rm -f "$(REPO)/vivado"/*.log "$(REPO)/vivado"/*.jou "$(REPO)/vivado"/*.pb \
		"$(REPO)/vivado"/*.wdb "$(REPO)/vivado/xilinx_stdout.log"
