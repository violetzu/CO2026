#!/usr/bin/env bash
# ============================================================
# 用 Icarus Verilog 模擬整個系統，終端機會顯示 CPU 經 UART 印出的文字。
#   bash run_sim.sh     編譯 hw/ 裡所有 .v（平台檔＋你的模組）
#   hw/ 裡有 PipelineCPU_FPGA.v 時，自動改用 Pipeline CPU（定義 USE_PIPELINE）
# 成功時最後一行為「[TB] PASS」，約需 20~60 秒。
# 請在 Ubuntu（WSL）執行，不要在 PowerShell 執行。
# ============================================================
set -e
cd "$(dirname "$0")"
cp ../hw/MEMORY_PRELOAD.mem .
DEFS=""
if [ -f ../hw/PipelineCPU_FPGA.v ]; then
  DEFS="-DUSE_PIPELINE"
  echo "[run_sim] CPU: PipelineCPU_FPGA (pipeline)"
else
  echo "[run_sim] CPU: SingleCycleCPU_FPGA (single-cycle)"
fi
SRCS=$(ls ../hw/*.v)
iverilog -g2012 -DSIM -DCPU_CLK=4608000 $DEFS -s tb_cpu_top_arty -I ../hw -o build_sim tb_cpu_top_arty.v $SRCS
vvp build_sim | tr -d '\000'
