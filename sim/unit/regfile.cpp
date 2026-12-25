#include "Vregfile.h"
#include "verilated.h"
#include "verilated_fst_c.h"

#include <cstdint>
#include <cstdio>
#include <cstdlib>

static int      g_pass = 0;
static int      g_fail = 0;
static uint64_t g_time = 0;

static void tick(Vregfile *dut, VerilatedFstC *tfp)
{
    dut->clk = 0;
    dut->eval();
    tfp->dump(g_time++);

    dut->clk = 1;
    dut->eval();
    tfp->dump(g_time++);
}

static void check(const char *name, uint32_t got, uint32_t expect)
{
    if (got == expect) {
        g_pass++;
    } else {
        g_fail++;
        std::printf("[FAIL] %-16s got=0x%08x expect=0x%08x\n", name, got, expect);
    }
}

int main(int argc, char **argv)
{
    Verilated::commandArgs(argc, argv);
    Verilated::traceEverOn(true);

    Vregfile      dut;
    VerilatedFstC tfp;
    dut.trace(&tfp, 5);
    tfp.open("build/unit_regfile/wave.fst");

    // 1. Reset clears all registers
    dut.rst   = 1;
    dut.we    = 0;
    dut.rd    = 0;
    dut.wdata = 0;
    dut.rs1   = 1;
    dut.rs2   = 31;
    tick(&dut, &tfp);
    dut.rst = 0;
    check("RST_X1", dut.rdata1, 0);
    check("RST_X31", dut.rdata2, 0);

    // 2. Write x1 and x31, then read both simultaneously
    dut.we    = 1;
    dut.rd    = 1;
    dut.wdata = 0x12345678u;
    tick(&dut, &tfp);

    dut.rd    = 31;
    dut.wdata = 0xdeadbeefu;
    tick(&dut, &tfp);

    dut.we  = 0;
    dut.rs1 = 1;
    dut.rs2 = 31;
    dut.eval();
    check("READ_X1", dut.rdata1, 0x12345678u);
    check("READ_X31", dut.rdata2, 0xdeadbeefu);

    // 3. Writing x0 must be ignored
    dut.we    = 1;
    dut.rd    = 0;
    dut.wdata = 0xffffffffu;
    dut.rs1   = 0;
    tick(&dut, &tfp);
    check("WRITE_X0", dut.rdata1, 0);

    // 4. Write disabled (we = 0) must not overwrite x1
    dut.we    = 0;
    dut.rd    = 1;
    dut.wdata = 0xaaaaaaaau;
    dut.rs1   = 1;
    tick(&dut, &tfp);
    check("WE_DISABLED", dut.rdata1, 0x12345678u);

    // 5. Reset clears written registers again
    dut.rst = 1;
    tick(&dut, &tfp);
    dut.rst = 0;
    dut.eval();
    check("RST_AGAIN_X1", dut.rdata1, 0);
    check("RST_AGAIN_X31", dut.rdata2, 0);

    tfp.close();
    std::printf("regfile unit test: %d passed, %d failed\n", g_pass, g_fail);
    return g_fail ? EXIT_FAILURE : EXIT_SUCCESS;
}
