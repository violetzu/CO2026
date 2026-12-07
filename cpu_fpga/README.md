# 單元三：部署 RISC-V Single-Cycle CPU 到 FPGA（Arty A7-100T 移植版）

對應聯盟 F-04 官方教材「單元三：部署 RISC-V Single-Cycle CPU RTL FPGA」（投影片標題 *Get Your Lab CPU to Run C on FPGA*）。
官方範例使用 Digilent Nexys A7-100T。本資料夾把它改成可以在 **Arty A7-100T** 上執行，並改接 CO2026 **Lab3 的單週期 CPU**。
兩塊板子用的是同一顆 FPGA（xc7a100tcsg324-1）。

原始硬體與軟體來自陽明交大 CAS lab：github.com/nycu-caslab/CO2025 的 `CO-FPGA` 資料夾。
`TCM_wrapper.v`、`dual_port_dist_ram.v`、`uart_tx.v`、`uart_rx.v` 與 `sw/` 下的 C 程式維持官方原樣。

## 與官方版本的差異

| 項目 | 官方（Nexys A7-100T） | 本移植版（Arty A7-100T） |
|---|---|---|
| 重置鈕 | CPU_RESET（C12） | 紅色 RESET 鈕 ck_rst（C2） |
| UART | C4 / D4 | Arty 板上 USB-UART（A9 / D10），與燒錄共用同一條 USB 線 |
| 自我檢查顯示 | 七段顯示器 t01 / E01 / run / End | RGB LED LD0＋綠色 LED LD4~LD7（見下表） |
| 溫度感測器 | 有（I2C） | Arty 沒有，不使用 |
| 時脈 | clk_wiz IP，20 MHz | 直接例化 MMCM，10 MHz（不需產生 IP） |
| CPU 核心 | Lab4 PipelineCPU | Lab3 單週期 CPU（SingleCycleCPU_FPGA，介面相同） |

### LED 對照

| 官方七段 | 意義 | RGB LD0 | LD4~LD7 |
|---|---|---|---|
| t01 | 等待 sw 自我測試 | 藍 | 0010 |
| E01 | sw 寫入的資料錯誤（資料路徑有問題） | 紅 | 全亮閃爍 |
| run | 自我測試通過，執行 main | 綠 | 跑馬燈 |
| End | main 已結束 | 青（綠＋藍） | 全亮 |

## 資料夾內容

| 路徑 | 內容 |
|---|---|
| `hw/cpu_top_arty.v` | 頂層：CPU、4 KB 記憶體、UART、LED |
| `hw/SingleCycleCPU_FPGA.v` | **學生版**：由 Lab3 SingleCycleCPU.v 改成對外記憶體埠，需自行接線 |
| `hw/MEMORY_PRELOAD.mem` | 已編譯好的 hello.c，上電即執行 |
| `constraints/arty_a7_100t.xdc` | 腳位約束（已與 Digilent 官方 XDC 核對） |
| `sw/` | 官方 C 程式（hello.c、cpu_lib.c、linker script）與 Makefile |
| `sim/` | 整個系統的模擬（Icarus Verilog），會把 CPU 印出的文字顯示在終端機 |
| `build.tcl` | Vivado 一鍵建置（學生模組以 SystemVerilog 編譯，與 Lab3 的 Verilator 相容） |
| `tools/` | 在 Lab3／Lab4 資料夾執行 `bash /mnt/c/fpga_work/cpu_fpga/tools/print_regs.sh` 印出 32 個暫存器；`ripes2txt.py` 把 Ripes 機器碼轉成 TEST_INSTRUCTIONS.txt；`tests/` 是管線測試程式 |
| `pipeline/` | 延伸題：Lab4 Pipeline CPU 的 FPGA 頂層範本 `PipelineCPU_FPGA.v` |

## 學生要做的事

1. 完成 CO2026 Lab3（單週期 CPU），**同時做好 lui、slli**（Lab3 沒有要求，但這裡的 C 程式需要），並通過 Lab3 的測試。
2. 把 Lab3 的 11 個模組（PC、Adder、Mux2to1、Mux3to1、ShiftLeftOne、BranchComp、ALU、ALUCtrl、ImmGen、Control、Register）複製到 `hw/`。
   **不要**複製 InstructionMemory.v、DataMemory.v、SingleCycleCPU.v。
3. 打開 `hw/SingleCycleCPU_FPGA.v`，照 TODO 接線：接法和 Lab3 的 SingleCycleCPU.v 相同，只是記憶體改成對外的埠，並在 lbu 時輸出 `byteMask = 1`（lbu 與 lw 共用 opcode，記憶體會回傳補零後的一個位元組）。
4. 先用模擬確認：在 Ubuntu（WSL）視窗、`sim/` 資料夾執行 `bash run_sim.sh`（需要 Icarus Verilog；不要在 PowerShell 執行），應看到 HELLO WORLD 與費氏數列，最後一行為 `[TB] PASS`。
5. 用 Vivado 產生 bitstream 並燒錄。

## 建置與燒錄

1. 把整個資料夾放到**沒有中文、沒有空格**的路徑，例如 `C:\fpga_work\cpu_fpga`。
2. 開啟 Vivado 2025.2（圖形介面），在下方 **Tcl Console** 輸入：
   ```tcl
   cd C:/fpga_work/cpu_fpga
   source build.tcl
   ```
   約 5–15 分鐘，最後出現 `DONE: build/cpu_top_arty.bit`。
3. 左側 **PROGRAM AND DEBUG → Open Hardware Manager → Open Target → Auto Connect → Program Device**，按 Program。
4. 板子 RGB LED（LD0）亮綠燈、LD4~LD7 跑馬燈，代表 CPU 正在執行。
5. 開啟 Tera Term → Serial → Arty 的 COM 埠（USB Serial Port），Setup → Serial port 速率設 **115200**。
6. 按板子**右上角**的紅色 **RESET** 鈕（不是左上角的 PROG）。
7. Tera Term 出現 `Enter A to show intro:`，輸入大寫 `A`，會印出 HELLO WORLD 與費氏數列。

## 自己編譯 C 程式

```bash
cd sw
make CROSS=riscv64-unknown-elf-     # Ubuntu：sudo apt install gcc-riscv64-unknown-elf xxd
cp mem_preload.mem ../hw/MEMORY_PRELOAD.mem
```

用官方投影片方式自行編譯的 rv32i 工具鏈，直接執行 `make` 即可。
程式加記憶體上限為 4 KB，堆疊頂端在 0xCA0（見 `hello.ld`）。

## 延伸：Pipeline CPU（Lab4）

1. 另外複製一份平台（例如 `cpu_fpga_pipeline`），刪掉 `hw/SingleCycleCPU_FPGA.v`。
2. 把 Lab4 的模組（含各級管線暫存器、Forwarding_Unit、HazardDetection、Register）複製到 `hw/`。
3. 把 `pipeline/PipelineCPU_FPGA.v` 複製到 `hw/`，照 TODO 接線。
4. `build.tcl` 與 `sim/run_sim.sh` 看到 `hw/PipelineCPU_FPGA.v` 會自動改用 Pipeline CPU，其餘步驟相同。

