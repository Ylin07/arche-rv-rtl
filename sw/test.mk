test: add rv32um regression suiteRVTEST_DIR  := sw/riscv-tests
RVTEST_SRCS := $(filter-out %/fence_i.S, $(sort $(wildcard $(RVTEST_DIR)/isa/rv32ui/*.S $(RVTEST_DIR)/isa/rv32um/*.S)))
RVTEST_CC   := $(RISCV_CC) -march=rv32im_zifencei -mabi=ilp32 -nostdlib -nostartfiles \
               -fno-pic -fno-pie -no-pie -I$(RVTEST_DIR)/env \
               -I$(RVTEST_DIR)/isa/macros/scalar -T $(RVTEST_DIR)/env/link.ld

.PHONY: test
test: sim
	@mkdir -p $(BUILD)/rvtests
	@pass=0; fail=0; \
	for s in $(RVTEST_SRCS); do \
		n=$$(basename $$s .S); t=$(BUILD)/rvtests/$$n; \
		$(RVTEST_CC) $$s -o $$t.elf 2>/dev/null; \
		$(RISCV_OBJCP) -O binary $$t.elf $$t.bin; \
		od -An -tx4 -v -w4 $$t.bin | awk '{print $$1}' > $$t.hex; \
		printf "[TEST] %-10s " "$$n"; \
		./$(BUILD)/sim/Vtop +hex=$$t.hex && pass=$$((pass+1)) || fail=$$((fail+1)); \
	done; \
	echo "rvtests: $$pass passed, $$fail failed"; test $$fail -eq 0
