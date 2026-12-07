# RISC-V 單週期 CPU 實作與 FPGA 部署：完整教學

對應：東海大學資工系「計算機組織」／F-04 RISC-V Pipeline CPU 設計
硬體：Digilent Arty A7-100T（xc7a100tcsg324-1）
實驗來源：CO2026 Lab3（github.com/nycu-caslab/CO2026）、官方單元三 FPGA 平台（Arty A7 移植版）
課程雲端（教材、安裝檔）：<https://drive.google.com/drive/folders/1Gvidqu4_A1oPjXal06ZeyBTrnEQH-w8V?usp=sharing>
補充資料：[陽明交大 計算機組織 課程網頁](https://people.cs.nycu.edu.tw/~ttyeh/course/2026_Spring/CS10014/outline.html)（投影片、Lab 影片、參考資料，見第 13 節）

**本教學的做法**：在 Lab3 階段就直接寫出 FPGA 需要的版本（除了 Lab3 的 20 個指令，也一併做好 C 程式會用到的 lbu、lui、slli）。完成後同一批模組直接複製到 FPGA 平台，不用再修改，只需要另外寫一個對外接記憶體的頂層 `SingleCycleCPU_FPGA.v`。

## 目錄

1. [整體流程](#1-整體流程)
2. [安裝模擬環境（WSL2 + Ubuntu）](#2-安裝模擬環境wsl2--ubuntu)
3. [認識 Ripes：看懂 CPU、產生測試程式、對答案](#3-認識-ripes看懂-cpu產生測試程式對答案)
4. [第一部分：完成 Lab3 單週期 CPU](#4-第一部分完成-lab3-單週期-cpu)
5. [第二部分：移植到 FPGA 平台](#5-第二部分移植到-fpga-平台)
6. [安裝 Vivado 2025.2](#6-安裝-vivado-20252)
7. [用 Vivado 產生燒錄檔](#7-用-vivado-產生燒錄檔)
8. [燒錄到板子並檢查燈號](#8-燒錄到板子並檢查燈號)
9. [安裝 Tera Term 並連線驗收](#9-安裝-tera-term-並連線驗收)
10. [延伸：Pipeline CPU（Lab4）上 FPGA](#10-延伸pipeline-cpulab4上-fpga)
11. [驗收標準](#11-驗收標準)
12. [常見問題](#12-常見問題)
13. [參考資源](#13-參考資源)

---

## 1. 整體流程

| 階段 | 在哪裡做 | 做什麼 | 檢查點 |
|---|---|---|---|
| 環境安裝 | WSL（Ubuntu） | 安裝 Verilator、Icarus Verilog 等工具 | `verilator --version` 為 5.x |
| 認識 Ripes | 瀏覽器（ripes.dk）或 Windows 版 Ripes | 設定處理器與暫存器初值，寫程式、看機器碼 | Ripes 能執行範本程式 |
| 第一部分 | WSL（Ubuntu） | 完成 Lab3 的模組（含 lui、slli）並接線 | `make` 後暫存器 t0=7、t1=10、s0=163、sp=128 |
| 第二部分 | WSL（Ubuntu） | 把 11 個模組複製到 cpu_fpga，寫 SingleCycleCPU_FPGA.v | `bash run_sim.sh` 最後一行 `[TB] PASS` |
| 建置 | Windows（Vivado） | 執行 `build.tcl` 產生 bitstream | `DONE: build/cpu_top_arty.bit` |
| 燒錄 | Windows（Vivado） | Hardware Manager → Program Device | 板子 RGB LED 綠燈、LD4–LD7 跑馬燈 |
| 驗收 | Windows（Tera Term） | 按 RESET、輸入 A | 印出 HELLO WORLD 與 Fib 2–8 |
| 延伸（選做） | WSL＋Vivado | Lab4 Pipeline CPU，用同一個平台上板 | 管線測試程式結果正確、`[TB] PASS`、HELLO WORLD |

**資料夾安排（建議）**

| 位置 | 用途 |
|---|---|
| WSL 家目錄 `~/lab3`、`~/lab4` | Lab3／Lab4 作業資料夾（只在 WSL 用） |
| Windows `C:\fpga_work\cpu_fpga`（WSL 中為 `/mnt/c/fpga_work/cpu_fpga`） | FPGA 平台。**一定要放在 Windows 磁碟**，WSL 模擬和 Vivado 建置才能用同一份檔案；路徑不能有中文或空格 |

---

## 2. 安裝模擬環境（WSL2 + Ubuntu）

### 2.1 安裝 Ubuntu 24.04

用「系統管理員」開啟 PowerShell：

```powershell
wsl --install -d Ubuntu-24.04
```

完成後重新開機，依提示設定 Ubuntu 帳號與密碼。

> **一定要用 Ubuntu 24.04，不要用 22.04。**
> Ubuntu 22.04 用 apt 裝到的 Verilator 是 4.038，但 Lab3 的 testbench 用了 `VerilatedContext`，需要 Verilator 4.200 以上，`make` 會編譯失敗。Ubuntu 24.04 裝到的是 5.020，可以直接使用。
> 已經裝了 22.04 的話，可以另外安裝 24.04（兩者可並存），或照官方 Lab0 從原始碼編譯 Verilator。

### 2.2 更新套件清單並安裝工具

```bash
sudo apt update
sudo apt install -y verilator iverilog make g++ git python3 gtkwave
```

| 工具 | 用途 |
|---|---|
| verilator | 把 Verilog 轉成 C++ 模擬程式，Lab3 的 `make` 測試靠它 |
| iverilog | Icarus Verilog，第二部分 `run_sim.sh` 模擬整個 FPGA 系統用 |
| make、g++ | 編譯 Verilator 產生的模擬程式 |
| git | 下載 CO2026 實驗 |
| gtkwave | 看波形除錯（選用） |

### 2.3 確認版本

```bash
verilator --version      # 要是 Verilator 5.x（4.200 以上）
iverilog -V | head -1    # 有版本號即可
make --version
g++ --version
python3 --version
command -v gtkwave       # 顯示 /usr/bin/gtkwave 代表找得到
```

![確認版本](images/env_versions.png)

`iverilog -V` 後面那兩行 `Unable to get version` 是正常的，可以忽略。最後一行是下一步（2.4）放好 cpu_fpga 後的確認。

### 2.4 放置 FPGA 平台 cpu_fpga

從[課程雲端 FPGA 資料夾](https://drive.google.com/drive/folders/1Gvidqu4_A1oPjXal06ZeyBTrnEQH-w8V?usp=sharing)下載 `cpu_fpga.zip`，解壓縮到 `C:\fpga_work\`，得到 `C:\fpga_work\cpu_fpga`（路徑不能有中文或空格）。第一部分會用到裡面的 `tools/`（`print_regs.sh` 印暫存器、`ripes2txt.py` 轉換 Ripes 機器碼、`tests/` 管線測試程式），第二部分會用到整個平台。

在 WSL 中確認：

```bash
ls /mnt/c/fpga_work/cpu_fpga
# README.md  build.tcl  constraints  hw  tools  pipeline  sim  sw
```

---

## 3. 認識 Ripes：看懂 CPU、產生測試程式、對答案

[Ripes](https://github.com/mortbopet/Ripes) 是一個圖形化的 RISC-V 模擬器。CO2026 的 Lab 用它做三件事：

| 用途 | 說明 |
|---|---|
| 看懂 CPU 怎麼運作 | 一個時脈一個時脈執行，看指令在資料路徑（單週期或五級管線）中流動 |
| 產生測試程式 | 寫組合語言，Ripes 會組譯成機器碼，再轉成 `TEST_INSTRUCTIONS.txt` |
| 對答案 | Ripes 跑完的暫存器值，就是你的 CPU 應該跑出的正確答案 |

> Ripes 不會產生 Verilog。CPU 的 .v 檔都要自己寫（第 4 節），Ripes 只用來理解與驗證。

### 3.1 開啟 Ripes（網頁版或下載版擇一）

**方法 A：網頁版（建議，免安裝）**

用 Chrome 或 Edge 開啟 <https://ripes.dk/>，等它載入完成（第一次需要幾秒到幾十秒），就是和下載版相同的介面。電腦教室不能安裝軟體時，用這個最方便。

- 瀏覽器要允許 JavaScript。
- 重新整理或關閉分頁後，寫好的程式與處理器設定可能會不見：寫好的組合語言記得另外存一份文字檔，重新開啟後也要再確認 3.2 的設定。

**方法 B：下載 Windows 版**

1. 到 Ripes 的 GitHub 發佈頁面：<https://github.com/mortbopet/Ripes/releases>
2. 在最新版本的 Assets 中下載 Windows 版（檔名包含 `win-x86_64` 的 `.zip`）。
3. 解壓縮後執行 `Ripes.exe`，不需要安裝。

![Ripes 下載頁](images/ripes_download.png)

兩種版本的操作完全相同，以下截圖以下載版為例。

### 3.2 設定處理器與暫存器初值

點左上角的處理器圖示（Change Processor），出現 Select Processor 視窗：

![Ripes 選擇處理器](images/ripes_select_processor.png)

圖中編號對應下面的步驟：

1. 選 **RISC-V → 32-bit → Single-cycle processor**（做 Lab4 時改選 **5-stage processor**）。
2. **ISA Exts** 的 M、C 都取消勾選，讓 Ripes 只接受 RV32I 指令，和我們的 CPU 一致。
3. **Register initialization**：只留 `x2 (sp) = 0x80`，其他項目（例如 `x3 (gp)`）按紅色 X 刪掉。
   我們的 Register.v 重置後 sp = 128（0x80）、其他暫存器都是 0，Ripes 的初值要一樣，答案才對得起來。
4. 按 OK。

### 3.3 輸入範例程式，認識介面

先用 CO2026 README 裡的三行範例來熟悉 Ripes。在左邊 Source code 區域（Input type 選 Assembly）貼上：

```asm
addi t2, zero, 20
jalr ra, 0(t2)
addi t0, zero, 1
```

這支程式先把 t2 設成 20，再用 `jalr` 跳到位址 20（0x14），並把返回位址存進 ra。貼上後 Ripes 會自動組譯，畫面如下：

![Ripes 編輯器](images/ripes_editor.png)

| 編號 | 區域 | 做什麼 |
|---|---|---|
| ① | 處理器圖示 | 開啟 Select Processor（第 3.2 節） |
| ② | 工具列 | 由左到右：重置、倒退一個時脈、**執行一個時脈**（▶\|）、連續執行、執行速度、直接執行到結束（▶▶） |
| ③ | Source code | 寫或貼上組合語言 |
| ④ | Executable code | Ripes 自動組譯出的機器碼，第 3.5 節出題時要複製這裡 |
| ⑤ | View mode | **Binary** 顯示 32 位元二進位；**Disassembled** 顯示十六進位與反組譯 |
| ⑥ | Registers | 執行後的暫存器值（Display type 可切換 Hex／Signed） |
| ⑦ | Processor 分頁 | 看資料路徑上每條線的值，對照第 4.2 節的架構圖 |
| ⑧ | 狀態列 | 目前的處理器與 ISA，應為 `Single-cycle processor`、`RV32I` |

組合語言有錯時，該行會標紅，滑鼠移上去可以看錯誤原因。

### 3.4 逐步執行，看單週期 CPU 怎麼運作

切到 **Processor** 分頁（⑦），按工具列的「執行一個時脈」（▶|），每按一次執行一條指令：

**第 1 個時脈之後**：`addi t2, zero, 20` 執行完，t2 = 0x14（20）。資料路徑上方顯示下一條要執行的 `jalr x1 x7 0`，右下 Instruction memory 的圓點也移到 0x4。

![Ripes 單週期 第 1 個時脈](images/ripes_single_cycle1.png)

**第 2 個時脈之後**：`jalr ra, 0(t2)` 把 PC+4 = 8 存進 ra，並跳到 t2 = 0x14。範例只有三行，0x14 沒有指令，所以程式結束（執行按鈕變灰），第三行 `addi t0, zero, 1` 被跳過，t0 仍是 0。

![Ripes 單週期 第 2 個時脈](images/ripes_single_cycle2.png)

右下 Execution info 的 Cycles、Instrs. retired 都是 2、CPI = 1：單週期 CPU 每個時脈完成一條指令。

### 3.5 用 Ripes 出題，測試自己的 CPU

> 這一節要等第 4 節把 CPU 寫完（`~/lab3` 也建立好）之後才用得到，第一次閱讀可以先看懂流程。

#### 為什麼要做這一步

Ripes 和你寫的 Verilog CPU 都能執行 RISC-V 程式。讓兩者**執行同一支程式**，Ripes 跑出的暫存器值就是標準答案，你的 CPU 跑出的結果和它一樣，才代表 CPU 寫對了。

問題是兩邊「吃」的格式不同：

| | 讀什麼 | 格式 |
|---|---|---|
| Ripes | 組合語言 | `addi t2, zero, 20` |
| Lab3／Lab4 的 testbench | `TEST_INSTRUCTIONS.txt` | 機器碼，**每行 8 位元、每個指令拆成 4 行、高位元組在前，最後一行是空行** |

所以要把 Ripes 組譯出的機器碼**複製出來、轉成 `TEST_INSTRUCTIONS.txt`**，再交給你的 CPU 執行。一個指令 32 位元要拆成 4 行，手動拆很容易出錯，cpu_fpga 附了轉換工具 `ripes2txt.py`。

整個流程：

| 步驟 | 在哪裡 | 做什麼 | 得到什麼 |
|---|---|---|---|
| 1 | Ripes | 寫組合語言、執行到結束 | 標準答案（右邊 Registers） |
| 2 | Ripes | 複製中間的機器碼 | 剪貼簿裡的機器碼 |
| 3 | WSL | 貼到 `ripes.txt` | 機器碼文字檔 |
| 4 | WSL | `ripes2txt.py` 轉換 | `TEST_INSTRUCTIONS.txt` |
| 5 | WSL | `make`、`print_regs.sh` | 你的 CPU 跑出的暫存器 |
| 6 | 兩邊對照 | 逐個比對暫存器 | 一樣＝正確；不同＝找錯 |

#### 什麼時候需要

- **不需要**：只跑 Lab3 範本附的測試（範本已經附了 `TEST_INSTRUCTIONS.txt`），或第 10.7 節的管線測試程式（已附轉好的 `.txt`）。
- **需要**：想自己出題，例如確認 lui、slli、某個分支指令、或某種指令組合有沒有寫對。範本程式只用到 20 個指令中的一部分，**建議每個指令至少自己測過一次**。

#### 完整範例：測試 lui、slli、sub、slt

**步驟 1：在 Ripes 寫程式並執行**

先照 3.2 設好處理器（Single-cycle、RV32I、只留 sp = 0x80），把左邊 Source code 的內容換成：

```asm
lui  t0, 0x12345
addi t0, t0, 0x678
slli t1, t0, 4
sub  t2, t1, t0
slt  t3, t0, t1
```

按工具列的「直接執行到結束」（▶▶），或一直按「執行一個時脈」直到執行鈕變灰。右邊 Registers 應該是：

| 暫存器 | 值 | 為什麼 |
|---|---|---|
| t0 | 0x12345678 | lui 放入 0x12345000，再加 0x678 |
| t1 | 0x23456780 | t0 左移 4 位 |
| t2 | 0x11111108 | t1 − t0 |
| t3 | 0x00000001 | t0 < t1，所以為 1 |
| sp | 0x00000080 | 初值，沒被改 |

把這張表記下來（或截圖），這就是標準答案。

**步驟 2：複製機器碼**

切回 Editor，View mode 選 Binary。在**中間** Executable code 區域（3.3 節圖中的 ④）點一下，按 `Ctrl+A` 全選、`Ctrl+C` 複製。

> 要複製的是中間的機器碼，**不是**左邊的組合語言。複製到的內容會包含位址、十六進位等欄位，沒關係，轉換工具會自動挑出每一行的機器碼。

**步驟 3：貼到 WSL 的文字檔**

```bash
cd ~/lab3
cp TEST_INSTRUCTIONS.txt TEST_official.txt   # 先備份範本原本的測試程式（只要做一次）
nano ripes.txt
```

在 nano 裡按滑鼠右鍵或 `Ctrl+Shift+V` 貼上，`Ctrl+O` → Enter 存檔，`Ctrl+X` 離開。

貼上的內容大致像這樣（欄位可能不同，每行有一個 32 位元二進位或 8 位數十六進位即可）：

```
0:	123452b7	00010010001101000101001010110111
4:	67828293	01100111100000101000001010010011
8:	00429313	00000000010000101001001100010011
c:	405303b3	01000000010100110000001110110011
10:	0062ae33	00000000011000101010111000110011
```

**步驟 4：轉成 TEST_INSTRUCTIONS.txt**

```bash
python3 /mnt/c/fpga_work/cpu_fpga/tools/ripes2txt.py ripes.txt > TEST_INSTRUCTIONS.txt
```

畫面顯示 `轉換完成：5 個指令`。指令數要和你寫的行數一樣（偽指令例如 `li` 可能會變成 2 個指令）。

打開看前 8 行，就是前兩個指令 `123452b7`、`67828293` 各拆成 4 行：

```
00010010
00110100
01010010
10110111
01100111
10000010
10000010
10010011
```

**步驟 5：讓你的 CPU 執行**

```bash
make
bash /mnt/c/fpga_work/cpu_fpga/tools/print_regs.sh
```

`make` 最後的 PASS 只代表模擬跑得起來；答案要看 `print_regs.sh` 印出的暫存器：

```
[print_regs] CPU: SingleCycleCPU
x2  sp   = 0x00000080  (128)
x5  t0   = 0x12345678  (305419896)
x6  t1   = 0x23456780  (591751040)
x7  t2   = 0x11111108  (286331144)
x28 t3   = 0x00000001  (1)
```

**步驟 6：比對**

把 `print_regs.sh` 的結果和步驟 1 的標準答案逐個對照。**32 個暫存器全部一樣**，這支程式就通過了。

#### 結果不一樣時怎麼找錯

1. **找出第一個錯的暫存器**，看是哪一條指令寫入它（例如 t1 錯，就是 `slli t1, t0, 4`）。
2. **確認它的來源對不對**：t1 用到 t0，如果 t0 已經錯了，要往前找寫 t0 的指令。
3. **在 Ripes 一步一步執行**到那條指令，切到 Processor 分頁，看 ALU 的兩個輸入、立即值、寫回的值。
4. **對照你的 CPU**：用 GTKWave 開 `waveform.vcd`，找到同一條指令（看 PC 的值），比較同樣的訊號。哪個訊號開始不同，就是哪個模組有問題：

| 錯在哪 | 優先檢查 |
|---|---|
| 立即值不對 | ImmGen.v（該指令格式的位元順序） |
| ALU 結果不對 | ALUCtrl.v（ALUctl 選錯）、ALU.v |
| 跳到錯的位址 | Control.v 的 PCSel、ImmGen.v 的 B／J 格式 |
| 該寫的暫存器沒寫、或寫成別的值 | Control.v 的 regWrite、memtoReg |

#### 注意事項

- 測完想恢復範本的測試：`cp TEST_official.txt TEST_INSTRUCTIONS.txt`。
- 指令記憶體只有 128 bytes，**一支程式最多 32 個指令**。
- 資料記憶體也只有 128 bytes，lw／sw 的位址要在 0～127 之間（用 sp 往下算最安全，例如 `sw t0, -4(sp)`）。
- 程式最後的指令執行完後，Ripes 會停下來；你的 CPU 會繼續往後抓到空指令（0），不影響暫存器結果。
- Ripes 的暫存器初值一定要照 3.2 設定，否則兩邊起點不同，答案對不起來。

---

## 4. 第一部分：完成 Lab3 單週期 CPU

### 4.1 取得 Lab3 範本

二選一：

**方法 A：直接從 GitHub 下載**

```bash
cd ~
git clone https://github.com/nycu-caslab/CO2026.git
cp -r ~/CO2026/Lab3/lab3_template ~/lab3
```

**方法 B：已經在 Windows 下載好 CO2026 壓縮檔**（路徑依實際位置修改）

```bash
cp -r "/mnt/c/Users/<你的帳號>/Desktop/CO2026-main/Lab3/lab3_template" ~/lab3
```

（`~/lab3` 不存在時會自動建立。Windows 的 `C:\` 在 WSL 裡是 `/mnt/c/`。）

```bash
cd ~/lab3
ls
```

應看到：

```
ALU.v  ALUCtrl.v  Adder.v  BranchComp.v  Control.v  DataMemory.v  ImmGen.v
InstructionMemory.v  Mux2to1.v  Mux3to1.v  PC.v  Register.v  ShiftLeftOne.v
SingleCycleCPU.v  TEST_INSTRUCTIONS.asm  TEST_INSTRUCTIONS.txt
example_testbench.cpp  makefile
```

| 類別 | 檔案 |
|---|---|
| 要完成 | PC、Adder、Mux2to1、Mux3to1、ShiftLeftOne、BranchComp、ALU、ALUCtrl、ImmGen、Control、SingleCycleCPU（接線） |
| 本教學多做的指令 | lui、slli（Lab3 沒有要求，但 FPGA 上的 C 程式需要；lbu 與 lw 共用 opcode，在 FPGA 頂層處理） |
| 不能修改 | Register.v、InstructionMemory.v、DataMemory.v，以及 CPU 的輸入輸出埠 |
| 測試用 | TEST_INSTRUCTIONS.asm／.txt、example_testbench.cpp、makefile |

### 4.2 單週期 CPU 架構

![Lab3 架構圖](images/lab3_architecture.jpg)

（圖片來源：CO2026 Lab3）

一個時脈週期完成一條指令：取指令 → 解碼、讀暫存器 → ALU 運算 → 存取記憶體 → 寫回。只有 PC 和暫存器在時脈邊緣更新。

### 4.3 逐一編輯模組

用 nano 編輯（存檔 `Ctrl+O` → Enter，離開 `Ctrl+X`），也可以用 VS Code 等編輯器。

```bash
nano PC.v
```

**怎麼看下面的程式碼：**

| 標記 | 意思 |
|---|---|
| `// ==== TODO：參考寫法（開始）====` 到 `（結束）` 之間 | 範本裡沒有、要自己寫的部分。內容是**參考寫法**，不是唯一答案：可以照著寫，也可以用自己的寫法，只要第 4.4 節的測試通過即可 |
| 標記以外 | 範本原本就有的（模組名稱、接腳、驗證區塊），**不要改** |
| 行尾 `（範本已提供）` | 範本已經寫好的那一行，當作範例參考 |
| 中文註解 | 參考寫法為什麼這樣寫；寫自己的版本時可以省略 |

範本中的 `// TODO: implement your ... here` 就是要填 TODO 區塊的位置。

#### PC.v：程式計數器（rst 低電位有效）

```verilog
module PC (
    input clk,
    input rst,
    input [31:0] pc_i,
    output reg [31:0] pc_o
);
    // ==== TODO：參考寫法（開始）====
    // rst 是低電位有效（start = 0 時重置），所以用 negedge rst、判斷 !rst。
    // 放在敏感清單裡 = 非同步重置：不用等時脈，start 一拉低 PC 就歸 0。
    always @(posedge clk or negedge rst) begin
        if (!rst) pc_o <= 32'd0;     // 重置：從位址 0 開始執行
        else      pc_o <= pc_i;      // 每個時脈上升沿更新成下一個 PC
    end
    // ==== TODO：參考寫法（結束）====
endmodule
```

#### Adder.v：加法器（PC+4、PC+位移）

```verilog
module Adder (
    input signed [31:0] a,
    input signed [31:0] b,
    output signed [31:0] sum
);
    // Adder computes sum = a + b
    // ==== TODO：參考寫法（開始）====
    // 純組合電路，用 assign 即可。CPU 裡用到兩次：PC + 4、PC + 位移（分支／jal／auipc）。
    assign sum = a + b;
    // ==== TODO：參考寫法（結束）====
endmodule
```

#### Mux2to1.v：二選一多工器

```verilog
module Mux2to1 #(
    parameter size = 32
)
(
    input sel,
    input signed [size-1:0] s0,
    input signed [size-1:0] s1,
    output signed [size-1:0] out
);
    // ==== TODO：參考寫法（開始）====
    // sel = 0 選 s0，sel = 1 選 s1。條件運算子 ?: 就是一個二選一多工器。
    assign out = sel ? s1 : s0;
    // ==== TODO：參考寫法（結束）====
endmodule
```

#### Mux3to1.v：三選一多工器

```verilog
module Mux3to1 #(
    parameter size = 32
)
(
    input [1:0] sel,
    input signed [size-1:0] s0,
    input signed [size-1:0] s1,
    input signed [size-1:0] s2,
    output reg signed [size-1:0] out
);
    // ==== TODO：參考寫法（開始）====
    // out 宣告成 reg，所以用 always @(*) + case。
    // sel = 11 沒有用到，但仍要給 default，否則合成時會產生 latch。
    always @(*) begin
        case (sel)
            2'b00:   out = s0;
            2'b01:   out = s1;
            2'b10:   out = s2;
            default: out = s0;
        endcase
    end
    // ==== TODO：參考寫法（結束）====
endmodule
```

#### ShiftLeftOne.v：左移一位

```verilog
module ShiftLeftOne (
    input signed [31:0] i,
    output signed [31:0] o
);
    // ==== TODO：參考寫法（開始）====
    // 分支／jal 的位移量一定是 2 的倍數，指令裡沒有存 bit 0；
    // 本教學的 ImmGen 也照這個格式輸出（少了 bit 0），所以這裡左移一位還原成真正的位移。
    // <<< 是算術左移，對左移來說結果和 << 相同。
    assign o = i <<< 1;
    // ==== TODO：參考寫法（結束）====
endmodule
```

#### BranchComp.v：分支比較（有號）

```verilog
module BranchComp (
    input signed [31:0] A,B,
    output reg BrEq, BrLT
);
// BranchComp compares two inputs and then outputs BrEq and BrLT based on the result.
    // ==== TODO：參考寫法（開始）====
    // 只負責「比較」，要不要跳由 Control 依 funct3 決定（beq/bne 看 BrEq，blt/bge 看 BrLT）。
    always @(*) begin
        BrEq = (A == B);
        BrLT = (A < B);      // A、B 宣告成 signed，所以是有號比較（blt / bge 要求有號）
    end
    // ==== TODO：參考寫法（結束）====
endmodule
```

#### ALU.v：算術邏輯單元

| ALUctl | 運算 | 指令 |
|---|---|---|
| 0010 | add | add、addi、lw、sw、jalr |
| 0110 | sub | sub |
| 0000 | and | and、andi |
| 0001 | or | or、ori |
| 1001 | xor | xor、xori（Lab3 未要求） |
| 0111 | slt | slt、slti |
| 1010 | sll | sll、slli（**FPGA 需要 slli**） |
| 1100 | srl | srl |
| 1011 | sra | sra |

```verilog
module ALU (
    input [3:0] ALUctl,
    input signed [31:0] A,B,
    output reg signed [31:0] ALUOut,
    output zero
);
    // ALUctl 的編碼沿用 Lab2，要和 ALUCtrl.v 輸出的值一致
    always @(*) begin
        case(ALUctl)
            4'b0010: ALUOut = A + B;                    // add（範本已提供）
            // ==== TODO：參考寫法（開始）====
            4'b0110: ALUOut = A - B;                    // sub
            4'b0000: ALUOut = A & B;                    // and
            4'b0001: ALUOut = A | B;                    // or
            4'b1001: ALUOut = A ^ B;                    // xor
            // slt：A、B 是 signed，所以 < 是有號比較；結果只有 0 或 1
            4'b0111: ALUOut = (A < B) ? 32'sd1 : 32'sd0; // slt
            // 移位量只看 B 的低 5 位元（RISC-V 規定，32 位元最多移 31 位）
            4'b1010: ALUOut = A << B[4:0];              // sll／slli（slli 是 FPGA 的 C 程式需要的）
            // srl 是邏輯右移（補 0）。>> 本身就補 0，加 $unsigned 是為了讓意圖清楚、
            // 和下一行 sra 的 >>>（補符號位元）明確區分
            4'b1100: ALUOut = $signed($unsigned(A) >> B[4:0]); // srl
            4'b1011: ALUOut = A >>> B[4:0];             // sra：算術右移（補符號位元）
            // ==== TODO：參考寫法（結束）====
            default : ALUOut = 32'b0;
        endcase
    end
    // ==== TODO：參考寫法（開始）====
    // zero 是輸出埠，範本沒有給值；本設計分支改用 BranchComp 判斷，zero 沒有用到，
    // 但仍要接上，否則 Verilator 會警告輸出沒有驅動
    assign zero = (ALUOut == 32'b0);
    // ==== TODO：參考寫法（結束）====
endmodule
```

#### ALUCtrl.v：依 ALUOp、funct3、funct7 決定 ALU 運算

ALUOp 編碼照範本 Control.v：R-type = 11、I-type = 01、lw/sw/jal/jalr/auipc/lui = 00、分支 = 10。funct7 只接 inst[30]。I-type 的 funct3 = 001 對應 **slli**（FPGA 需要）。

```verilog
module ALUCtrl (
    input [1:0] ALUOp,
    input funct7,            // inst[30]
    input [2:0] funct3,
    output reg [3:0] ALUCtl
);
    // ALUOp 由 Control 設定：
    //   2'b00 : lw / sw / jalr -> add（位址 = rs1 + imm）
    //   2'b10 : branch         -> 用不到（由 BranchComp 判斷），預設 add
    //   2'b11 : R-type         -> 看 funct3 + funct7
    //   2'b01 : I-type         -> 看 funct3（funct7 只在右移時用）
    always @(*) begin
        case(ALUOp)
            2'b11: // R-type instructions
                case({funct3, funct7})
                    {3'b000, 1'b0}: ALUCtl = 4'b0010; // add（範本已提供）
                    // ==== TODO：參考寫法（開始）====
                    // add 與 sub 的 funct3 都是 000，只能靠 funct7（inst[30]）區分
                    {3'b000, 1'b1}: ALUCtl = 4'b0110; // sub
                    {3'b111, 1'b0}: ALUCtl = 4'b0000; // and
                    {3'b110, 1'b0}: ALUCtl = 4'b0001; // or
                    {3'b100, 1'b0}: ALUCtl = 4'b1001; // xor
                    {3'b010, 1'b0}: ALUCtl = 4'b0111; // slt
                    {3'b001, 1'b0}: ALUCtl = 4'b1010; // sll
                    {3'b101, 1'b0}: ALUCtl = 4'b1100; // srl
                    {3'b101, 1'b1}: ALUCtl = 4'b1011; // sra（srl 與 sra 也靠 funct7 區分）
                    // 範本 default 是 4'bxxxx；改成 add，避免未知值在模擬中擴散
                    default:        ALUCtl = 4'b0010;
                    // ==== TODO：參考寫法（結束）====
                endcase
            2'b01: // I-type instructions
                case(funct3)
                    3'b000: ALUCtl = 4'b0010;                     // addi（範本已提供）
                    // ==== TODO：參考寫法（開始）====
                    // 注意：I-type 的 inst[30] 是立即值的一部分，不是 funct7，
                    // 所以 addi 不能用 funct7 判斷成 sub
                    3'b111: ALUCtl = 4'b0000;                     // andi
                    3'b110: ALUCtl = 4'b0001;                     // ori
                    3'b100: ALUCtl = 4'b1001;                     // xori
                    3'b010: ALUCtl = 4'b0111;                     // slti
                    3'b001: ALUCtl = 4'b1010;                     // slli（FPGA 的 C 程式需要）
                    // 只有移位指令的 inst[30] 有意義：1 = srai，0 = srli
                    3'b101: ALUCtl = funct7 ? 4'b1011 : 4'b1100;  // srai / srli
                    default: ALUCtl = 4'b0010;
                    // ==== TODO：參考寫法（結束）====
                endcase
            // ==== TODO：參考寫法（開始）====
            // 範本只寫了 11、01；00（lw/sw/jalr 算位址）和 10（branch）都用 add
            default: ALUCtl = 4'b0010;
            // ==== TODO：參考寫法（結束）====
        endcase
    end
endmodule
```

#### ImmGen.v：立即值產生

B、J、auipc 的立即值不含最低位（等於除以 2），之後由 ShiftLeftOne 乘回 2 再加 PC。
**lui**（opcode 0110111，FPGA 需要）和 auipc 用同一個 U 型立即值。

```verilog
module ImmGen (
    /* verilator lint_off UNUSEDSIGNAL */
    input [31:0] inst,
    output reg signed [31:0] imm
);
    // ImmGen generate imm value base opcode
    // 注意：branch / jal / auipc / lui 的輸出「不含 bit 0」（等於真正的值右移 1 位），
    //       ShiftLeftOne（imm << 1）會在送進 Adder2 前還原。
    //       I-type、S-type 輸出的是真正的值，直接給 ALU 用。
    wire [6:0] opcode = inst[6:0];
    always @(*) begin
        case(opcode)
            // ==== TODO：參考寫法（開始）====
            // 範本只寫了 0010011；lw、jalr 也是 I-type 格式（imm 在 inst[31:20]），共用同一行
            7'b0010011, // I-type ALU (addi, slti, andi, ori ...)
            7'b0000011, // lw（lbu 同 opcode）
            7'b1100111: // jalr
                imm = {{20{inst[31]}}, inst[31:20]};          // 12 位元，符號延伸
            // S-type 的立即值被拆成兩段（inst[31:25] 與 inst[11:7]），因為 rd 的位置被拿來放立即值
            7'b0100011: // sw (S-type)
                imm = {{20{inst[31]}}, inst[31:25], inst[11:7]};
            // B-type：imm[12|10:5|4:1|11]，照規格書的順序拼回 imm[12:1]
            7'b1100011: // branch (B-type): imm[12:1]
                imm = {{20{inst[31]}}, inst[31], inst[7], inst[30:25], inst[11:8]};
            // J-type：imm[20|10:1|11|19:12]，拼回 imm[20:1]
            7'b1101111: // jal (J-type): imm[20:1]
                imm = {{12{inst[31]}}, inst[31], inst[19:12], inst[20], inst[30:21]};
            // U-type：真正的值是 {inst[31:12], 12'b0}；為了和 branch/jal 一樣經過 ShiftLeftOne，
            // 這裡先輸出右移 1 位的值 {inst[31], inst[31:12], 11'b0}
            7'b0010111, // auipc (U-type)
            7'b0110111: // lui（FPGA 的 C 程式需要）：和 auipc 用同一個立即值
                imm = {inst[31], inst[31:12], 11'b0};
            // ==== TODO：參考寫法（結束）====
            default: imm = 32'b0;
        endcase
    end
endmodule
```

#### Control.v：控制訊號

| 訊號 | 意義 |
|---|---|
| PCSel | 00 = PC+4、01 = PC+(imm<<1)（分支成立、jal）、10 = ALU 結果（jalr） |
| memRead／memWrite | 讀／寫資料記憶體 |
| memtoReg | 00 = ALU、01 = 記憶體、10 = 連結值（jal/jalr 為 PC+4；auipc 為 PC+imm；lui 為 imm） |
| ALUOp | 交給 ALUCtrl |
| ALUSrc | 0 = rs2、1 = 立即值 |
| regWrite | 寫回 rd |

| 指令 | opcode | PCSel | memRead | memtoReg | ALUOp | memWrite | ALUSrc | regWrite |
|---|---|---|---|---|---|---|---|---|
| R-type | 0110011 | 00 | 0 | 00 | 11 | 0 | 0 | 1 |
| I-type | 0010011 | 00 | 0 | 00 | 01 | 0 | 1 | 1 |
| lw | 0000011 | 00 | 1 | 01 | 00 | 0 | 1 | 1 |
| sw | 0100011 | 00 | 0 | 00 | 00 | 1 | 1 | 0 |
| beq/bne/blt/bge | 1100011 | 條件成立 01，否則 00 | 0 | 00 | 10 | 0 | 0 | 0 |
| jal | 1101111 | 01 | 0 | 10 | 00 | 0 | 0 | 1 |
| jalr | 1100111 | 10 | 0 | 10 | 00 | 0 | 1 | 1 |
| auipc | 0010111 | 00 | 0 | 10 | 00 | 0 | 0 | 1 |
| **lui**（FPGA 需要） | 0110111 | 00 | 0 | 10 | 00 | 0 | 0 | 1 |

lbu 的 opcode 和 lw 相同（0000011），Control 不用另外加；「只讀一個位元組」由 FPGA 頂層的 byteMask 處理。

```verilog
module Control (
    input [6:0] opcode,
    input [2:0] funct3,
    input BrEq, BrLT,
    output reg memRead,
    output reg [1:0] memtoReg,
    output reg [1:0] ALUOp,
    output reg memWrite,
    output reg ALUSrc,
    output reg regWrite,
    output reg [1:0] PCSel
);
    // 各控制訊號的意義（自己定義，要和 SingleCycleCPU.v 的接線一致）：
    // PCSel   : 00 = PC+4, 01 = PC+(imm<<1)（分支成立 / jal）, 10 = ALU 結果（jalr）
    // memtoReg: 00 = ALU, 01 = DataMemory, 10 = link 值（jal/jalr 的 PC+4；auipc 的 PC+imm；lui 的 imm）
    // ALUOp   : 00 = add, 01 = I-type, 10 = branch, 11 = R-type
    reg [9:0] ctrl_signals;
    // ==== TODO：參考寫法（開始）====
    // 範本寫的是 assign {...} = ctrl_signals;，但這些輸出宣告成 output reg。
    // 依 Verilog-2001 標準，reg 不能用 assign 驅動（SystemVerilog 才允許，
    // 有些工具會報錯或警告），改用 always @(*) 在每種工具都沒問題
    always @(*) begin
        {PCSel, memRead, memtoReg, ALUOp, memWrite, ALUSrc, regWrite} = ctrl_signals;
    end
    // ==== TODO：參考寫法（結束）====
    always @(*) begin
        case(opcode)
            //                          PCSel mR mtoR ALUOp mW AS rW
            7'b0110011: ctrl_signals = 10'b00_0_00_11_0_0_1; // R-type（範本已提供）
            7'b0010011: ctrl_signals = 10'b00_0_00_01_0_1_1; // I-type（範本已提供）
            // ==== TODO：參考寫法（開始）====
            // lw：位址 = rs1 + imm（ALUSrc=1、ALUOp=add），讀記憶體、寫回記憶體資料
            7'b0000011: ctrl_signals = 10'b00_1_01_00_0_1_1; // lw
            // sw：位址計算同 lw，但寫記憶體、不寫暫存器
            7'b0100011: ctrl_signals = 10'b00_0_00_00_1_1_0; // sw
            // branch：比較結果由 BranchComp 算好，這裡依 funct3 決定 PCSel（成立 = 01）
            7'b1100011:                                      // branch
                case(funct3)
                    3'b000:  ctrl_signals = { (BrEq  ? 2'b01 : 2'b00), 8'b0_00_10_0_0_0}; // beq
                    3'b001:  ctrl_signals = { (!BrEq ? 2'b01 : 2'b00), 8'b0_00_10_0_0_0}; // bne
                    3'b100:  ctrl_signals = { (BrLT  ? 2'b01 : 2'b00), 8'b0_00_10_0_0_0}; // blt
                    3'b101:  ctrl_signals = { (!BrLT ? 2'b01 : 2'b00), 8'b0_00_10_0_0_0}; // bge = 不小於
                    default: ctrl_signals = 10'b00_0_00_10_0_0_0;
                endcase
            // jal：跳到 PC+imm（PCSel=01），rd 寫入 PC+4（memtoReg=10）
            7'b1101111: ctrl_signals = 10'b01_0_10_00_0_0_1; // jal
            // jalr：跳到 rs1+imm，由 ALU 算（PCSel=10、ALUSrc=1），rd 寫入 PC+4
            7'b1100111: ctrl_signals = 10'b10_0_10_00_0_1_1; // jalr
            // auipc、lui：寫回的值由 SingleCycleCPU.v 的 m_Mux_Link 準備，所以 memtoReg=10
            7'b0010111: ctrl_signals = 10'b00_0_10_00_0_0_1; // auipc
            7'b0110111: ctrl_signals = 10'b00_0_10_00_0_0_1; // lui（FPGA 的 C 程式需要）
            // lbu 和 lw 同 opcode（0000011），控制訊號一樣；只差在 FPGA 頂層的 byteMask
            // 範本 default 是 10'bxxxxxxxxxx；改成全 0（什麼都不做），避免未知值擴散
            default:    ctrl_signals = 10'b00_0_00_00_0_0_0; // 不認得的指令：什麼都不做
            // ==== TODO：參考寫法（結束）====
        endcase
    end
endmodule
```

#### SingleCycleCPU.v：頂層接線

這個檔案是 Lab3 用 `make` 測試時的頂層，**第一部分一定要有**；第二部分不會複製到 FPGA 平台（由 SingleCycleCPU_FPGA.v 取代）。

寫回多工器的 s2（連結值）前面多加一個三選一多工器 `m_Mux_Link`：jal/jalr 寫回 PC+4，auipc 寫回 PC+imm（Adder2 的結果），lui 寫回 imm（ShiftLeftOne 的結果，不加 PC）。

```verilog
module SingleCycleCPU (
    input clk,
    input start,
    output signed [31:0] r [0:31]
);

// When input start is zero, cpu should reset
// When input start is high, cpu start running

// ==== TODO：參考寫法（開始）====
// 範本只給了各模組的實例、接腳全空；要自己宣告連線（wire）並接起來。
// 命名建議和架構圖上的線一致，除錯時比較好對照。
// ---------------- wires ----------------
wire [31:0] pc, pc_next, pc_plus4, branch_target;
wire [31:0] inst;
wire [31:0] imm, imm_shifted;
wire [31:0] readData1, readData2, alu_b, alu_out, mem_data;
wire [31:0] link_value, write_data;
wire        BrEq, BrLT, zero;
wire        memRead, memWrite, ALUSrc, regWrite;
wire [1:0]  memtoReg, ALUOp, PCSel;
wire [3:0]  ALUCtl;

// 寫回 rd 的「link 值」有三種來源（memtoReg = 10 時使用）：
//   jal/jalr 寫 PC+4、auipc 寫 PC+imm、lui 寫 imm（lui 是 FPGA 的 C 程式需要的）
// 用 opcode 直接判斷是哪一種，交給下方的 m_Mux_Link 選
wire isAUIPC = (inst[6:0] == 7'b0010111);
wire isLUI   = (inst[6:0] == 7'b0110111);

// rst 接 start：start = 0 時重置（低電位有效）
PC m_PC(
    .clk(clk),
    .rst(start),
    .pc_i(pc_next),
    .pc_o(pc)
);

// PC + 4：下一條指令的位址
Adder m_Adder_1(
    .a(pc),
    .b(32'd4),
    .sum(pc_plus4)
);

InstructionMemory m_InstMem(
    .readAddr(pc),
    .inst(inst)
);

// opcode = inst[6:0]、funct3 = inst[14:12]（RISC-V 指令格式固定的位置）
Control m_Control(
    .opcode(inst[6:0]),
    .funct3(inst[14:12]),
    .BrEq(BrEq),
    .BrLT(BrLT),
    .memRead(memRead),
    .memtoReg(memtoReg),
    .ALUOp(ALUOp),
    .memWrite(memWrite),
    .ALUSrc(ALUSrc),
    .regWrite(regWrite),
    .PCSel(PCSel)
);
// ==== TODO：參考寫法（結束）====

// For Student:
// Do not change the Register instance name!
// Or you will fail validation.

// ==== TODO：參考寫法（開始）====
// 實例名稱 m_Register 不能改（testbench 用它讀暫存器），只接腳要自己接
// rs1 = inst[19:15]、rs2 = inst[24:20]、rd = inst[11:7]
Register m_Register(
    .clk(clk),
    .rst(start),
    .regWrite(regWrite),
    .readReg1(inst[19:15]),
    .readReg2(inst[24:20]),
    .writeReg(inst[11:7]),
    .writeData(write_data),
    .readData1(readData1),
    .readData2(readData2)
);
// ==== TODO：參考寫法（結束）====

// ======= for validation =======
// == Dont change this section ==
assign r = m_Register.regs;
// ======= for vaildation =======

// ==== TODO：參考寫法（開始）====
// 分支比較 rs1、rs2 的值
BranchComp m_BranchComp(
    .A(readData1),
    .B(readData2),
    .BrEq(BrEq),
    .BrLT(BrLT)
);

ImmGen m_ImmGen(
    .inst(inst),
    .imm(imm)
);

// ImmGen 給的 branch/jal/auipc/lui 立即值少了 bit 0，左移一位還原
ShiftLeftOne m_ShiftLeftOne(
    .i(imm),
    .o(imm_shifted)
);

// PC + 位移：分支／jal 的目標，也剛好是 auipc 要寫回的 PC + imm
Adder m_Adder_2(
    .a(pc),
    .b(imm_shifted),
    .sum(branch_target)
);

// 下一個 PC：00 = PC+4、01 = 分支／jal 目標、10 = jalr 目標（rs1+imm，由 ALU 算）
Mux3to1 #(.size(32)) m_Mux_PC(
    .sel(PCSel),
    .s0(pc_plus4),
    .s1(branch_target),
    .s2(alu_out),
    .out(pc_next)
);

// ALU 第二個運算元：ALUSrc = 0 用 rs2（R-type、branch），1 用立即值（I-type、lw、sw、jalr）
Mux2to1 #(.size(32)) m_Mux_ALU(
    .sel(ALUSrc),
    .s0(readData2),
    .s1(imm),
    .out(alu_b)
);

// funct7 只需要 inst[30]：RV32I 中只有這一位元用來區分 add/sub、srl/sra
ALUCtrl m_ALUCtrl(
    .ALUOp(ALUOp),
    .funct7(inst[30]),
    .funct3(inst[14:12]),
    .ALUCtl(ALUCtl)
);

ALU m_ALU(
    .ALUctl(ALUCtl),
    .A(readData1),
    .B(alu_b),
    .ALUOut(alu_out),
    .zero(zero)
);

// 位址 = ALU 結果（rs1 + imm），sw 要寫的資料 = rs2
DataMemory m_DataMemory(
    .rst(start),
    .clk(clk),
    .memWrite(memWrite),
    .memRead(memRead),
    .address(alu_out),
    .writeData(readData2),
    .readData(mem_data)
);

// 範本沒有這個多工器，是為了 auipc、lui 新增的：
// sel = {isLUI, isAUIPC}：00 = PC+4（jal/jalr）、01 = PC+imm（auipc）、10 = imm（lui）
Mux3to1 #(.size(32)) m_Mux_Link(
    .sel({isLUI, isAUIPC}),
    .s0(pc_plus4),
    .s1(branch_target),
    .s2(imm_shifted),
    .out(link_value)
);

// 寫回 rd 的值：00 = ALU 結果、01 = 記憶體資料（lw）、10 = link 值
Mux3to1 #(.size(32)) m_Mux_WriteData(
    .sel(memtoReg),
    .s0(alu_out),
    .s1(mem_data),
    .s2(link_value),
    .out(write_data)
);
// ==== TODO：參考寫法（結束）====

endmodule
```

### 4.4 測試

```bash
cd ~/lab3
make
```

![Lab3 make](images/lab3_make_pass.png)

最後出現 `PASS` 代表模擬**跑得起來**，但不代表答案對（testbench 跑完固定週期一定印 PASS）。要再檢查暫存器的值：

```bash
bash /mnt/c/fpga_work/cpu_fpga/tools/print_regs.sh
```

（`print_regs.sh` 在 cpu_fpga 的 `tools/` 裡，在 `~/lab3` 執行即可。）

![print_regs 輸出](images/print_regs.png)

紅框是範本程式會改到的暫存器，其他都應該是 0。

範本程式的正確結果：**t0 = 7、t1 = 10、s0 = 163、sp = 128**。

想測更多指令：照第 3.5 節用 Ripes 出題，轉成 `TEST_INSTRUCTIONS.txt`，再比對 Ripes 與 `print_regs.sh` 的暫存器。建議至少測過 Lab3 的 20 個指令與 lui、slli。

> 多做的 lui、slli 不會影響 Lab3 的評分。lbu 在 Lab3 模擬中測不出來（Lab3 的資料記憶體不支援讀單一位元組），會在第二部分的 `run_sim.sh` 一起驗證。

---

## 5. 第二部分：移植到 FPGA 平台

### 5.1 複製 Lab3 的 11 個模組到 hw/

```bash
cd ~/lab3
cp PC.v Adder.v Mux2to1.v Mux3to1.v ShiftLeftOne.v BranchComp.v \
   ALU.v ALUCtrl.v ImmGen.v Control.v Register.v \
   /mnt/c/fpga_work/cpu_fpga/hw/
ls /mnt/c/fpga_work/cpu_fpga/hw
```

應看到：

```
ALU.v  ALUCtrl.v  Adder.v  BranchComp.v  Control.v  ImmGen.v  MEMORY_PRELOAD.mem
Mux2to1.v  Mux3to1.v  PC.v  Register.v  SelfCheckLED.v  ShiftLeftOne.v
SingleCycleCPU_FPGA.v  TCM_wrapper.v  cpu_top_arty.v  dual_port_dist_ram.v
parameters.vh  uart_rx.v  uart_tx.v
```

> **不要複製** InstructionMemory.v、DataMemory.v、SingleCycleCPU.v。
> FPGA 版改用外部 4 KB 記憶體，CPU 頂層由 SingleCycleCPU_FPGA.v 取代；`build.tcl` 會把 hw/ 裡所有 .v 都加進專案，多放這三個會出錯。

### 5.2 寫 FPGA 版頂層 SingleCycleCPU_FPGA.v

Lab3 的模組已經包含 lui、slli，**不需要再修改**。唯一要寫的是 FPGA 版的頂層：

```bash
cd /mnt/c/fpga_work/cpu_fpga/hw
nano SingleCycleCPU_FPGA.v
```

和 Lab3 的 SingleCycleCPU.v 相比：

1. 移除內部的 InstructionMemory、DataMemory，改成對外的記憶體埠（readAddr、inst、address、writeData、readData、memRead、memWrite）。
2. 移除驗證用輸出 `r`。
3. lbu：`byteMask = memRead & (funct3 == 100)`。
4. 其餘接線（包含 lui 的連結多工器）和 Lab3 完全一樣。

| 埠 | 方向 | 接到 |
|---|---|---|
| readAddr | 輸出 | PC |
| inst | 輸入 | 指令解碼 |
| address | 輸出 | ALU 結果 |
| writeData | 輸出 | rs2 的值 |
| readData | 輸入 | 寫回多工器 s1 |
| memRead／memWrite | 輸出 | Control |
| byteMask | 輸出 | lbu 時為 1 |
| start | 輸入 | PC、Register 的 rst（0 = 重置） |

```verilog
// ============================================================
// SingleCycleCPU_FPGA.v（FPGA 頂層用，由 Lab3 的模組組成）
// 資料路徑和 Lab3 的 SingleCycleCPU.v 相同，差別只有：
//   1. 拿掉 InstructionMemory、DataMemory，改接對外的記憶體埠
//      （由 cpu_top_arty.v 接到板子上的 4 KB 記憶體與 UART）
//   2. 拿掉 testbench 驗證用的輸出 r
//   3. 新增 byteMask 輸出給 lbu 用
// 模組名稱與接腳由平台提供，不能改（cpu_top_arty.v 依這組接腳接線）
// ============================================================
module SingleCycleCPU_FPGA (
    input         clk,
    input         start,      // 0 = 重置，1 = 執行
    output        byteMask,   // lbu 時為 1
    output        memWrite,
    output        memRead,
    output [31:0] address,
    output [31:0] writeData,
    input  [31:0] readData,
    output [31:0] readAddr,
    input  [31:0] inst
);

// ==== TODO：參考寫法（開始）====
// 以下和 SingleCycleCPU.v 幾乎一樣，可以直接從 Lab3 複製再修改
// 少了 inst、memRead、memWrite、mem_data 這幾條 wire：
// 它們現在是模組的接腳（inst、readData 是輸入，memRead、memWrite 是輸出）
wire [31:0] pc, pc_next, pc_plus4, branch_target;
wire [31:0] imm, imm_shifted;
wire [31:0] readData1, readData2, alu_b, alu_out;
wire [31:0] link_value, write_data;
wire        BrEq, BrLT, zero;
wire        ALUSrc, regWrite;
wire [1:0]  memtoReg, ALUOp, PCSel;
wire [3:0]  ALUCtl;

wire isAUIPC = (inst[6:0] == 7'b0010111);
wire isLUI   = (inst[6:0] == 7'b0110111);

// ---- 對外記憶體埠（取代 InstructionMemory / DataMemory）----
// 原本接到 InstructionMemory.readAddr 的 PC，改接到輸出 readAddr
assign readAddr  = pc;
// 原本接到 DataMemory 的位址與寫入資料，改接到輸出
assign address   = alu_out;
assign writeData = readData2;
// lbu 和 lw 同 opcode，只差 funct3（lw = 010、lbu = 100）。
// 讀記憶體且 funct3 = 100 時拉高 byteMask，平台會只回傳一個位元組（高位補 0）
assign byteMask  = memRead & (inst[14:12] == 3'b100);

PC m_PC(.clk(clk), .rst(start), .pc_i(pc_next), .pc_o(pc));

Adder m_Adder_1(.a(pc), .b(32'd4), .sum(pc_plus4));

// memRead、memWrite 直接接到模組輸出埠
Control m_Control(
    .opcode(inst[6:0]), .funct3(inst[14:12]), .BrEq(BrEq), .BrLT(BrLT),
    .memRead(memRead), .memtoReg(memtoReg), .ALUOp(ALUOp), .memWrite(memWrite),
    .ALUSrc(ALUSrc), .regWrite(regWrite), .PCSel(PCSel)
);

Register m_Register(
    .clk(clk), .rst(start), .regWrite(regWrite),
    .readReg1(inst[19:15]), .readReg2(inst[24:20]), .writeReg(inst[11:7]),
    .writeData(write_data), .readData1(readData1), .readData2(readData2)
);

BranchComp m_BranchComp(.A(readData1), .B(readData2), .BrEq(BrEq), .BrLT(BrLT));

ImmGen m_ImmGen(.inst(inst), .imm(imm));

ShiftLeftOne m_ShiftLeftOne(.i(imm), .o(imm_shifted));

Adder m_Adder_2(.a(pc), .b(imm_shifted), .sum(branch_target));

Mux3to1 #(.size(32)) m_Mux_PC(
    .sel(PCSel), .s0(pc_plus4), .s1(branch_target), .s2(alu_out), .out(pc_next)
);

Mux2to1 #(.size(32)) m_Mux_ALU(.sel(ALUSrc), .s0(readData2), .s1(imm), .out(alu_b));

ALUCtrl m_ALUCtrl(.ALUOp(ALUOp), .funct7(inst[30]), .funct3(inst[14:12]), .ALUCtl(ALUCtl));

ALU m_ALU(.ALUctl(ALUCtl), .A(readData1), .B(alu_b), .ALUOut(alu_out), .zero(zero));

// link 值：PC+4（jal/jalr）、PC+imm（auipc）、imm（lui）
Mux3to1 #(.size(32)) m_Mux_Link(
    .sel({isLUI, isAUIPC}), .s0(pc_plus4), .s1(branch_target), .s2(imm_shifted), .out(link_value)
);

// 記憶體資料改由輸入埠 readData 進來（原本是 DataMemory 的輸出）
Mux3to1 #(.size(32)) m_Mux_WriteData(
    .sel(memtoReg), .s0(alu_out), .s1(readData), .s2(link_value), .out(write_data)
);
// ==== TODO：參考寫法（結束）====

endmodule
```

### 5.3 系統模擬（上板之前先確認）

> **要在 Ubuntu（WSL）視窗執行，不是 PowerShell。** 在 PowerShell 執行 `.sh` 會用 VS Code 打開檔案，而不是執行它。

```bash
cd /mnt/c/fpga_work/cpu_fpga/sim
bash run_sim.sh
```

模擬整個 FPGA 系統（CPU＋4 KB 記憶體＋UART＋LED），testbench 會自動送出字元 `A`，約 20–60 秒。成功時會印出 HELLO WORLD 與費氏數列，最後一行：

```
[TB] PASS: received 1062 characters
```

![run_sim 輸出](images/run_sim_pass.png)

沒有 PASS（卡住或亂碼）時按 `Ctrl+C` 停止，檢查 lui、slli、byteMask（lbu）與分支、跳躍。

---

## 6. 安裝 Vivado 2025.2

**請選 2025.2 的 Vivado ML Standard**：免費、不需授權。2026.1 需要申請授權。

下載和安裝都要用 **AMD 帳號**登入，所以先註冊帳號（6.1），再下載安裝檔（6.2），最後安裝（6.3）。

### 6.1 註冊 AMD 帳號

1. 開啟 AMD 帳號註冊頁：<https://www.amd.com/en/registration/create-account.html>
2. 填寫 Email、密碼、姓名等資料後送出。
3. 到信箱收 AMD 寄來的驗證信，點信中的連結完成啟用。

**資料一定要填完整、正確**，否則下載時的出口管制審查（export compliance）可能不通過，帳號會被暫停下載：

| 欄位 | 怎麼填 |
|---|---|
| First Name／Last Name | 英文姓名（與證件一致） |
| Company Name | `Tunghai University` |
| Address | `No. 1727, Sec. 4, Taiwan Boulevard, Xitun District` |
| City | `Taichung` |
| Postal Code | `40704` |
| Country | `Taiwan` |

（東海大學英文地址：No. 1727, Sec. 4, Taiwan Boulevard, Xitun District, Taichung City 40704, Taiwan）

- 名字與地址請用英文字母，不要用中文或帶重音符號的字元。
- 下載時**不要開 VPN**，AMD 會檢查連線的 IP 位置。
- 如果出現「Failed export compliance verification」，代表審查沒過：到 AMD 的 [Export Compliance 說明頁](https://www.amd.com/en/site-notifications/export-compliance.html) 填寫審查表單，AMD 會用 Email 通知解除，可能需要提供證件或在學證明。解除後，下載期間不要再修改個人資料，否則可能再次被擋。

### 6.2 取得安裝檔

**方法 A：從課程雲端下載（建議）**

[課程雲端](https://drive.google.com/drive/folders/1Gvidqu4_A1oPjXal06ZeyBTrnEQH-w8V?usp=sharing)的 `安裝檔` 資料夾已經放好 `FPGAs_AdaptiveSoCs_Unified_SDI_2025.2_1114_2157_Win64.exe`（約 233 MB），直接下載即可。

**方法 B：從 AMD 官網下載**

1. 開啟 AMD 的 2025.2 下載頁：<https://www.amd.com/en/support/downloads/adaptive-socs-and-fpgas/development-tools/2025-2.html>
2. 找到 **AMD Unified Installer for FPGAs & Adaptive SoCs 2025.2: Windows Self Extracting Web Installer**，點下載。
3. 用 6.1 註冊的帳號登入。
4. 第一次下載會出現姓名與地址確認表單，確認資料（同 6.1 的填寫方式）後送出，就會開始下載。

這個檔案只是「網路安裝程式」，真正的 Vivado（約 17 GB）會在安裝過程中下載，所以安裝時電腦要保持連網。**就算安裝檔是從雲端拿的，安裝時仍要用 AMD 帳號登入**（6.3 的第 ② 步），所以 6.1 的帳號一定要先註冊好。

### 6.3 安裝

建議先關閉防毒軟體與電腦睡眠。

**① 執行安裝程式 → Next**

![Vivado 安裝 1](images/vivado_1_welcome.png)

**② 輸入 6.1 註冊的 AMD 帳號密碼，選 Download and Install Now**（實驗室多台電腦可改選 Download Image，下載一次完整安裝檔）

![Vivado 安裝 2](images/vivado_2_login.png)

**③ 產品選 Vivado**

![Vivado 安裝 3](images/vivado_3_product.png)

**④ 選 Vivado ML Standard**

![Vivado 安裝 4](images/vivado_4_edition.png)

**⑤ 元件只勾 7 Series → Artix-7 FPGAs，與 Install Cable Drivers**（下載約 17 GB、需約 61 GB 硬碟）。安裝驅動時先拔掉板子的 USB 線。

![Vivado 安裝 5](images/vivado_5_devices.png)

**⑥ 兩個 I Agree 都勾 → Next → 選安裝位置（例如 `C:\FPGA`，不要有中文或空格）→ Install**，依網路速度約 1 小時以上。

![Vivado 安裝 6](images/vivado_6_license.png)

---

## 7. 用 Vivado 產生燒錄檔

**① 從開始選單開啟 Vivado 2025.2**

![開啟 Vivado](images/build_0_open_vivado.png)

**② 在視窗下方 Tcl Console 的輸入列輸入兩行指令**（每行按 Enter；路徑用正斜線 `/`）

```tcl
cd C:/fpga_work/cpu_fpga
source build.tcl
```

![Tcl Console](images/build_1_tcl.png)

**③ 等待 5–15 分鐘**：會跳出 Tcl Command 進度視窗（先顯示 `Initializing project…`，接著是合成、實作），不要按 Cancel。

![建置中](images/build_2_running.png)

**④ 完成**：右上角出現 `write_bitstream Complete`，Project Summary 的 Synthesis、Implementation 都是 Complete。Tcl Console 往上捲可以看到 `DONE: build/cpu_top_arty.bit`。

![建置完成](images/build_3_done.png)

`build.tcl` 做的事：建立專案（xc7a100tcsg324-1）→ 加入 hw/*.v、MEMORY_PRELOAD.mem（編譯好的 hello.c）、腳位 XDC → 合成 → 實作 → 產生 bitstream。學生模組以 SystemVerilog 編譯，與 Verilator 相容。

出現 ERROR 時：開啟 `build/vivado/cofpga_arty.xpr`，在 Messages 分頁看錯誤訊息。

---

## 8. 燒錄到板子並檢查燈號

**① 接上 USB 線（J10），點左側 Open Hardware Manager → Open Target → Auto Connect**

![Auto Connect](images/program_1_autoconnect.png)

**② 連上後 Hardware 視窗出現 xc7a100t_0，點 Program Device → xc7a100t_0**

![Program Device 選單](images/program_2_menu.png)

**③ Bitstream file 自動帶入 cpu_top_arty.bit → Program**（Debug probes file 空白即可）

![Program Device 對話框](images/program_3_dialog.png)

**④ 完成**：xc7a100t_0 狀態為 Programmed。

![燒錄完成](images/program_4_done.png)

**⑤ 檢查板子燈號**

![板子綠燈](images/board_green.jpg)

| RGB LED（LD0） | LD4–LD7 | 意義 |
|---|---|---|
| 藍 | 0010 | 自我測試中；若一直停在藍燈，CPU 沒寫出正確的值（多半是 lui 或 sw） |
| 紅 | 全部閃爍 | 自我測試失敗，資料路徑有錯 |
| **綠** | **跑馬燈** | **成功，CPU 正在執行 main，等待 Tera Term 輸入** |
| 青（綠＋藍） | 全亮 | main 已結束 |

燒錄內容斷電後會消失，重新接電要再燒一次。

---

## 9. 安裝 Tera Term 並連線驗收

### 9.1 安裝（可在課前完成）

安裝檔 `tera-term.exe` 已放在[課程雲端](https://drive.google.com/drive/folders/1Gvidqu4_A1oPjXal06ZeyBTrnEQH-w8V?usp=sharing)的 `安裝檔` 資料夾，下載後執行。

**① 選 I accept the agreement → Next**

![Tera Term 安裝 1](images/teraterm_1_license.png)

**② 安裝位置用預設 → Next**

![Tera Term 安裝 2](images/teraterm_2_dir.png)

**③ 語言選 Chinese (Traditional) → Next；開始選單資料夾用預設 → Next**

![Tera Term 安裝 3](images/teraterm_3_lang.png)
![Tera Term 安裝 4](images/teraterm_4_menu_folder.png)

**④ 勾 Create Tera Term shortcut to Desktop → Next → Install**

![Tera Term 安裝 5](images/teraterm_5_tasks.png)
![Tera Term 安裝 6](images/teraterm_6_install.png)

### 9.2 連線

**① 開啟 Tera Term，選「序列埠」，連接埠選 USB Serial Port**（COM 號碼每台電腦不同）

![選擇序列埠](images/teraterm_7_serial.png)

**② 設定 → 序列埠**

![設定選單](images/teraterm_8_setup_menu.png)

**③ 速率改成 115200**（8 位元、無同位、1 停止位元）→ 確定

![速率設定](images/teraterm_9_baud.png)

**看到下面這個出廠示範選單？** 代表執行的是板子 Flash 裡的出廠程式（按到左上角 PROG 鈕或重新上電），請回到第 8 節重新 Program Device。

![出廠示範](images/teraterm_10_factory_demo.png)

**④ 按板子右上角紅色 RESET 鈕**，出現 `Enter A to show intro:`

![等待輸入](images/teraterm_11_prompt.png)

**⑤ 輸入大寫 A**，印出 HELLO WORLD 與費氏數列，完成！

![HELLO WORLD](images/teraterm_12_hello.png)

---

## 10. 延伸：Pipeline CPU（Lab4）上 FPGA

> 這一節是**延伸題**。完成單週期 CPU 上板（第 9 節）之後，有興趣的同學可以把 CPU 改成五級管線，用同一個 FPGA 平台執行同一個 C 程式。

### 10.1 Lab4 要做什麼

把單週期 CPU 切成五個階段，每個時脈每個階段各處理一條指令：

| 階段 | 做什麼 |
|---|---|
| IF | 用 PC 取指令 |
| ID | 解碼、讀暫存器、產生立即值；**分支、jal、jalr 在這裡決定** |
| EX | ALU 運算 |
| MEM | 讀寫資料記憶體 |
| WB | 寫回暫存器 |

管線會帶來三種問題，Lab4 要求解決：

| 問題 | 例子 | 解法 |
|---|---|---|
| 資料相依（write-use） | `add x1,x1,x2` 後面馬上 `add x1,x1,x3` | **Forwarding**：直接把還沒寫回的結果轉送給 EX |
| 載入後使用（load-use） | `lw x1,0(sp)` 後面馬上用 x1 | **Stall**：插入一個空泡（bubble），等資料讀出來 |
| 分支 | 分支成立時，後面已經抓進來的指令是錯的 | **Flush**：清掉 IF/ID 裡那條指令 |

官方參考架構（不一定要照著做，README 寫明「只要能正確執行即可」）：

![Lab4 架構圖](images/lab4_architecture.png)

（圖片來源：CO2026 Lab4）

**本教學的設計**：沿用第 4 節完成的 Lab3 模組（ALU、ALUCtrl、ImmGen、Control、Mux、Adder…，已含 lui、slli），只新增管線相關模組。分支、jal、jalr 在 ID 決定，成立時損失 1 個時脈。

| 新增模組 | 作用 |
|---|---|
| IF_ID_Reg、ID_EX_Reg、EX_MEM_Reg、MEM_WB_Reg | 四組管線暫存器，把資料與控制訊號往下一階段傳 |
| Forwarding_Unit | 決定 EX 與 ID 的運算元要不要從後面的階段轉送 |
| HazardDetection | 決定 ID 要不要停一個時脈（load-use、分支需要的值還沒算好） |
| PipelineCPU.v | 頂層接線 |

### 10.2 準備 Lab4 資料夾

```bash
cp -r ~/CO2026/Lab4/lab4_template ~/lab4
cd ~/lab4
# 用自己 Lab3 的基本模組蓋掉 Lab4 範本中的同名檔案
cp ~/lab3/{PC,Adder,Mux2to1,Mux3to1,ShiftLeftOne,BranchComp,ALU,ALUCtrl,ImmGen,Control}.v .
# Lab4 範本沒有測試程式，先用 Lab3 的
cp ~/lab3/TEST_INSTRUCTIONS.txt .
```

> Lab4 範本附的 Control.v、ALU.v 是另一種寫法（auipc 在 ALU 裡算），和本教學的 Lab3 模組介面不同，所以直接用 Lab3 的版本取代。
> Register.v、InstructionMemory.v、DataMemory.v 和 Lab3 相同，不能修改。

### 10.3 管線暫存器

> 程式碼標記同第 4.3 節：`TODO` 區塊是要自己寫的部分，內容為參考寫法，只要第 10.7 節的測試通過，也可以用自己的設計。Lab4 範本的管線暫存器、Hazard Detection 接腳和本教學不同，README 允許依自己的設計修改接腳，所以這些模組整個都在 TODO 區塊內。

每組暫存器在時脈上升沿把輸入存起來；`rst = 0` 時清成 0（等於一條什麼都不做的指令）。

- **IF/ID**：`stall` 時保持不變（重新解碼同一條指令）；`flush` 時清成 0（丟掉抓錯的指令）。
- **ID/EX**：`flush` 時清成 0，在 EX 插入一個空泡。

#### IF_ID_Reg.v

```verilog
// IF/ID 管線暫存器
//   stall：保持原值（load-use 或分支需要的值還沒好，ID 要重新解碼同一條指令）
//   flush：清成 0（分支成立 / jal / jalr 時，IF 已經抓進來的下一條指令是錯的）
module IF_ID_Reg (
    // ==== TODO：參考寫法（開始）====
    // 範本的接腳沒有 stall、flush，這裡自己加上（Lab4 README 允許修改接腳）
    input             clk,
    input             rst,
    input             stall,
    input             flush,
    input      [31:0] pc_i,
    input      [31:0] pc_4_i,
    input      [31:0] inst_i,
    output reg [31:0] pc_o,
    output reg [31:0] pc_4_o,
    output reg [31:0] inst_o
);
    always @(posedge clk or negedge rst) begin
        // 範本在 rst 時「保持原值」，開機時內容是未知值；改成清 0 比較安全
        if (!rst) begin
            pc_o <= 32'd0; pc_4_o <= 32'd0; inst_o <= 32'd0;
        // stall 優先於 flush：停住時，ID 那條分支還沒決定，不能把 IF 的指令丟掉
        end else if (stall) begin
            pc_o <= pc_o; pc_4_o <= pc_4_o; inst_o <= inst_o;
        end else if (flush) begin
            // inst = 0 的 opcode 是 0000000，Control 輸出全 0 → 什麼都不做（等於 nop）
            pc_o <= 32'd0; pc_4_o <= 32'd0; inst_o <= 32'd0;
        end else begin
            pc_o <= pc_i; pc_4_o <= pc_4_i; inst_o <= inst_i;
        end
    end
    // ==== TODO：參考寫法（結束）====
endmodule
```

#### ID_EX_Reg.v

除了資料，也要把 rs1、rs2 的編號傳下去給 Forwarding_Unit 判斷；`link` 是 jal/jalr/auipc/lui 要寫回的值（在 ID 先算好）。

```verilog
// ID/EX 管線暫存器
//   flush：ID 要 stall 時，送一個空泡（所有控制訊號 = 0）進 EX，
//          這樣停住的那條指令不會被執行兩次
module ID_EX_Reg (
    // ==== TODO：參考寫法（開始）====
    // 接腳和範本不同（Lab4 README 允許修改）：
    //   新增 flush、rs1/rs2（給 Forwarding_Unit 比對）、link（jal/jalr/auipc/lui 的寫回值）
    //   拿掉 pc、pc_4、isU（link 值已經在 ID 算好，EX 不需要 PC）
    input             clk,
    input             rst,
    input             flush,
    // 控制訊號
    input             regWrite_i,
    input             memRead_i,
    input             memWrite_i,
    input      [1:0]  memtoReg_i,
    input      [1:0]  ALUOp_i,
    input             ALUSrc_i,
    // 資料
    input      [31:0] rd1_i,
    input      [31:0] rd2_i,
    input      [31:0] imm_i,
    input      [31:0] link_i,      // PC+4（jal/jalr）、PC+imm（auipc）、imm（lui）
    input      [4:0]  rs1_i,       // Forwarding_Unit 要用 rs1、rs2 和後面的 rd 比對
    input      [4:0]  rs2_i,
    input      [4:0]  rd_i,
    input      [2:0]  funct3_i,    // ALUCtrl 在 EX 才用到，所以要往下傳
    input             funct7_i,
    output reg        regWrite_o,
    output reg        memRead_o,
    output reg        memWrite_o,
    output reg [1:0]  memtoReg_o,
    output reg [1:0]  ALUOp_o,
    output reg        ALUSrc_o,
    output reg [31:0] rd1_o,
    output reg [31:0] rd2_o,
    output reg [31:0] imm_o,
    output reg [31:0] link_o,
    output reg [4:0]  rs1_o,
    output reg [4:0]  rs2_o,
    output reg [4:0]  rd_o,
    output reg [2:0]  funct3_o,
    output reg        funct7_o
);
    always @(posedge clk or negedge rst) begin
        // 重置與 flush 分成兩個分支，不寫成 if (!rst || flush)：
        // 非同步重置的 always 區塊裡，重置條件要單獨判斷，yosys 等合成工具才認得出來
        if (!rst) begin
            regWrite_o <= 1'b0; memRead_o <= 1'b0; memWrite_o <= 1'b0;
            memtoReg_o <= 2'b00; ALUOp_o <= 2'b00; ALUSrc_o <= 1'b0;
            rd1_o <= 32'd0; rd2_o <= 32'd0; imm_o <= 32'd0; link_o <= 32'd0;
            rs1_o <= 5'd0; rs2_o <= 5'd0; rd_o <= 5'd0; funct3_o <= 3'd0; funct7_o <= 1'b0;
        end else if (flush) begin
            // 空泡：regWrite、memWrite 都是 0，這條「指令」不會改到任何狀態
            regWrite_o <= 1'b0; memRead_o <= 1'b0; memWrite_o <= 1'b0;
            memtoReg_o <= 2'b00; ALUOp_o <= 2'b00; ALUSrc_o <= 1'b0;
            rd1_o <= 32'd0; rd2_o <= 32'd0; imm_o <= 32'd0; link_o <= 32'd0;
            rs1_o <= 5'd0; rs2_o <= 5'd0; rd_o <= 5'd0; funct3_o <= 3'd0; funct7_o <= 1'b0;
        end else begin
            regWrite_o <= regWrite_i; memRead_o <= memRead_i; memWrite_o <= memWrite_i;
            memtoReg_o <= memtoReg_i; ALUOp_o <= ALUOp_i; ALUSrc_o <= ALUSrc_i;
            rd1_o <= rd1_i; rd2_o <= rd2_i; imm_o <= imm_i; link_o <= link_i;
            rs1_o <= rs1_i; rs2_o <= rs2_i; rd_o <= rd_i; funct3_o <= funct3_i; funct7_o <= funct7_i;
        end
    end
    // ==== TODO：參考寫法（結束）====
endmodule
```

#### EX_MEM_Reg.v

`funct3` 傳到 MEM 階段，是為了在 FPGA 上判斷 lbu。

```verilog
// EX/MEM 管線暫存器
module EX_MEM_Reg (
    // ==== TODO：參考寫法（開始）====
    // 接腳和範本不同（Lab4 README 允許修改）：
    //   ALU 結果與 link 值在 EX 就合併成 result，不用再傳 pc_4
    //   新增 funct3（FPGA 版判斷 lbu 用）
    input             clk,
    input             rst,
    input             regWrite_i,
    input             memRead_i,
    input             memWrite_i,
    input      [1:0]  memtoReg_i,
    input      [31:0] result_i,     // ALU 結果；memtoReg = 10 時是 link 值
    input      [31:0] storeData_i,  // sw 要寫的 rs2（已經過轉送，可能是剛算好的新值）
    input      [4:0]  rd_i,
    input      [2:0]  funct3_i,     // lbu 要在 MEM 階段判斷（FPGA 用）
    output reg        regWrite_o,
    output reg        memRead_o,
    output reg        memWrite_o,
    output reg [1:0]  memtoReg_o,
    output reg [31:0] result_o,
    output reg [31:0] storeData_o,
    output reg [4:0]  rd_o,
    output reg [2:0]  funct3_o
);
    always @(posedge clk or negedge rst) begin
        if (!rst) begin
            regWrite_o <= 1'b0; memRead_o <= 1'b0; memWrite_o <= 1'b0; memtoReg_o <= 2'b00;
            result_o <= 32'd0; storeData_o <= 32'd0; rd_o <= 5'd0; funct3_o <= 3'd0;
        end else begin
            regWrite_o <= regWrite_i; memRead_o <= memRead_i; memWrite_o <= memWrite_i; memtoReg_o <= memtoReg_i;
            result_o <= result_i; storeData_o <= storeData_i; rd_o <= rd_i; funct3_o <= funct3_i;
        end
    end
    // ==== TODO：參考寫法（結束）====
endmodule
```

#### MEM_WB_Reg.v

```verilog
// MEM/WB 管線暫存器
module MEM_WB_Reg (
    // ==== TODO：參考寫法（開始）====
    // 接腳和範本不同（Lab4 README 允許修改）：結果已合併成 result，不用再傳 pc_4
    input             clk,
    input             rst,
    input             regWrite_i,
    input      [1:0]  memtoReg_i,
    input      [31:0] result_i,
    input      [31:0] memData_i,
    input      [4:0]  rd_i,
    output reg        regWrite_o,
    output reg [1:0]  memtoReg_o,
    output reg [31:0] result_o,
    output reg [31:0] memData_o,
    output reg [4:0]  rd_o
);
    always @(posedge clk or negedge rst) begin
        if (!rst) begin
            regWrite_o <= 1'b0; memtoReg_o <= 2'b00; result_o <= 32'd0; memData_o <= 32'd0; rd_o <= 5'd0;
        end else begin
            regWrite_o <= regWrite_i; memtoReg_o <= memtoReg_i; result_o <= result_i;
            memData_o <= memData_i; rd_o <= rd_i;
        end
    end
    // ==== TODO：參考寫法（結束）====
endmodule
```

### 10.4 Forwarding Unit

| 情況 | 轉送來源 | ex_Forward |
|---|---|---|
| 前一條指令（在 MEM）要寫的 rd = 這條的 rs | EX/MEM 的結果 | 10 |
| 前兩條指令（在 WB）要寫的 rd = 這條的 rs | MEM/WB 要寫回的值 | 01 |
| 都沒有 | 暫存器讀出的值 | 00 |

兩個都符合時，用**比較新**的（EX/MEM）。rd = x0 不轉送。
ID 階段只需要從 EX/MEM 轉送：在 WB 的值會在時脈下降沿寫進暫存器（Register.v 在 negedge 寫入），ID 在同一個時脈的後半就讀得到。

```verilog
// Forwarding Unit：決定運算元要不要從後面的階段「轉送」，不等寫回暫存器
//   EX 階段：ex_ForwardA/B  00 = 暫存器讀出的值、01 = MEM/WB、10 = EX/MEM
//   ID 階段：id_ForwardA/B  1 = 從 EX/MEM 轉送（branch / jalr 在 ID 就要比較）
module Forwarding_Unit (
    // 以下接腳沿用範本，只多加 mem_MemRead
    input      [4:0] id_R1,
    input      [4:0] id_R2,
    input      [4:0] ex_R1,
    input      [4:0] ex_R2,
    input      [4:0] mem_Rd,
    input      [4:0] wb_Rd,
    input            mem_RegWrite,
    input            mem_MemRead,   // 新增：MEM 的 lw 資料還沒讀出，不能轉送給 ID
    input            wb_RegWrite,
    output reg       id_ForwardA,
    output reg       id_ForwardB,
    output reg [1:0] ex_ForwardA,
    output reg [1:0] ex_ForwardB
);
    // ==== TODO：參考寫法（開始）====
    // 只有「真的會寫暫存器」且「rd 不是 x0」的指令才需要轉送：
    // x0 永遠是 0，就算有指令寫 x0 也不能把結果轉送出去
    wire mem_ok = mem_RegWrite && (mem_Rd != 5'd0);
    wire wb_ok  = wb_RegWrite  && (wb_Rd  != 5'd0);
    always @(*) begin
        // EX 階段：EX/MEM 和 MEM/WB 都符合時，選 EX/MEM（較新的結果）
        // 例：add x1,..; add x1,..; add x2,x1,..  → 第三條要用第二條的 x1
        if      (mem_ok && mem_Rd == ex_R1) ex_ForwardA = 2'b10;
        else if (wb_ok  && wb_Rd  == ex_R1) ex_ForwardA = 2'b01;
        else                                ex_ForwardA = 2'b00;
        if      (mem_ok && mem_Rd == ex_R2) ex_ForwardB = 2'b10;
        else if (wb_ok  && wb_Rd  == ex_R2) ex_ForwardB = 2'b01;
        else                                ex_ForwardB = 2'b00;
        // ID 階段：只需要從 EX/MEM 轉送。
        //   WB 的值：Register.v 在時脈下降沿寫入，ID 在同一個時脈後半就讀得到新值
        //   MEM 是 lw：資料要到 MEM 結束才有，轉送不了 → 交給 HazardDetection 停一拍
        id_ForwardA = mem_ok && !mem_MemRead && (mem_Rd == id_R1);
        id_ForwardB = mem_ok && !mem_MemRead && (mem_Rd == id_R2);
    end
    // ==== TODO：參考寫法（結束）====
endmodule
```

### 10.5 Hazard Detection

| 情況 | 為什麼轉送不夠 | 處理 |
|---|---|---|
| load-use：EX 是 lw，ID 要用它的 rd | lw 的資料要到 MEM 結束才有 | 停 1 個時脈 |
| ID 是分支／jalr，EX 的指令正要寫它要用的暫存器 | 分支在 ID 就要比較，EX 的結果還沒算完 | 停 1 個時脈 |
| ID 是分支／jalr，MEM 的 lw 正要讀它要用的暫存器 | 資料要到 MEM 結束才有 | 停 1 個時脈 |

停的時候：PC 與 IF/ID 保持不變，ID/EX 清成空泡。

```verilog
// Hazard Detection Unit：決定 ID 要不要停一個時脈（轉送解決不了的情況）
//   1. load-use      ：EX 是 lw，ID 這條要用它的 rd
//   2. branch / jalr ：在 ID 就要比較／算目標，但需要的值
//                      (a) 還在 EX 計算中，或
//                      (b) 是 MEM 的 lw 正在讀的
//   停住時：PC 與 IF/ID 保持不變，ID/EX 送入空泡
module HazardDetection (
    // ==== TODO：參考寫法（開始）====
    // 接腳和範本不同（Lab4 README 允許修改）：
    //   新增 id_isBranch、id_isJalr、ex_RegWrite、ex_MemRead；
    //   範本的 RePC、Flush_HD 合併成一個 stall 輸出，由 PipelineCPU.v 分給 PC、IF/ID、ID/EX
    input      [4:0] id_R1,
    input      [4:0] id_R2,
    input            id_isBranch,    // beq / bne / blt / bge（用到 rs1、rs2）
    input            id_isJalr,      // jalr（只用到 rs1）
    input      [4:0] ex_Rd,
    input            ex_RegWrite,
    input            ex_MemRead,
    input      [4:0] mem_Rd,
    input            mem_MemRead,
    output           stall
);
    // 先算「誰的 rd 撞到 ID 要讀的暫存器」；x0 不算相依
    wire ex_hit1  = (ex_Rd  != 5'd0) && (ex_Rd  == id_R1);
    wire ex_hit2  = (ex_Rd  != 5'd0) && (ex_Rd  == id_R2);
    wire mem_hit1 = (mem_Rd != 5'd0) && (mem_Rd == id_R1);
    wire mem_hit2 = (mem_Rd != 5'd0) && (mem_Rd == id_R2);

    // 情況 1：lw 在 EX，資料要 2 拍後（MEM 結束）才有，下一條在 EX 時拿不到 → 停 1 拍
    //        （停完之後 lw 到了 WB，就能用 MEM/WB 轉送）
    wire load_use   = ex_MemRead && (ex_hit1 || ex_hit2);
    // 情況 2a：分支在 ID 就比較，但前一條（在 EX）的結果這個時脈才算出來 → 停 1 拍，
    //         下一拍那條到了 MEM，就能用 EX/MEM → ID 轉送
    //         jalr 只看 rs1，所以只檢查 hit1
    wire br_ex      = ex_RegWrite && ((id_isBranch && (ex_hit1 || ex_hit2)) || (id_isJalr && ex_hit1));
    // 情況 2b：lw 在 MEM，資料這個時脈結束才讀出 → 再停 1 拍，等它到 WB
    //         （lw 後面緊接分支時，2a 和 2b 會連續觸發，共停 2 拍）
    wire br_memload = mem_MemRead && ((id_isBranch && (mem_hit1 || mem_hit2)) || (id_isJalr && mem_hit1));

    assign stall = load_use || br_ex || br_memload;
    // ==== TODO：參考寫法（結束）====
endmodule
```

### 10.6 PipelineCPU.v

接線方式：

| 階段 | 重點 |
|---|---|
| IF | 下一個 PC 從 PC+4、分支／jal 目標、jalr 目標三選一；stall 時保持原值；分支成立且沒有 stall 時 flush IF/ID |
| ID | BranchComp 與 jalr 的 rs1 都用轉送後的值；`m_Mux_Link` 先算好 jal/jalr/auipc/lui 要寫回的值 |
| EX | ALU 兩個運算元先經過轉送多工器；jal/jalr/auipc/lui 的結果改用 link 值往下傳，這樣後面的指令可以直接轉送 |
| MEM | 資料記憶體的位址是 EX/MEM 的結果，寫入資料是轉送後的 rs2 |
| WB | lw 寫回記憶體資料，其他寫回結果 |

`m_Register` 的名稱與 `assign r = m_Register.regs;` 不能改，testbench 靠它檢查答案。

```verilog
// ============================================================
// PipelineCPU.v（CO2026 Lab4）
// 五級管線（IF / ID / EX / MEM / WB），沿用 Lab3 的模組
//   - branch、jal、jalr 在 ID 決定（成立時只損失 1 個時脈）
//   - Forwarding_Unit：EX/MEM、MEM/WB → EX；EX/MEM → ID（branch / jalr）
//   - HazardDetection：load-use、branch/jalr 資料未就緒時 stall
//   - 也支援 lui、slli（FPGA 的 C 程式需要）
// ============================================================
module PipelineCPU (
    input clk,
    input start,
    output signed [31:0] r [0:31]
);

// When input start is zero, cpu should reset (rst is active low)

// ==== TODO：參考寫法（開始）====
// 範本的接線是單週期加上管線暫存器的半成品，本教學全部重新接。
// wire 命名規則：前綴表示「在哪個階段」（id_、ex_、mem_、wb_），
// 同一個訊號在不同階段是不同的線，除錯時一看就知道是哪一級的值。
// ---------------- wires ----------------
wire [31:0] inst;
wire [31:0] pc, pc_plus4, pc_target, pc_next;
wire        stall;
wire [1:0]  PCSel;
wire [31:0] readData1, readData2, id_a, id_b;
wire [31:0] imm, imm_shifted, branch_target, jalr_target, id_link;
wire        BrEq, BrLT;
wire        id_memRead, id_memWrite, id_ALUSrc, id_regWrite;
wire [1:0]  id_memtoReg, id_ALUOp;
wire        id_ForwardA, id_ForwardB;
wire        ex_regWrite, ex_memRead, ex_memWrite, ex_ALUSrc, ex_funct7, zero;
wire [1:0]  ex_memtoReg, ex_ALUOp, ex_ForwardA, ex_ForwardB;
wire [31:0] ex_rd1, ex_rd2, ex_imm, ex_link, ex_a, ex_b, alu_b, alu_out, ex_result;
wire [4:0]  ex_rs1, ex_rs2, ex_rd;
wire [2:0]  ex_funct3;
wire [3:0]  ALUCtl;
wire        mem_regWrite, mem_memRead, mem_memWrite;
wire [1:0]  mem_memtoReg;
wire [31:0] mem_result, mem_storeData, mem_data;
wire [4:0]  mem_rd;
wire [2:0]  mem_funct3;
wire        wb_regWrite;
wire [1:0]  wb_memtoReg;
wire [31:0] wb_result, wb_memData, wb_data;
wire [4:0]  wb_rd;
wire [31:0] id_pc, id_pc4, id_inst;

InstructionMemory m_InstMem(.readAddr(pc), .inst(inst));
// ======================= IF stage =======================

PC m_PC(.clk(clk), .rst(start), .pc_i(pc_next), .pc_o(pc));
Adder m_Adder_PC4(.a(pc), .b(32'd4), .sum(pc_plus4));

// 下一個 PC：PC+4、分支／jal 目標、jalr 目標（後兩者都在 ID 算好）
// PCSel 來自 ID 的 Control，所以分支成立時，下一個時脈就從目標位址開始抓
Mux3to1 #(.size(32)) m_Mux_PC(
    .sel(PCSel), .s0(pc_plus4), .s1(branch_target), .s2(jalr_target), .out(pc_target)
);
// stall 時 PC 保持原值（PC.v 沒有 enable 腳，所以用多工器把自己接回去）
Mux2to1 #(.size(32)) m_Mux_Stall(.sel(stall), .s0(pc_target), .s1(pc), .out(pc_next));

// 分支成立時，IF 剛抓進來的是 PC+4 那條（錯的）→ 清掉。
// 但如果這拍 stall，代表 ID 的分支用的值還沒好、PCSel 不可信，不能 flush
wire flush_IF = (PCSel != 2'b00) && !stall;   // taken branch / jal / jalr

IF_ID_Reg m_IF_ID(
    .clk(clk), .rst(start), .stall(stall), .flush(flush_IF),
    .pc_i(pc), .pc_4_i(pc_plus4), .inst_i(inst),
    .pc_o(id_pc), .pc_4_o(id_pc4), .inst_o(id_inst)
);

// ======================= ID stage =======================
wire [4:0]  id_rs1 = id_inst[19:15];
wire [4:0]  id_rs2 = id_inst[24:20];
wire [4:0]  id_rd  = id_inst[11:7];
// HazardDetection 要知道這條是不是 branch / jalr（它們在 ID 就要用到暫存器的值）
wire        id_isBranch = (id_inst[6:0] == 7'b1100011);
wire        id_isJalr   = (id_inst[6:0] == 7'b1100111);
wire        id_isAUIPC  = (id_inst[6:0] == 7'b0010111);
wire        id_isLUI    = (id_inst[6:0] == 7'b0110111);
// ==== TODO：參考寫法（結束）====

// For Student:
// Do not change the Register instance name!
// Or you will fail validation.
// ==== TODO：參考寫法（開始）====
// 讀在 ID（id_rs1、id_rs2），寫在 WB（wb_rd、wb_data）：寫入的是「早三條」的指令結果
Register m_Register(
    .clk(clk), .rst(start), .regWrite(wb_regWrite),
    .readReg1(id_rs1), .readReg2(id_rs2), .writeReg(wb_rd),
    .writeData(wb_data), .readData1(readData1), .readData2(readData2)
);

// branch / jalr 的運算元：需要時從 EX/MEM 轉送（前一條還沒寫回的結果）
Mux2to1 #(.size(32)) m_Mux_IdA(.sel(id_ForwardA), .s0(readData1), .s1(mem_result), .out(id_a));
Mux2to1 #(.size(32)) m_Mux_IdB(.sel(id_ForwardB), .s0(readData2), .s1(mem_result), .out(id_b));

// 分支在 ID 比較，用的是轉送後的 id_a、id_b
BranchComp m_BranchComp(.A(id_a), .B(id_b), .BrEq(BrEq), .BrLT(BrLT));
ImmGen m_ImmGen(.inst(id_inst), .imm(imm));
ShiftLeftOne m_ShiftLeftOne(.i(imm), .o(imm_shifted));
// 單週期時 jalr 目標由 ALU 算；管線中 ALU 在 EX，太晚了，所以在 ID 另加一個加法器
Adder m_Adder_Branch(.a(id_pc), .b(imm_shifted), .sum(branch_target));   // branch / jal / auipc
Adder m_Adder_Jalr(.a(id_a), .b(imm), .sum(jalr_target));               // jalr

Control m_Control(
    .opcode(id_inst[6:0]), .funct3(id_inst[14:12]), .BrEq(BrEq), .BrLT(BrLT),
    .memRead(id_memRead), .memtoReg(id_memtoReg), .ALUOp(id_ALUOp), .memWrite(id_memWrite),
    .ALUSrc(id_ALUSrc), .regWrite(id_regWrite), .PCSel(PCSel)
);

// link 值在 ID 先算好（memtoReg = 10 用）：PC+4（jal/jalr）、PC+imm（auipc）、imm（lui）
// 這樣後面的階段就不用再傳 PC
Mux3to1 #(.size(32)) m_Mux_Link(
    .sel({id_isLUI, id_isAUIPC}), .s0(id_pc4), .s1(branch_target), .s2(imm_shifted), .out(id_link)
);

HazardDetection m_HazardDetection(
    .id_R1(id_rs1), .id_R2(id_rs2), .id_isBranch(id_isBranch), .id_isJalr(id_isJalr),
    .ex_Rd(ex_rd), .ex_RegWrite(ex_regWrite), .ex_MemRead(ex_memRead),
    .mem_Rd(mem_rd), .mem_MemRead(mem_memRead), .stall(stall)
);

// stall 時把 ID/EX 清成空泡（flush = stall），ID 那條指令下一拍會重新解碼
ID_EX_Reg m_ID_EX(
    .clk(clk), .rst(start), .flush(stall),
    .regWrite_i(id_regWrite), .memRead_i(id_memRead), .memWrite_i(id_memWrite),
    .memtoReg_i(id_memtoReg), .ALUOp_i(id_ALUOp), .ALUSrc_i(id_ALUSrc),
    .rd1_i(readData1), .rd2_i(readData2), .imm_i(imm), .link_i(id_link),
    .rs1_i(id_rs1), .rs2_i(id_rs2), .rd_i(id_rd), .funct3_i(id_inst[14:12]), .funct7_i(id_inst[30]),
    .regWrite_o(ex_regWrite), .memRead_o(ex_memRead), .memWrite_o(ex_memWrite),
    .memtoReg_o(ex_memtoReg), .ALUOp_o(ex_ALUOp), .ALUSrc_o(ex_ALUSrc),
    .rd1_o(ex_rd1), .rd2_o(ex_rd2), .imm_o(ex_imm), .link_o(ex_link),
    .rs1_o(ex_rs1), .rs2_o(ex_rs2), .rd_o(ex_rd), .funct3_o(ex_funct3), .funct7_o(ex_funct7)
);

// ======================= EX stage =======================

Forwarding_Unit m_Forwarding_Unit(
    .id_R1(id_rs1), .id_R2(id_rs2), .ex_R1(ex_rs1), .ex_R2(ex_rs2),
    .mem_Rd(mem_rd), .wb_Rd(wb_rd), .mem_RegWrite(mem_regWrite), .mem_MemRead(mem_memRead),
    .wb_RegWrite(wb_regWrite),
    .id_ForwardA(id_ForwardA), .id_ForwardB(id_ForwardB),
    .ex_ForwardA(ex_ForwardA), .ex_ForwardB(ex_ForwardB)
);

// 轉送多工器：00 = 暫存器讀出值、01 = MEM/WB（wb_data）、10 = EX/MEM（mem_result）
Mux3to1 #(.size(32)) m_Mux_FwdA(.sel(ex_ForwardA), .s0(ex_rd1), .s1(wb_data), .s2(mem_result), .out(ex_a));
Mux3to1 #(.size(32)) m_Mux_FwdB(.sel(ex_ForwardB), .s0(ex_rd2), .s1(wb_data), .s2(mem_result), .out(ex_b));
// ALUSrc 多工器放在轉送「之後」：立即值不需要轉送，但 sw 要寫的 rs2（ex_b）需要
Mux2to1 #(.size(32)) m_Mux_ALU(.sel(ex_ALUSrc), .s0(ex_b), .s1(ex_imm), .out(alu_b));

ALUCtrl m_ALUCtrl(.ALUOp(ex_ALUOp), .funct7(ex_funct7), .funct3(ex_funct3), .ALUCtl(ALUCtl));
ALU m_ALU(.ALUctl(ALUCtl), .A(ex_a), .B(alu_b), .ALUOut(alu_out), .zero(zero));

// 往下傳的結果：jal/jalr/auipc/lui（memtoReg = 10）改傳 link 值，其他傳 ALU 結果。
// 在這裡合併，後面的指令就能從 EX/MEM 直接轉送 link 值（例如 jal 後馬上用 ra）
Mux2to1 #(.size(32)) m_Mux_Result(.sel(ex_memtoReg[1]), .s0(alu_out), .s1(ex_link), .out(ex_result));

EX_MEM_Reg m_EX_MEM(
    .clk(clk), .rst(start),
    .regWrite_i(ex_regWrite), .memRead_i(ex_memRead), .memWrite_i(ex_memWrite), .memtoReg_i(ex_memtoReg),
    .result_i(ex_result), .storeData_i(ex_b), .rd_i(ex_rd), .funct3_i(ex_funct3),
    .regWrite_o(mem_regWrite), .memRead_o(mem_memRead), .memWrite_o(mem_memWrite), .memtoReg_o(mem_memtoReg),
    .result_o(mem_result), .storeData_o(mem_storeData), .rd_o(mem_rd), .funct3_o(mem_funct3)
);

// ======================= MEM stage =======================

DataMemory m_DataMemory(
    .rst(start), .clk(clk), .memWrite(mem_memWrite), .memRead(mem_memRead),
    .address(mem_result), .writeData(mem_storeData), .readData(mem_data)
);

MEM_WB_Reg m_MEM_WB(
    .clk(clk), .rst(start),
    .regWrite_i(mem_regWrite), .memtoReg_i(mem_memtoReg), .result_i(mem_result),
    .memData_i(mem_data), .rd_i(mem_rd),
    .regWrite_o(wb_regWrite), .memtoReg_o(wb_memtoReg), .result_o(wb_result),
    .memData_o(wb_memData), .rd_o(wb_rd)
);

// ======================= WB stage =======================
// 只剩兩種來源：lw（memtoReg = 01）寫記憶體資料，其他寫 result（ALU 或 link 值）
Mux2to1 #(.size(32)) m_Mux_WB(.sel(wb_memtoReg == 2'b01), .s0(wb_result), .s1(wb_memData), .out(wb_data));
// ==== TODO：參考寫法（結束）====


// ======= for validation =======
// == Dont change this section ==
assign r = m_Register.regs;
// ======= for vaildation =======

endmodule
```

### 10.7 測試

```bash
cd ~/lab4
make
bash /mnt/c/fpga_work/cpu_fpga/tools/print_regs.sh
```

`print_regs.sh` 看到資料夾裡有 PipelineCPU.v 會自動改測 Pipeline CPU。Lab3 的範本程式結果要和單週期一樣：t0 = 7、t1 = 10、s0 = 163、sp = 128。

範本程式幾乎沒有相依的指令，測不出 forwarding 和 stall。cpu_fpga 的 `tools/tests/` 附了三支專門製造管線問題的程式（`.s` 是組合語言，`.txt` 是轉好的機器碼）：

```bash
cp /mnt/c/fpga_work/cpu_fpga/tools/tests/hz_fwd.txt TEST_INSTRUCTIONS.txt
bash /mnt/c/fpga_work/cpu_fpga/tools/print_regs.sh
```

| 程式 | 測什麼 | 正確結果（其餘暫存器為 0） |
|---|---|---|
| hz_fwd | EX/MEM、MEM/WB 轉送、sw 資料轉送 | sp=120、t0=12、t1=24、t2=12、t3=7、t4=19、t5=99、s0=99、s1=19、s2=118 |
| hz_load | load-use（ALU、位址、sw 資料都用到剛讀出的值） | sp=112、t0=12、t1=12、t2=15、t3=12、t4=12、t5=24、a0=112、a1=112、a2=12、a3=1 |
| hz_branch | 分支／jalr 用到前一條、lw、兩條前的結果 | ra=64、sp=124、t1=6、t2=6、t3=6、s1=1、a0=64、s3=333、s4=44、s6=64（s0、s2、s5 應為 0：被跳過） |

也可以把 `.s` 貼到 Ripes（選 5-stage processor），一步一步看哪裡插入了空泡、哪裡被 flush：

**步驟 1：選 5-stage processor**（設定方式同 3.2，處理器改選 5-stage processor）

![Ripes 選 5 級管線](images/ripes_select_5stage.png)

**步驟 2：貼上 `tools/tests/hz_load.s`，切到 Processor 分頁，按「執行一個時脈」6 次**

![Ripes 管線停頓](images/ripes_pipeline_stall.png)

資料路徑上方依序標出 IF、ID、EX、MEM、WB 各階段正在處理的指令：

| 階段 | 指令 | 說明 |
|---|---|---|
| MEM | `lw t1, 0(sp)` | 正在從記憶體讀出 t1 |
| EX | **nop (stall)** | Hazard Detection 插入的空泡 |
| ID | `addi t2, t1, 3` | 要用 t1，但 t1 還沒讀出來，所以停在 ID 一個時脈 |

這就是 10.5 節表格中的 **load-use**：lw 的資料要到 MEM 結束才有，就算有 forwarding 也來不及，只能停一個時脈。下一個時脈 lw 進到 WB，t1 就能轉送給 addi。

切回 Editor 也看得到同樣的情況：每行右邊標出該指令所在的階段，MEM 和 ID 之間沒有指令在 EX：

![Ripes Editor 顯示各階段](images/ripes_pipeline_editor.png)

> 換成「5-stage processor w/o hazard detection」再跑一次，addi 會讀到舊的 t1，t2 的結果就錯了，可以讓學生比較看看。

### 10.8 放上 FPGA

FPGA 平台不用改：`build.tcl` 和 `run_sim.sh` 看到 `hw/PipelineCPU_FPGA.v` 會自動改用 Pipeline CPU。建議另外複製一份平台，和單週期版分開：

```bash
cd /mnt/c/fpga_work
cp -r cpu_fpga cpu_fpga_pipeline
cd cpu_fpga_pipeline/hw
rm SingleCycleCPU_FPGA.v
cp ~/lab4/{PC,Adder,Mux2to1,Mux3to1,ShiftLeftOne,BranchComp,ALU,ALUCtrl,ImmGen,Control,Register}.v .
cp ~/lab4/{IF_ID_Reg,ID_EX_Reg,EX_MEM_Reg,MEM_WB_Reg,Forwarding_Unit,HazardDetection}.v .
cp ../pipeline/PipelineCPU_FPGA.v .
nano PipelineCPU_FPGA.v
```

`PipelineCPU_FPGA.v` 和 Lab4 的 PipelineCPU.v 幾乎一樣，差別：

1. 移除 InstructionMemory、DataMemory，改接對外的記憶體埠：`readAddr` 接 IF 的 PC；`address`、`writeData`、`memRead`、`memWrite` 接 MEM 階段。
2. 移除驗證用輸出 `r`。
3. lbu：`byteMask = MEM 階段的 memRead 且 funct3 = 100`。

```verilog
// ============================================================
// PipelineCPU_FPGA.v（FPGA 頂層用，由 Lab4 Pipeline CPU 改寫）
// 資料路徑和 Lab4 的 PipelineCPU.v 相同，差別只有：
//   1. 拿掉 InstructionMemory、DataMemory，改接對外的記憶體埠
//   2. 拿掉 testbench 驗證用的輸出 r
//   3. 新增 byteMask 輸出給 lbu 用（在 MEM 階段判斷）
// 模組名稱與接腳由平台提供，和 SingleCycleCPU_FPGA 相同，不能改
// ============================================================
module PipelineCPU_FPGA (
    input         clk,
    input         start,      // 0 = 重置，1 = 執行
    output        byteMask,   // lbu 時為 1（MEM 階段）
    output        memWrite,
    output        memRead,
    output [31:0] address,
    output [31:0] writeData,
    input  [31:0] readData,
    output [31:0] readAddr,
    input  [31:0] inst
);

// ==== TODO：參考寫法（開始）====
// 以下從 Lab4 的 PipelineCPU.v 複製，再依「改」標記的地方修改
// wire 命名規則：前綴表示「在哪個階段」（id_、ex_、mem_、wb_），
// 同一個訊號在不同階段是不同的線，除錯時一看就知道是哪一級的值。
// ---------------- wires ----------------
// 改：拿掉 wire inst（現在是輸入埠）
wire [31:0] pc, pc_plus4, pc_target, pc_next;
wire        stall;
wire [1:0]  PCSel;
wire [31:0] readData1, readData2, id_a, id_b;
wire [31:0] imm, imm_shifted, branch_target, jalr_target, id_link;
wire        BrEq, BrLT;
wire        id_memRead, id_memWrite, id_ALUSrc, id_regWrite;
wire [1:0]  id_memtoReg, id_ALUOp;
wire        id_ForwardA, id_ForwardB;
wire        ex_regWrite, ex_memRead, ex_memWrite, ex_ALUSrc, ex_funct7, zero;
wire [1:0]  ex_memtoReg, ex_ALUOp, ex_ForwardA, ex_ForwardB;
wire [31:0] ex_rd1, ex_rd2, ex_imm, ex_link, ex_a, ex_b, alu_b, alu_out, ex_result;
wire [4:0]  ex_rs1, ex_rs2, ex_rd;
wire [2:0]  ex_funct3;
wire [3:0]  ALUCtl;
wire        mem_regWrite, mem_memRead, mem_memWrite;
wire [1:0]  mem_memtoReg;
wire [31:0] mem_result, mem_storeData, mem_data;
wire [4:0]  mem_rd;
wire [2:0]  mem_funct3;
wire        wb_regWrite;
wire [1:0]  wb_memtoReg;
wire [31:0] wb_result, wb_memData, wb_data;
wire [4:0]  wb_rd;
wire [31:0] id_pc, id_pc4, id_inst;

// ---- 改：對外記憶體埠（取代 InstructionMemory / DataMemory）----
// 指令記憶體在 IF 階段讀，所以 readAddr 接 IF 的 PC
assign readAddr  = pc;                                    // IF stage
// 資料記憶體在 MEM 階段存取，所以位址、資料、讀寫訊號都接 MEM 階段（mem_ 開頭）的線，
// 不是 EX 或 ID 的
assign address   = mem_result;                            // MEM stage
assign writeData = mem_storeData;
assign memWrite  = mem_memWrite;
assign memRead   = mem_memRead;
// lbu：MEM 階段是讀記憶體且 funct3 = 100。funct3 就是為了這裡才經由 ID/EX、EX/MEM 傳下來
assign byteMask  = mem_memRead & (mem_funct3 == 3'b100);  // lbu: funct3 = 100
// 讀回的資料接到 mem_data，後面的 MEM/WB 接線不用改
assign mem_data  = readData;
// ======================= IF stage =======================

PC m_PC(.clk(clk), .rst(start), .pc_i(pc_next), .pc_o(pc));
Adder m_Adder_PC4(.a(pc), .b(32'd4), .sum(pc_plus4));

// 下一個 PC：PC+4、分支／jal 目標、jalr 目標（後兩者都在 ID 算好）
// PCSel 來自 ID 的 Control，所以分支成立時，下一個時脈就從目標位址開始抓
Mux3to1 #(.size(32)) m_Mux_PC(
    .sel(PCSel), .s0(pc_plus4), .s1(branch_target), .s2(jalr_target), .out(pc_target)
);
// stall 時 PC 保持原值（PC.v 沒有 enable 腳，所以用多工器把自己接回去）
Mux2to1 #(.size(32)) m_Mux_Stall(.sel(stall), .s0(pc_target), .s1(pc), .out(pc_next));

// 分支成立時，IF 剛抓進來的是 PC+4 那條（錯的）→ 清掉。
// 但如果這拍 stall，代表 ID 的分支用的值還沒好、PCSel 不可信，不能 flush
wire flush_IF = (PCSel != 2'b00) && !stall;   // taken branch / jal / jalr

IF_ID_Reg m_IF_ID(
    .clk(clk), .rst(start), .stall(stall), .flush(flush_IF),
    .pc_i(pc), .pc_4_i(pc_plus4), .inst_i(inst),
    .pc_o(id_pc), .pc_4_o(id_pc4), .inst_o(id_inst)
);

// ======================= ID stage =======================
wire [4:0]  id_rs1 = id_inst[19:15];
wire [4:0]  id_rs2 = id_inst[24:20];
wire [4:0]  id_rd  = id_inst[11:7];
// HazardDetection 要知道這條是不是 branch / jalr（它們在 ID 就要用到暫存器的值）
wire        id_isBranch = (id_inst[6:0] == 7'b1100011);
wire        id_isJalr   = (id_inst[6:0] == 7'b1100111);
wire        id_isAUIPC  = (id_inst[6:0] == 7'b0010111);
wire        id_isLUI    = (id_inst[6:0] == 7'b0110111);

// 讀在 ID（id_rs1、id_rs2），寫在 WB（wb_rd、wb_data）：寫入的是「早三條」的指令結果
Register m_Register(
    .clk(clk), .rst(start), .regWrite(wb_regWrite),
    .readReg1(id_rs1), .readReg2(id_rs2), .writeReg(wb_rd),
    .writeData(wb_data), .readData1(readData1), .readData2(readData2)
);

// branch / jalr 的運算元：需要時從 EX/MEM 轉送（前一條還沒寫回的結果）
Mux2to1 #(.size(32)) m_Mux_IdA(.sel(id_ForwardA), .s0(readData1), .s1(mem_result), .out(id_a));
Mux2to1 #(.size(32)) m_Mux_IdB(.sel(id_ForwardB), .s0(readData2), .s1(mem_result), .out(id_b));

// 分支在 ID 比較，用的是轉送後的 id_a、id_b
BranchComp m_BranchComp(.A(id_a), .B(id_b), .BrEq(BrEq), .BrLT(BrLT));
ImmGen m_ImmGen(.inst(id_inst), .imm(imm));
ShiftLeftOne m_ShiftLeftOne(.i(imm), .o(imm_shifted));
// 單週期時 jalr 目標由 ALU 算；管線中 ALU 在 EX，太晚了，所以在 ID 另加一個加法器
Adder m_Adder_Branch(.a(id_pc), .b(imm_shifted), .sum(branch_target));   // branch / jal / auipc
Adder m_Adder_Jalr(.a(id_a), .b(imm), .sum(jalr_target));               // jalr

Control m_Control(
    .opcode(id_inst[6:0]), .funct3(id_inst[14:12]), .BrEq(BrEq), .BrLT(BrLT),
    .memRead(id_memRead), .memtoReg(id_memtoReg), .ALUOp(id_ALUOp), .memWrite(id_memWrite),
    .ALUSrc(id_ALUSrc), .regWrite(id_regWrite), .PCSel(PCSel)
);

// link 值在 ID 先算好（memtoReg = 10 用）：PC+4（jal/jalr）、PC+imm（auipc）、imm（lui）
// 這樣後面的階段就不用再傳 PC
Mux3to1 #(.size(32)) m_Mux_Link(
    .sel({id_isLUI, id_isAUIPC}), .s0(id_pc4), .s1(branch_target), .s2(imm_shifted), .out(id_link)
);

HazardDetection m_HazardDetection(
    .id_R1(id_rs1), .id_R2(id_rs2), .id_isBranch(id_isBranch), .id_isJalr(id_isJalr),
    .ex_Rd(ex_rd), .ex_RegWrite(ex_regWrite), .ex_MemRead(ex_memRead),
    .mem_Rd(mem_rd), .mem_MemRead(mem_memRead), .stall(stall)
);

// stall 時把 ID/EX 清成空泡（flush = stall），ID 那條指令下一拍會重新解碼
ID_EX_Reg m_ID_EX(
    .clk(clk), .rst(start), .flush(stall),
    .regWrite_i(id_regWrite), .memRead_i(id_memRead), .memWrite_i(id_memWrite),
    .memtoReg_i(id_memtoReg), .ALUOp_i(id_ALUOp), .ALUSrc_i(id_ALUSrc),
    .rd1_i(readData1), .rd2_i(readData2), .imm_i(imm), .link_i(id_link),
    .rs1_i(id_rs1), .rs2_i(id_rs2), .rd_i(id_rd), .funct3_i(id_inst[14:12]), .funct7_i(id_inst[30]),
    .regWrite_o(ex_regWrite), .memRead_o(ex_memRead), .memWrite_o(ex_memWrite),
    .memtoReg_o(ex_memtoReg), .ALUOp_o(ex_ALUOp), .ALUSrc_o(ex_ALUSrc),
    .rd1_o(ex_rd1), .rd2_o(ex_rd2), .imm_o(ex_imm), .link_o(ex_link),
    .rs1_o(ex_rs1), .rs2_o(ex_rs2), .rd_o(ex_rd), .funct3_o(ex_funct3), .funct7_o(ex_funct7)
);

// ======================= EX stage =======================

Forwarding_Unit m_Forwarding_Unit(
    .id_R1(id_rs1), .id_R2(id_rs2), .ex_R1(ex_rs1), .ex_R2(ex_rs2),
    .mem_Rd(mem_rd), .wb_Rd(wb_rd), .mem_RegWrite(mem_regWrite), .mem_MemRead(mem_memRead),
    .wb_RegWrite(wb_regWrite),
    .id_ForwardA(id_ForwardA), .id_ForwardB(id_ForwardB),
    .ex_ForwardA(ex_ForwardA), .ex_ForwardB(ex_ForwardB)
);

// 轉送多工器：00 = 暫存器讀出值、01 = MEM/WB（wb_data）、10 = EX/MEM（mem_result）
Mux3to1 #(.size(32)) m_Mux_FwdA(.sel(ex_ForwardA), .s0(ex_rd1), .s1(wb_data), .s2(mem_result), .out(ex_a));
Mux3to1 #(.size(32)) m_Mux_FwdB(.sel(ex_ForwardB), .s0(ex_rd2), .s1(wb_data), .s2(mem_result), .out(ex_b));
// ALUSrc 多工器放在轉送「之後」：立即值不需要轉送，但 sw 要寫的 rs2（ex_b）需要
Mux2to1 #(.size(32)) m_Mux_ALU(.sel(ex_ALUSrc), .s0(ex_b), .s1(ex_imm), .out(alu_b));

ALUCtrl m_ALUCtrl(.ALUOp(ex_ALUOp), .funct7(ex_funct7), .funct3(ex_funct3), .ALUCtl(ALUCtl));
ALU m_ALU(.ALUctl(ALUCtl), .A(ex_a), .B(alu_b), .ALUOut(alu_out), .zero(zero));

// 往下傳的結果：jal/jalr/auipc/lui（memtoReg = 10）改傳 link 值，其他傳 ALU 結果。
// 在這裡合併，後面的指令就能從 EX/MEM 直接轉送 link 值（例如 jal 後馬上用 ra）
Mux2to1 #(.size(32)) m_Mux_Result(.sel(ex_memtoReg[1]), .s0(alu_out), .s1(ex_link), .out(ex_result));

EX_MEM_Reg m_EX_MEM(
    .clk(clk), .rst(start),
    .regWrite_i(ex_regWrite), .memRead_i(ex_memRead), .memWrite_i(ex_memWrite), .memtoReg_i(ex_memtoReg),
    .result_i(ex_result), .storeData_i(ex_b), .rd_i(ex_rd), .funct3_i(ex_funct3),
    .regWrite_o(mem_regWrite), .memRead_o(mem_memRead), .memWrite_o(mem_memWrite), .memtoReg_o(mem_memtoReg),
    .result_o(mem_result), .storeData_o(mem_storeData), .rd_o(mem_rd), .funct3_o(mem_funct3)
);

// ======================= MEM stage =======================

// 改：DataMemory 已移除（改用上方的對外記憶體埠）

MEM_WB_Reg m_MEM_WB(
    .clk(clk), .rst(start),
    .regWrite_i(mem_regWrite), .memtoReg_i(mem_memtoReg), .result_i(mem_result),
    .memData_i(mem_data), .rd_i(mem_rd),
    .regWrite_o(wb_regWrite), .memtoReg_o(wb_memtoReg), .result_o(wb_result),
    .memData_o(wb_memData), .rd_o(wb_rd)
);

// ======================= WB stage =======================
// 只剩兩種來源：lw（memtoReg = 01）寫記憶體資料，其他寫 result（ALU 或 link 值）
Mux2to1 #(.size(32)) m_Mux_WB(.sel(wb_memtoReg == 2'b01), .s0(wb_result), .s1(wb_memData), .out(wb_data));
// ==== TODO：參考寫法（結束）====
// 改：拿掉驗證用的 assign r = m_Register.regs;（FPGA 版沒有輸出 r）

endmodule
```

模擬（應先看到 `[run_sim] CPU: PipelineCPU_FPGA (pipeline)`，最後一行 `[TB] PASS`）：

```bash
cd /mnt/c/fpga_work/cpu_fpga_pipeline/sim
bash run_sim.sh
```

建置與燒錄同第 7、8 節，只是路徑改成 `cpu_fpga_pipeline`：

```tcl
cd C:/fpga_work/cpu_fpga_pipeline
source build.tcl
```

建置開始後，把 Tcl Console **捲到最頂**，在 build.tcl 的程式內容（以 `#` 開頭的那幾行）下面，應出現 `INFO: building with STUDENT PIPELINE CPU`，代表自動改用 Pipeline CPU（單週期版這一行是 `INFO: building with STUDENT CPU`）：

![Pipeline 建置](images/build_pipeline_info.png)

燒錄後的燈號與 Tera Term 結果和單週期版相同：同一支 C 程式，換成管線 CPU 執行，印出的內容一模一樣（管線只影響執行速度，不影響結果）。

![Pipeline 版 HELLO WORLD](images/teraterm_pipeline_hello.png)

---

## 11. 驗收標準

- [ ] Lab3 `make` 可執行，暫存器 t0=7、t1=10、s0=163、sp=128
- [ ] `bash run_sim.sh` 印出 HELLO WORLD，最後一行 `[TB] PASS`
- [ ] Vivado 產生 `build/cpu_top_arty.bit`
- [ ] 燒錄後 RGB LED 綠燈、LD4–LD7 跑馬燈
- [ ] Tera Term 輸入 A 後印出 HELLO WORLD 與 Fib 2–8

延伸（選做，Pipeline CPU）：

- [ ] Lab4 `make` 可執行，範本程式與 hz_fwd、hz_load、hz_branch 結果都正確
- [ ] `cpu_fpga_pipeline` 的 `run_sim.sh` 顯示 `CPU: PipelineCPU_FPGA`，最後一行 `[TB] PASS`
- [ ] 燒錄後 Tera Term 印出 HELLO WORLD

---

## 12. 常見問題

| 症狀 | 原因 | 處理 |
|---|---|---|
| `make` 出現 `VerilatedContext` 相關錯誤 | Verilator 版本太舊（Ubuntu 22.04 的 4.038） | 改用 Ubuntu 24.04，或從原始碼編譯 Verilator |
| `make` 出現一大串 `PINCONNECTEMPTY`，`Exiting due to 70 warning(s)` | SingleCycleCPU.v（Lab4 為 PipelineCPU.v）還是範本，接腳都是空的 | 照 4.3（Lab4 照 10.6）完成頂層接線 |
| `make` 出現 %Warning 後停止 | 位寬不符、訊號沒接（Verilator 開了 -Wall） | 依訊息的檔名與行號修正 |
| 執行 `.sh` 跳出 VS Code | 在 PowerShell 執行 | 改在 Ubuntu（WSL）視窗用 `bash run_sim.sh` |
| `run_sim.sh: iverilog: command not found` | 沒裝 Icarus Verilog | `sudo apt install -y iverilog` |
| `run_sim.sh` 一直沒有 PASS | lui、slli、byteMask（lbu），或分支、跳躍錯誤 | `Ctrl+C` 停止，對照 4.3 與 5.2 |
| Vivado 訊息亂碼或找不到檔案 | 路徑有中文或空格，或資料夾放在 WSL 家目錄 | 放到 `C:\fpga_work\cpu_fpga` |
| 合成失敗：找不到模組或模組重複 | 少複製模組，或多放了 SingleCycleCPU.v、IMEM、DMEM | 對照 5.1 檢查 hw/ |
| Tera Term 出現出廠示範選單 | 按到 PROG 或重新上電 | 重新 Program Device，按右上角 RESET |
| Tera Term 沒有字 | COM 埠選錯、沒按 RESET、沒輸入大寫 A | 重選 USB Serial Port，按 RESET 再輸入 A |
| Tera Term 亂碼 | 速率不是 115200 | 設定 → 序列埠 → 115200 |
| Ripes 跑出的暫存器和 CPU 不同，但程式看起來沒錯 | Ripes 暫存器初值沒改（gp、sp） | 照 3.2 只留 sp = 0x80 |
| `ripes2txt.py` 顯示找不到機器碼 | 複製到的是左邊的組合語言 | 改複製中間 Executable code 的機器碼 |
| （Pipeline）範本程式對，hz 測試程式錯 | forwarding 或 stall 條件少了某種情況 | 對照 10.4、10.5 的表格；用 GTKWave 看出錯那一個時脈各階段的值 |
| （Pipeline）`run_sim.sh` 仍顯示 SingleCycleCPU_FPGA | hw/ 裡沒有 PipelineCPU_FPGA.v | 照 10.8 複製到 `cpu_fpga_pipeline/hw/` |

---

## 13. 參考資源

| 資源 | 內容 |
|---|---|
| [陽明交大 計算機組織（CS10014）課程網頁](https://people.cs.nycu.edu.tw/~ttyeh/course/2026_Spring/CS10014/outline.html) | 單週期、管線處理器等各章投影片，Lab 教學影片，RISC-V 參考卡、組合語言與 Verilog 基礎等參考資料 |
| [CO2026 實驗（GitHub）](https://github.com/nycu-caslab/CO2026) | Lab3、Lab4 範本與說明 |
| [課程雲端](https://drive.google.com/drive/folders/1Gvidqu4_A1oPjXal06ZeyBTrnEQH-w8V?usp=sharing) `原始參考教材` 資料夾 | 聯盟 F-04 官方教材單元一～四（單週期硬體架構、Pipeline 硬體架構、部署到 FPGA、處理器 RTL 實驗） |
| [Ripes 網頁版](https://ripes.dk/)、[Ripes GitHub](https://github.com/mortbopet/Ripes) | RISC-V 視覺化模擬器 |
| [AMD Vivado 2025.2 安裝說明（UG973）](https://docs.amd.com/r/en-US/ug973-vivado-release-notes-install-license/Download-and-Installation) | Vivado 官方下載與安裝文件 |

