#include "Vmuldiv.h"
#include "verilated.h"
#include "verilated_fst_c.h"

#include <cstdint>
#include <cstdio>
#include <cstdlib>

static int      g_pass = 0;
static int      g_fail = 0;
static uint64_t g_time = 0;

static void tick(Vmuldiv *dut, VerilatedFstC *tfp)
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
        std::printf("[FAIL] %-14s got=0x%08x expect=0x%08x\n", name, got, expect);
    }
}

static void check_mul(Vmuldiv *dut, VerilatedFstC *tfp, const char *name, uint8_t f3,
                      uint32_t a, uint32_t b, uint32_t expect)
{
    dut->start  = 1;
    dut->funct3 = f3;
    dut->a      = a;
    dut->b      = b;
    tick(dut, tfp);
    if (dut->busy) {
        g_fail++;
        std::printf("[FAIL] %-14s still busy after 1 cycle\n", name);
    } else {
        check(name, dut->result, expect);
    }
    dut->start = 0;
    tick(dut, tfp); // clear registered done pulse before next test
}

static void check_div(Vmuldiv *dut, VerilatedFstC *tfp, const char *name, uint8_t f3,
                      uint32_t a, uint32_t b, uint32_t expect, int max_cycles = 35)
{
    dut->start  = 1;
    dut->funct3 = f3;
    dut->a      = a;
    dut->b      = b;
    tick(dut, tfp);
    dut->start = 0;

    int cycles = 0;
    while (dut->busy && cycles < 40) {
        tick(dut, tfp);
        cycles++;
    }
    if (cycles > max_cycles) {
        g_fail++;
        std::printf("[FAIL] %-14s too slow: %d cycles\n", name, cycles);
    } else {
        check(name, dut->result, expect);
    }
    tick(dut, tfp); // clear registered done pulse before next test
}

int main(int argc, char **argv)
{
    Verilated::commandArgs(argc, argv);
    Verilated::traceEverOn(true);

    Vmuldiv       dut;
    VerilatedFstC tfp;
    dut.trace(&tfp, 5);
    tfp.open("build/unit_muldiv/wave.fst");

    dut.rst    = 1;
    dut.start  = 0;
    dut.funct3 = 0;
    dut.a      = 0;
    dut.b      = 0;
    tick(&dut, &tfp);
    dut.rst = 0;

    check_mul(&dut, &tfp, "MUL", 0, 6, 7, 42);
    check_mul(&dut, &tfp, "MUL_NEG", 0, 0xfffffffau, 7, 0xffffffd6u);
    check_mul(&dut, &tfp, "MULH_SS", 1, 0xffffffffu, 0xffffffffu, 0);
    check_mul(&dut, &tfp, "MULH_NEG", 1, 0x80000000u, 2, 0xffffffffu);
    check_mul(&dut, &tfp, "MULHSU", 2, 0xffffffffu, 0xffffffffu, 0xffffffffu);
    check_mul(&dut, &tfp, "MULHU", 3, 0xffffffffu, 0xffffffffu, 0xfffffffeu);

    check_div(&dut, &tfp, "DIV_POS", 4, 20, 6, 3, 5);
    check_div(&dut, &tfp, "DIV_NEG", 4, 0xffffffecu, 6, 0xfffffffdu, 5);
    check_div(&dut, &tfp, "DIV_ZERO", 4, 123, 0, 0xffffffffu, 1);
    check_div(&dut, &tfp, "DIV_SMALL", 4, 0xfffffffbu, 7, 0, 1);
    check_div(&dut, &tfp, "DIV_OVF", 4, 0x80000000u, 0xffffffffu, 0x80000000u);
    check_div(&dut, &tfp, "DIVU", 5, 0xffffffffu, 2, 0x7fffffffu);
    check_div(&dut, &tfp, "DIVU_ZERO", 5, 123, 0, 0xffffffffu, 1);
    check_div(&dut, &tfp, "REM_NEG", 6, 0xffffffecu, 6, 0xfffffffeu);
    check_div(&dut, &tfp, "REM_ZERO", 6, 123, 0, 123, 1);
    check_div(&dut, &tfp, "REM_SMALL", 6, 0xfffffffbu, 7, 0xfffffffbu, 1);
    check_div(&dut, &tfp, "REM_OVF", 6, 0x80000000u, 0xffffffffu, 0);
    check_div(&dut, &tfp, "REMU", 7, 20, 6, 2, 5);
    check_div(&dut, &tfp, "REMU_ZERO", 7, 123, 0, 123, 1);

    tfp.close();
    std::printf("muldiv unit test: %d passed, %d failed\n", g_pass, g_fail);
    return g_fail ? EXIT_FAILURE : EXIT_SUCCESS;
}
