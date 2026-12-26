VERILATOR   ?= verilator
VERIBLE_FMT ?= verible-verilog-format
CLANG_FMT   ?= clang-format
RISCV_CC    ?= riscv64-linux-gnu-gcc
RISCV_OBJCP ?= riscv64-linux-gnu-objcopy
BUILD       ?= build

RTL_PKG     := $(sort $(shell find rtl/include -name '*.sv'))
RTL_FILES   := $(RTL_PKG) $(sort $(shell find rtl -path rtl/include -prune -o -name '*.sv' -print))
SIM_FILES   := $(sort $(shell find sim -name '*.cpp' -o -name '*.h'))

VFLAGS      := -Wall -Irtl/include
VERIBLE_OPT := --indentation_spaces=4 --column_limit=100

.PHONY: all lint sim unit format format-check clean

all: sim

lint:
	@$(VERILATOR) --lint-only $(VFLAGS) --top-module top $(RTL_FILES)

sim: $(BUILD)/sim/Vtop

$(BUILD)/sim/Vtop: $(RTL_FILES) sim/main.cpp
	@mkdir -p $(BUILD)/sim
	@echo "[VL]  top"
	@$(VERILATOR) --cc --exe --build -j 0 $(VFLAGS) --trace-fst \
		--Mdir $(BUILD)/sim --top-module top $(RTL_FILES) sim/main.cpp -o Vtop

include sw/test.mk

unit:
	@mkdir -p $(BUILD)/unit_$(MODULE)
	@echo "[VL]  $(MODULE)"
	@$(VERILATOR) --cc --exe --build -j 0 $(VFLAGS) --trace-fst \
		--Mdir $(BUILD)/unit_$(MODULE) --top-module $(MODULE) \
		$(RTL_PKG) rtl/core/$(MODULE).sv sim/unit/$(MODULE).cpp -o V$(MODULE)
	@./$(BUILD)/unit_$(MODULE)/V$(MODULE)

format:
	@$(VERIBLE_FMT) $(VERIBLE_OPT) --inplace $(RTL_FILES)
	@$(CLANG_FMT) -i $(SIM_FILES)

format-check:
	@for f in $(RTL_FILES); do $(VERIBLE_FMT) $(VERIBLE_OPT) --verify $$f || exit 1; done
	@$(CLANG_FMT) --dry-run --Werror $(SIM_FILES)

clean:
	@rm -rf $(BUILD)
