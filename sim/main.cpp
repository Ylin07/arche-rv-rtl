#include "Vtop.h"
#include "verilated.h"
#include "verilated_fst_c.h"

#include <cstdint>
#include <cstdio>
#include <cstdlib>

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

    constexpr uint64_t MAX_CYCLES      = 100000;
    uint64_t           cycles          = 0;
    uint32_t           last_store_addr = 0;
    uint32_t           last_store_val  = 0;

    while (cycles < MAX_CYCLES) {
        dut.clk = 0;
        dut.eval();
        tfp.dump(sim_time++);

        if (dut.ebreak) {
            std::printf("EBREAK at pc=0x%08x after %lu cycles (last store: [0x%08x] = %u)\n",
                        dut.imem_addr, cycles, last_store_addr, last_store_val);
            tfp.close();
            return EXIT_SUCCESS;
        }

        if (dut.dmem_wstrb) {
            last_store_addr = dut.dmem_addr;
            last_store_val  = dut.dmem_wdata;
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
