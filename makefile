VERILATOR   ?= verilator
VERIBLE_FMT ?= verible-verilog-format
CLANG_FMT   ?= clang-format
BUILD       ?= build

RTL_PKG     := $(sort $(shell find rtl/include -type f -name '*.sv'))
RTL_SRCS    := $(sort $(shell find rtl -path rtl/include -prune -o -type f -name '*.sv' -print))
RTL_FILES   := $(RTL_PKG) $(RTL_SRCS)
SIM_FILES   := $(sort $(shell find sim -type f \( -name '*.cpp' -o -name '*.h' \)))

VFLAGS      := -Wall -Irtl/include
VERIBLE_OPT := --indentation_spaces=4 --column_limit=100

.PHONY: all lint unit format format-check clean

all: lint

lint:
	@echo "[LINT] $(RTL_FILES)"
	@$(VERILATOR) --lint-only $(VFLAGS) -Wno-MULTITOP $(RTL_FILES)

unit:
	@mkdir -p $(BUILD)/unit_$(MODULE)
	@echo "[VL]  $(MODULE)"
	@$(VERILATOR) --cc --exe --build -j 0 $(VFLAGS) --trace-fst \
		--Mdir $(BUILD)/unit_$(MODULE) --top-module $(MODULE) \
		$(RTL_PKG) rtl/core/$(MODULE).sv sim/unit/$(MODULE).cpp -o V$(MODULE)
	@echo "[SIM] $(MODULE)"
	@./$(BUILD)/unit_$(MODULE)/V$(MODULE)

format:
	$(if $(RTL_FILES),@$(VERIBLE_FMT) $(VERIBLE_OPT) --inplace $(RTL_FILES))
	$(if $(SIM_FILES),@$(CLANG_FMT) -i $(SIM_FILES))

format-check:
	@for f in $(RTL_FILES); do $(VERIBLE_FMT) $(VERIBLE_OPT) --verify $$f || exit 1; done
	$(if $(SIM_FILES),@$(CLANG_FMT) --dry-run --Werror $(SIM_FILES))

clean:
	@rm -rf $(BUILD)
