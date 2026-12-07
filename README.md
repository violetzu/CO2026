# RISC-V CPU 實作與 FPGA 部署（東海大學 計算機組織 F-04）

東海大學資工系「計算機組織」F-04 RISC-V Pipeline CPU 實驗教材。
以陽明交大 [CO2026](https://github.com/nycu-caslab/CO2026) 的 Lab3（單週期 CPU）為基礎，把完成的 CPU 部署到 Digilent Arty A7-100T FPGA，執行 C 程式並透過 UART 印出 HELLO WORLD；延伸題改用 Lab4 的五級管線 CPU。

## 內容

| 資料夾 | 說明 |
|---|---|
| [`tutorial/`](tutorial/) | 完整教學：[Markdown 版](tutorial/RISC-V_CPU_FPGA_完整教學.md)（可直接在 GitHub 閱讀）與 Word 版（`.docx`），含 Ripes、Lab3、FPGA 平台、Vivado、燒錄、Tera Term、Pipeline 延伸 |
| [`cpu_fpga/`](cpu_fpga/) | FPGA 平台範本（Arty A7-100T）：完成 Lab3 後，把自己的模組複製到 `cpu_fpga/hw/`，依 `SingleCycleCPU_FPGA.v` 的 TODO 接線，再用 `build.tcl` 產生 bitstream |
| [`nycu_original/`](nycu_original/) | 陽明交大 CO2026 原始實驗（Lab0～Lab5），未修改 |

## 流程概覽

1. **環境**：Windows + WSL2（Ubuntu 24.04），安裝 Verilator 5.x、Icarus Verilog、GTKWave
2. **Ripes**：用 [ripes.dk](https://ripes.dk/) 認識單週期／管線 CPU，並產生測試程式
3. **Lab3**：完成單週期 CPU（含 FPGA 上 C 程式需要的 lui、slli）
4. **FPGA 平台**：模組複製到 `cpu_fpga/hw/`，`sim/run_sim.sh` 模擬通過
5. **Vivado 2025.2**（ML Standard，免費）：`source build.tcl` 建置、燒錄
6. **Tera Term**：115200 baud，看到 HELLO WORLD 即完成
7. **延伸**：Lab4 Pipeline CPU，同一個平台自動偵測 `PipelineCPU_FPGA.v`

詳細步驟見 [tutorial/RISC-V_CPU_FPGA_完整教學.md](tutorial/RISC-V_CPU_FPGA_完整教學.md)。

## 相關資源

- 課程雲端（安裝檔、原始參考教材）：<https://drive.google.com/drive/folders/1Gvidqu4_A1oPjXal06ZeyBTrnEQH-w8V?usp=sharing>
- 陽明交大 計算機組織（CS10014）課程網頁：<https://people.cs.nycu.edu.tw/~ttyeh/course/2026_Spring/CS10014/outline.html>
- 陽明交大 CO2026 原始 repo：<https://github.com/nycu-caslab/CO2026>

## 來源

- `nycu_original/`：National Yang Ming Chiao Tung University, Computer Organization 2026（nycu-caslab/CO2026）
- `cpu_fpga/`：改寫自 F-04 官方單元三 FPGA 平台，移植到 Arty A7-100T
