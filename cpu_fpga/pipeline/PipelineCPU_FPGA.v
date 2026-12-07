// ============================================================
// PipelineCPU_FPGA.v —— 延伸題：把 Lab4 Pipeline CPU 放上 FPGA
// 使用方式：
//   1. 把 Lab4 完成的模組（PC、Control、ALU …、各級管線暫存器、
//      Forwarding_Unit、HazardDetection、Register）複製到 hw/
//   2. 把本檔複製到 hw/，刪掉 hw/SingleCycleCPU_FPGA.v
//      （build.tcl 與 run_sim.sh 看到 hw/PipelineCPU_FPGA.v 會自動改用 Pipeline CPU）
//   3. 照 Lab4 的 PipelineCPU.v 接線，但：
//      - 拿掉 InstructionMemory、DataMemory，改接下面的記憶體埠
//      - 拿掉驗證用的輸出 r
//      - readAddr 接 IF 階段的 PC；address、writeData、memRead、memWrite 接 MEM 階段
//      - byteMask：MEM 階段是 lbu（memRead 且 funct3 = 100）時為 1，
//        所以 funct3 要經由 ID/EX、EX/MEM 傳到 MEM 階段
// 介面與 SingleCycleCPU_FPGA 相同。
// ============================================================
module PipelineCPU_FPGA (
    input         clk,
    input         start,      // 0 = 重置，1 = 執行
    output        byteMask,   // lbu 時為 1（MEM 階段）
    output        memWrite,   // MEM 階段
    output        memRead,    // MEM 階段
    output [31:0] address,    // MEM 階段的位址（EX/MEM 的 ALU 結果）
    output [31:0] writeData,  // MEM 階段要寫的資料（sw 的 rs2）
    input  [31:0] readData,   // 讀回的資料，接到 MEM/WB
    output [31:0] readAddr,   // IF 階段的 PC
    input  [31:0] inst        // 讀回的指令，接到 IF/ID
);

// TODO: 照 Lab4 PipelineCPU.v 接線

endmodule
