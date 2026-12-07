// tb_regs.cpp - run the CPU (SingleCycleCPU or PipelineCPU) and print all registers
// CPU_MODEL is set by print_regs.sh: VSingleCycleCPU (Lab3) or VPipelineCPU (Lab4)
#include <verilated.h>
#include <cstdio>
#ifndef CPU_MODEL
#define CPU_MODEL VSingleCycleCPU
#endif
#define STR2(x) #x
#define STR(x) STR2(x)
#include STR(CPU_MODEL.h)
static const char* abi[32] = {"zero","ra","sp","gp","tp","t0","t1","t2","s0","s1",
  "a0","a1","a2","a3","a4","a5","a6","a7","s2","s3","s4","s5","s6","s7","s8","s9",
  "s10","s11","t3","t4","t5","t6"};
int main(int argc, char** argv) {
  VerilatedContext* c = new VerilatedContext; c->commandArgs(argc, argv);
  CPU_MODEL* top = new CPU_MODEL{c};
  // same reset sequence as the official example_testbench.cpp
  top->clk = 0; top->start = 1; top->eval();
  top->clk = 1; top->start = 0; top->eval();
  top->clk = 0; top->start = 1; top->eval();
  top->clk = 1; top->start = 1; top->eval();
  for (int i = 0; i < 2000; i++) { top->clk = !top->clk; top->eval(); }
  for (int i = 0; i < 32; i++)
    printf("x%-2d %-4s = 0x%08x  (%d)\n", i, abi[i], (unsigned)top->r[i], (int)top->r[i]);
  delete top; return 0;
}
