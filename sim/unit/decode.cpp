#include "Vdecode.h"
#include "verilated.h"
#include "verilated_fst_c.h"

#include <cstdint>
#include <cstdio>
#include <cstdlib>

enum AluOp : uint8_t {
    ALU_ADD  = 0b0000,
    ALU_SUB  = 0b1000,
    ALU_SRL  = 0b0101,
    ALU_SRA  = 0b1101,
    ALU_PASS = 0b1111,
};

enum RdSrc : uint8_t {
    RD_ALU = 0,
    RD_MEM = 1,
    RD_PC4 = 2,
};

// Matches packed ctrl_t layout (MSB -> LSB)
struct Ctrl {
    uint8_t aluop, rdsrc;
    bool    usepc, useimm, regwe, load, store, branch, jal, jalr, ebreak;

    static Ctrl unpack(uint16_t raw)
    {
        return {
            static_cast<uint8_t>((raw >> 11) & 0xf),
            static_cast<uint8_t>((raw >> 9) & 0x3),
            static_cast<bool>((raw >> 8) & 1),
            static_cast<bool>((raw >> 7) & 1),
            static_cast<bool>((raw >> 6) & 1),
            static_cast<bool>((raw >> 5) & 1),
            static_cast<bool>((raw >> 4) & 1),
            static_cast<bool>((raw >> 3) & 1),
            static_cast<bool>((raw >> 2) & 1),
            static_cast<bool>((raw >> 1) & 1),
            static_cast<bool>((raw >> 0) & 1),
        };
    }
};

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

static Ctrl eval_inst(Vdecode *dut, VerilatedFstC *tfp, uint32_t inst)
{
    dut->inst = inst;
    dut->eval();
    tfp->dump(g_time++);
    return Ctrl::unpack(dut->ctrl);
}

int main(int argc, char **argv)
{
    Verilated::commandArgs(argc, argv);
    Verilated::traceEverOn(true);

    Vdecode       dut;
    VerilatedFstC tfp;
    dut.trace(&tfp, 5);
    tfp.open("build/unit_decode/wave.fst");

    // addi x1, x2, -1  (0xfff10093)
    auto c = eval_inst(&dut, &tfp, 0xfff10093u);
    check("ADDI_NEG", dut.rd == 1 && dut.rs1 == 2 && dut.imm == 0xffffffffu &&
                          c.aluop == ALU_ADD && c.useimm && c.regwe);

    // srai x3, x4, 5   (0x40525193)
    c = eval_inst(&dut, &tfp, 0x40525193u);
    check("SRAI", dut.rd == 3 && dut.rs1 == 4 && c.aluop == ALU_SRA && c.useimm);

    // sub x5, x6, x7   (0x407302b3)
    c = eval_inst(&dut, &tfp, 0x407302b3u);
    check("SUB", dut.rd == 5 && dut.rs1 == 6 && dut.rs2 == 7 &&
                     c.aluop == ALU_SUB && !c.useimm && c.regwe);

    // lui x10, 0x12345 (0x12345537)
    c = eval_inst(&dut, &tfp, 0x12345537u);
    check("LUI", dut.rd == 10 && dut.imm == 0x12345000u && c.aluop == ALU_PASS && c.regwe);

    // sw x2, -4(x1)    (0xfe20ae23)
    c = eval_inst(&dut, &tfp, 0xfe20ae23u);
    check("SW", dut.rs1 == 1 && dut.rs2 == 2 && dut.imm == 0xfffffffcu && c.store && !c.regwe);

    // lw x3, 8(x1)     (0x0080a183)
    c = eval_inst(&dut, &tfp, 0x0080a183u);
    check("LW", dut.rd == 3 && dut.rs1 == 1 && dut.imm == 8 &&
                    c.load && c.rdsrc == RD_MEM && c.regwe);

    // beq x1, x2, -8   (0xfe208ce3)
    c = eval_inst(&dut, &tfp, 0xfe208ce3u);
    check("BEQ_NEG", dut.rs1 == 1 && dut.rs2 == 2 && dut.imm == 0xfffffff8u &&
                         c.branch && c.usepc && !c.regwe);

    // jal x1, -4       (0xffdff0ef)
    c = eval_inst(&dut, &tfp, 0xffdff0efu);
    check("JAL_NEG", dut.rd == 1 && dut.imm == 0xfffffffcu &&
                         c.jal && c.rdsrc == RD_PC4 && c.regwe);

    // ebreak           (0x00100073)
    c = eval_inst(&dut, &tfp, 0x00100073u);
    check("EBREAK", c.ebreak && !c.regwe && !c.store);

    tfp.close();
    std::printf("decode unit test: %d passed, %d failed\n", g_pass, g_fail);
    return g_fail ? EXIT_FAILURE : EXIT_SUCCESS;
}
