#include "Valu.h"
#include "verilated.h"
#include "verilated_fst_c.h"

#include <cstdint>
#include <cstdio>
#include <cstdlib>

enum AluOp : uint8_t {
    ALU_ADD    = 0b0000,
    ALU_SUB    = 0b1000,
    ALU_SLL    = 0b0001,
    ALU_SLT    = 0b0010,
    ALU_SLTU   = 0b0011,
    ALU_XOR    = 0b0100,
    ALU_SRL    = 0b0101,
    ALU_SRA    = 0b1101,
    ALU_OR     = 0b0110,
    ALU_AND    = 0b0111,
    ALU_COPY_B = 0b1111,
};

static int      g_pass = 0;
static int      g_fail = 0;
static uint64_t g_time = 0;

static void check(Valu *dut, VerilatedFstC *tfp, const char *name,
                  uint32_t a, uint32_t b, AluOp op, uint32_t expect)
{
    dut->a  = a;
    dut->b  = b;
    dut->op = op;
    dut->eval();
    tfp->dump(g_time++);

    if (dut->result == expect) {
        g_pass++;
    } else {
        g_fail++;
        std::printf("[FAIL] %-12s a=0x%08x b=0x%08x op=%u got=0x%08x expect=0x%08x\n",
                    name, a, b, op, dut->result, expect);
    }
}

int main(int argc, char **argv)
{
    Verilated::commandArgs(argc, argv);
    Verilated::traceEverOn(true);

    Valu          dut;
    VerilatedFstC tfp;
    dut.trace(&tfp, 5);
    tfp.open("build/unit_alu/wave.fst");

    check(&dut, &tfp, "ADD", 10, 20, ALU_ADD, 30);
    check(&dut, &tfp, "ADD_OVF", 0xffffffffu, 1, ALU_ADD, 0);
    check(&dut, &tfp, "SUB", 10, 20, ALU_SUB, 0xfffffff6u);
    check(&dut, &tfp, "SLL", 0x00000001u, 4, ALU_SLL, 0x00000010u);
    check(&dut, &tfp, "SLL_MASK", 0x00000001u, 36, ALU_SLL, 0x00000010u);
    check(&dut, &tfp, "SLT_NEG", 0xffffffffu, 1, ALU_SLT, 1);
    check(&dut, &tfp, "SLT_POS", 1, 0xffffffffu, ALU_SLT, 0);
    check(&dut, &tfp, "SLTU_NEG", 0xffffffffu, 1, ALU_SLTU, 0);
    check(&dut, &tfp, "SLTU_POS", 1, 0xffffffffu, ALU_SLTU, 1);
    check(&dut, &tfp, "XOR", 0x0f0f0f0fu, 0x00ff00ffu, ALU_XOR, 0x0ff00ff0u);
    check(&dut, &tfp, "SRL", 0x80000000u, 4, ALU_SRL, 0x08000000u);
    check(&dut, &tfp, "SRA_NEG", 0x80000000u, 4, ALU_SRA, 0xf8000000u);
    check(&dut, &tfp, "SRA_POS", 0x40000000u, 4, ALU_SRA, 0x04000000u);
    check(&dut, &tfp, "OR", 0x0f000000u, 0x00f00000u, ALU_OR, 0x0ff00000u);
    check(&dut, &tfp, "AND", 0x0ff00000u, 0x00ff0000u, ALU_AND, 0x00f00000u);
    check(&dut, &tfp, "COPY_B", 0x12345678u, 0xdeadbeefu, ALU_COPY_B, 0xdeadbeefu);

    tfp.close();
    std::printf("alu unit test: %d passed, %d failed\n", g_pass, g_fail);
    return g_fail ? EXIT_FAILURE : EXIT_SUCCESS;
}
