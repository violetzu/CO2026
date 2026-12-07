#!/bin/bash
# ============================================================
# print_regs.sh - run your Lab3 / Lab4 CPU and print x0..x31 at the end
# Usage (inside your Lab3 or Lab4 folder):
#   bash /mnt/c/fpga_work/cpu_fpga/tools/print_regs.sh
# It reads TEST_INSTRUCTIONS.txt from the current folder.
# Uses PipelineCPU.v if it exists (Lab4), otherwise SingleCycleCPU.v (Lab3).
# ============================================================
set -e
TOOLS=$(cd "$(dirname "$0")"; pwd)
if [ -f PipelineCPU.v ]; then TOPV=PipelineCPU; else TOPV=SingleCycleCPU; fi
echo "[print_regs] CPU: $TOPV"
rm -rf obj_regs
verilator -Wno-fatal -Wno-UNUSEDSIGNAL --cc $TOPV.v --exe "$TOOLS/tb_regs.cpp" \
          -CFLAGS -DCPU_MODEL=V$TOPV --Mdir obj_regs -o print_regs >/dev/null
make -s -C obj_regs -f V$TOPV.mk print_regs >/dev/null
./obj_regs/print_regs
