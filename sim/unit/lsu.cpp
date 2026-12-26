#include "Vlsu.h"
#include "verilated.h"
#include "verilated_fst_c.h"

#include <cstdint>
#include <cstdio>
#include <cstdlib>

static int      g_pass = 0;
static int      g_fail = 0;
static uint64_t g_time = 0;

static void check(const char *name, bool cond)
{
    if (cond) {
        g_pass++;
    } else {
        g_fail++;
        std::printf("[FAIL] %s\n", name);
    }
}

static void eval_lsu(Vlsu *dut, VerilatedFstC *tfp, uint8_t offset, uint8_t funct3,
                     bool store, uint32_t wdata, uint32_t mem_rdata)
{
    dut->offset    = offset;
    dut->funct3    = funct3;
    dut->store     = store;
    dut->wdata     = wdata;
    dut->mem_rdata = mem_rdata;
    dut->eval();
    tfp->dump(g_time++);
}

int main(int argc, char **argv)
{
    Verilated::commandArgs(argc, argv);
    Verilated::traceEverOn(true);

    Vlsu          dut;
    VerilatedFstC tfp;
    dut.trace(&tfp, 5);
    tfp.open("build/unit_lsu/wave.fst");

    const uint32_t word = 0x817ffe05u; // bytes: [0]=0x05, [1]=0xfe, [2]=0x7f, [3]=0x81

    // Load tests
    eval_lsu(&dut, &tfp, 0, 0b000, false, 0, word);
    check("LB_0", dut.rdata == 0x00000005u && dut.mem_wstrb == 0);

    eval_lsu(&dut, &tfp, 1, 0b000, false, 0, word);
    check("LB_1", dut.rdata == 0xfffffffeu);

    eval_lsu(&dut, &tfp, 1, 0b100, false, 0, word);
    check("LBU_1", dut.rdata == 0x000000feu);

    eval_lsu(&dut, &tfp, 2, 0b001, false, 0, word);
    check("LH_2", dut.rdata == 0xffff817fu);

    eval_lsu(&dut, &tfp, 2, 0b101, false, 0, word);
    check("LHU_2", dut.rdata == 0x0000817fu);

    eval_lsu(&dut, &tfp, 0, 0b010, false, 0, word);
    check("LW", dut.rdata == word);

    // Store tests
    eval_lsu(&dut, &tfp, 0, 0b000, true, 0x000000abu, 0);
    check("SB_0", dut.mem_wstrb == 0b0001 && dut.mem_wdata == 0x000000abu);

    eval_lsu(&dut, &tfp, 2, 0b000, true, 0x000000abu, 0);
    check("SB_2", dut.mem_wstrb == 0b0100 && dut.mem_wdata == 0x00ab0000u);

    eval_lsu(&dut, &tfp, 2, 0b001, true, 0x00001234u, 0);
    check("SH_2", dut.mem_wstrb == 0b1100 && dut.mem_wdata == 0x12340000u);

    eval_lsu(&dut, &tfp, 0, 0b010, true, 0xdeadbeefu, 0);
    check("SW", dut.mem_wstrb == 0b1111 && dut.mem_wdata == 0xdeadbeefu);

    tfp.close();
    std::printf("lsu unit test: %d passed, %d failed\n", g_pass, g_fail);
    return g_fail ? EXIT_FAILURE : EXIT_SUCCESS;
}
