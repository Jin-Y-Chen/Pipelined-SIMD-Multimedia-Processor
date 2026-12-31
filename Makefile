# Thin root. Recipes live in embedded/Makefile and scr/Makefile.
# File sets: config/$(VARIANT).toml
#
#   make help
#   make asm
#   make tests
#   make prog FILE=data_hazard.txt PORT=COM4
#   make sim pc
#   make sim Multimedia_Processor_Unit 3
#   make syn Multimedia_Processor_Unit 1
#   V=1 make sim TEST=pc

Q       := $(if $(V),,@)
VARIANT ?= v1_mmu_core
TEST    ?= pc
GUI     ?= 0
TIME    ?= 1ms
FILE    ?= main.txt
PORT    ?= COM4

# Shorthand: make sim Multimedia_Processor_Unit 3
#            make regress 3
# Version count: 1=v1_mmu_core  2=v2_mmu_USART  3=v3_mmu_branch
KNOWN   := help asm tests prog elab sim syn regress env clean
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

.PHONY: help asm tests prog elab sim syn regress env clean $(ARGS)

.DEFAULT_GOAL := help

# Extra words on the command line are TEST / version, not real targets.
$(ARGS):
	@:

help:
	@echo "Usage: make <target> [VAR=val]"
	@echo "  asm tests prog     embedded/   FILE PORT"
	@echo "  elab sim syn       scr/        TEST version   e.g. make sim Multimedia_Processor_Unit 3"
	@echo "  regress env clean"
	@echo "  version: 1=v1_mmu_core  2=v2_mmu_USART  3=v3_mmu_branch"
	@echo "  V=1 verbose"
	@$(MAKE) -s -C embedded help
	@$(MAKE) -s -C scr help VARIANT="$(VARIANT)"

asm tests:
	$(MAKE) -C embedded $@ V="$(V)"

prog:
	$(MAKE) -C embedded prog FILE="$(FILE)" PORT="$(PORT)" V="$(V)"

elab sim syn regress env:
	$(MAKE) -C scr $@ VARIANT="$(VARIANT)" TEST="$(TEST)" GUI="$(GUI)" TIME="$(TIME)" V="$(V)"

clean:
	$(MAKE) -C embedded clean V="$(V)"
	$(MAKE) -C scr clean V="$(V)"
