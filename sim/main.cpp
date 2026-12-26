#include "Vtop.h"
#include "verilated.h"
#include "verilated_fst_c.h"

#include <cstdint>
#include <cstdio>
#include <cstdlib>

static constexpr uint32_t TOHOST_ADDR = 0x80001000u;

int main(int argc, char **argv)
{
    Verilated::commandArgs(argc, argv);
    Verilated::traceEverOn(true);

    Vtop          dut;
    VerilatedFstC tfp;
    dut.trace(&tfp, 5);
    tfp.open("build/sim/wave.fst");

    uint64_t sim_time = 0;
    auto     tick     = [&]() {
        dut.clk = 0;
        dut.eval();
        tfp.dump(sim_time++);

        dut.clk = 1;
        dut.eval();
        tfp.dump(sim_time++);
    };

    // Reset for 2 cycles
    dut.rst = 1;
    tick();
    tick();
    dut.rst = 0;

    constexpr uint64_t MAX_CYCLES = 100000;
    uint64_t           cycles     = 0;
    uint32_t           tohost     = 0;

    while (cycles < MAX_CYCLES) {
        dut.clk = 0;
        dut.eval();
        tfp.dump(sim_time++);

        if (dut.dmem_wstrb && dut.dmem_addr == TOHOST_ADDR) {
            tohost = dut.dmem_wdata;
        }

        if (dut.ebreak) {
            tfp.close();
            if (tohost == 1) {
                std::printf("PASS (%lu cycles)\n", cycles);
                return EXIT_SUCCESS;
            }
            std::printf("FAIL (tohost=%u, test=%u, pc=0x%08x, cycles=%lu)\n",
                        tohost, tohost >> 1, dut.imem_addr, cycles);
            return EXIT_FAILURE;
        }

        dut.clk = 1;
        dut.eval();
        tfp.dump(sim_time++);
        cycles++;
    }

    std::printf("TIMEOUT after %lu cycles (pc=0x%08x)\n", cycles, dut.imem_addr);
    tfp.close();
    return EXIT_FAILURE;
}
