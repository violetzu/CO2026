// ============================================================
// SingleCycleCPU_FPGA.v —— 學生版（單元三 FPGA 部署用）
// 由 CO2026 Lab3 的 SingleCycleCPU.v 改寫：
//   1. 拿掉內部的 InstructionMemory 與 DataMemory，改成對外的記憶體埠，
//      由 cpu_top_arty.v 接到 4 KB 的 TCM 與 UART（介面同官方 PipelineCPU）
//   2. 拿掉驗證用的輸出 r
// 使用方式：把你 Lab3 完成的各模組（PC.v、Control.v、ALU.v …）複製到 hw/，
//           再依下方 TODO 接線。
// 要跑官方 C 程式，除了 Lab3 指令外還需要三個指令（官方單元三第 17 頁）：
//   - lui  ：rd = {imm[31:12], 12'b0}        （在 Lab3 的 Control、ImmGen 做好）
//   - slli ：rd = rs1 << shamt（funct3 = 001）（在 Lab3 的 ALU、ALUCtrl 做好）
//   - lbu  ：與 lw 同 opcode；在本檔輸出 byteMask = 1，記憶體會回傳一個位元組（已補零）
// ============================================================
module SingleCycleCPU_FPGA (
    input         clk,
    input         start,      // 0 = 重置，1 = 執行
    // 資料記憶體埠（取代 DataMemory）
    output        byteMask,   // lbu 時為 1
    output        memWrite,
    output        memRead,
    output [31:0] address,    // 通常接 ALU 結果
    output [31:0] writeData,  // 通常接 rs2 的值
    input  [31:0] readData,   // 讀出的資料，接到寫回多工器
    // 指令記憶體埠（取代 InstructionMemory）
    output [31:0] readAddr,   // 接 PC
    input  [31:0] inst
);

// When input start is zero, cpu should reset
// When input start is high, cpu start running

// The rst signal is active low, which means the module will reset if the rst signal is zero.
// And you should follow this design.

// TODO: connect wire to realize SingleCycleCPU
// The following provides simple template,
// you can modify it as you wish except I/O pin and register module


PC m_PC(
    .clk(),
    .rst(),
    .pc_i(),
    .pc_o()
);

Adder m_Adder_1(
    .a(),
    .b(),
    .sum()
);


// InstructionMemory 已移除：
// TODO: assign readAddr = <PC 輸出>;  並把輸入埠 inst 接到解碼各欄位

Control m_Control(
    .opcode(),
    .funct3(),
    .BrEq(),
    .BrLT(),
    .memRead(),
    .memtoReg(),
    .ALUOp(),
    .memWrite(),
    .ALUSrc(),
    .regWrite(),
    .PCSel()
);

// For Student:
// Do not change the Register instance name!
// Or you will fail validation.

Register m_Register(
    .clk(),
    .rst(),
    .regWrite(),
    .readReg1(),
    .readReg2(),
    .writeReg(),
    .writeData(),
    .readData1(),
    .readData2()
);


BranchComp m_BranchComp(
    .A(),
    .B(),
    .BrEq(),
    .BrLT()
);

ImmGen m_ImmGen(
    .inst(),
    .imm()
);


ShiftLeftOne m_ShiftLeftOne(
    .i(),
    .o()
);

Adder m_Adder_2(
    .a(),
    .b(),
    .sum()
);

Mux3to1 #(.size(32)) m_Mux_PC(
    .sel(),
    .s0(),
    .s1(),
    .s2(),
    .out()
);


Mux2to1 #(.size(32)) m_Mux_ALU(
    .sel(),
    .s0(),
    .s1(),
    .out()
);

ALUCtrl m_ALUCtrl(
    .ALUOp(),
    .funct7(),
    .funct3(),
    .ALUCtl()
);

ALU m_ALU(
    .ALUctl(),
    .A(),
    .B(),
    .ALUOut(),
    .zero()
);


// DataMemory 已移除，改由對外埠存取：
// TODO: assign address   = <ALU 結果>;
// TODO: assign writeData = <rs2 讀出值>;
// TODO: assign memWrite  = <Control 的 memWrite>;
// TODO: assign memRead   = <Control 的 memRead>;
// TODO: assign byteMask  = <是 lbu 時為 1>;
//       輸入埠 readData 接到寫回多工器 m_Mux_WriteData


Mux3to1 #(.size(32)) m_Mux_WriteData(
    .sel(),
    .s0(),
    .s1(),
    .s2(),
    .out()
);

endmodule
