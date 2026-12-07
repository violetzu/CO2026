// ============================================================
// parameters.vh（Arty A7-100T 移植版）
// 原始檔：nycu-caslab CO-FPGA；修改：CPU 時脈 20 MHz -> 10 MHz
// Lab3 的暫存器檔在負緣寫入，只有半個週期，降頻保留時序裕度。
// ============================================================
`ifndef ACTUAL_MEM_ENTRY
`define ACTUAL_MEM_ENTRY 1024          // 1024 words = 4 KB
`endif
`ifndef CPU_CLK
`define CPU_CLK 10_000_000             // 必須與 cpu_top_arty.v 中 MMCM 的輸出一致
`endif
`ifndef UART_BAUD_RATE
`define UART_BAUD_RATE 115200
`endif
