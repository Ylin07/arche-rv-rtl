#include "Vmuldiv.h"
#include "verilated.h"
#include "verilated_fst_c.h"

#include <cstdint>
#include <cstdio>
#include <cstdlib>

static int      g_pass = 0;
static int      g_fail = 0;
static uint64_t g_time = 0;

static void check_mul(Vmuldiv *dut, VerilatedFstC *tfp, const char *name, uint8_t f3,
                      uint32_t a, uint32_t b, uint32_t expect)
{
    dut->funct3 = f3;
    dut->a      = a;
    dut->b      = b;
    dut->eval();
    tfp->dump(g_time++);

    if (dut->result == expect) {
        g_pass++;
    } else {
        g_fail++;
        std::printf("[FAIL] %-14s got=0x%08x expect=0x%08x\n", name, dut->result, expect);
    }
}

int main(int argc, char **argv)
{
    Verilated::commandArgs(argc, argv);
    Verilated::traceEverOn(true);

    Vmuldiv       dut;
    VerilatedFstC tfp;
    dut.trace(&tfp, 5);
    tfp.open("build/unit_muldiv/wave.fst");

    check_mul(&dut, &tfp, "MUL", 0, 6, 7, 42);
    check_mul(&dut, &tfp, "MUL_NEG", 0, 0xfffffffau, 7, 0xffffffd6u);
    check_mul(&dut, &tfp, "MULH_SS", 1, 0xffffffffu, 0xffffffffu, 0);
    check_mul(&dut, &tfp, "MULH_NEG", 1, 0x80000000u, 2, 0xffffffffu);
    check_mul(&dut, &tfp, "MULHSU", 2, 0xffffffffu, 0xffffffffu, 0xffffffffu);
    check_mul(&dut, &tfp, "MULHU", 3, 0xffffffffu, 0xffffffffu, 0xfffffffeu);

    tfp.close();
    std::printf("muldiv unit test: %d passed, %d failed\n", g_pass, g_fail);
    return g_fail ? EXIT_FAILURE : EXIT_SUCCESS;
}
