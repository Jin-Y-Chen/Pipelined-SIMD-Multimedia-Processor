# Thin root. Recipes live in embedded/Makefile and scr/Makefile.
# File sets: config/$(VARIANT).toml
#
#   make help
#   make asm
#   make tests
#   make prog FILE=data_hazard.txt PORT=COM4
#   make sim TEST=pc
#   make sim TEST=Multimedia_Processor_Unit GUI=1
#   make synth TEST=pc
#   V=1 make sim TEST=pc

Q       := $(if $(V),,@)
VARIANT ?= v1_mmu_core
TEST    ?= pc
GUI     ?= 0
TIME    ?= 1ms
FILE    ?= main.txt
PORT    ?= COM4

.PHONY: help asm tests prog elab sim synth regress env clean

.DEFAULT_GOAL := help

help:
	@echo "Usage: make <target> [VAR=val]"
	@echo "  asm tests prog     embedded/   FILE PORT"
	@echo "  elab sim synth     scr/        VARIANT TEST GUI TIME"
	@echo "  regress env clean"
	@echo "  V=1 verbose"
	@$(MAKE) -s -C embedded help
	@$(MAKE) -s -C scr help VARIANT="$(VARIANT)"

asm tests:
	$(MAKE) -C embedded $@ V="$(V)"

prog:
	$(MAKE) -C embedded prog FILE="$(FILE)" PORT="$(PORT)" V="$(V)"

elab sim synth regress env:
	$(MAKE) -C scr $@ VARIANT="$(VARIANT)" TEST="$(TEST)" GUI="$(GUI)" TIME="$(TIME)" V="$(V)"

clean:
	$(MAKE) -C embedded clean V="$(V)"
	$(MAKE) -C scr clean V="$(V)"
