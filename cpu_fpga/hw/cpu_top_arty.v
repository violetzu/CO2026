`timescale 1ns / 1ps
`include "parameters.vh"
// ============================================================
// cpu_top_arty.v
// 官方單元三「Get Your Lab CPU to Run C on FPGA」的 Arty A7-100T 移植版
// 原始設計：NYCU CAS lab（github.com/nycu-caslab/CO2025，CO-FPGA/cpu_top.v）
// 與原版差異：
//   1. Nexys A7 -> Arty A7-100T（同一顆 FPGA：xc7a100tcsg324-1）
//      重置改用 RESET 鈕 ck_rst（C2，按下為 0）；UART 改用 Arty 的 USB-UART
//   2. 七段顯示器 -> RGB LED LD0＋綠色 LED LD4~LD7（SelfCheckLED）
//   3. clk_wiz IP -> 直接例化 MMCME2_BASE，不需另外產生 IP；CPU 10 MHz
//   4. CPU 核心預設接 Lab3 單週期 CPU 的 FPGA 版（SingleCycleCPU_FPGA）；
//      定義 USE_PIPELINE 時改接 Lab4 Pipeline CPU 的 FPGA 版（PipelineCPU_FPGA），兩者介面相同。
//      build.tcl 與 run_sim.sh 在 hw/ 裡找到 PipelineCPU_FPGA.v 時會自動定義 USE_PIPELINE。
// 記憶體映射與官方相同，C 程式與 cpu_lib 不需修改：
//   0x0000_0000~0x0000_0FFF  TCM 4 KB（指令與資料共用）
//   0xA000_0000              UART TX（寫：送出一個字元；讀：可送出旗標）
//   0xA000_0001/2/3          UART RX 資料／狀態／確認
//   0xBxxx_xxxx              自我檢查（LED）
// ============================================================
module cpu_top_arty
(
    input        CLK100MHZ,
    input        ck_rst,        // RESET 鈕（低電位有效）
    input        uart_txd_in,   // PC -> FPGA
    output       uart_rxd_out,  // FPGA -> PC
    output [3:0] led,           // LD4~LD7
    output       led0_r,
    output       led0_g,
    output       led0_b
);

wire        cp0_clk;
reg         rst         = 1'b1;      // 上電時先保持重置
reg  [5 :0] sync_rst_sr = 6'b111_111;

wire        cp0_d_byte_mask;
wire        cp0_d_wr_valid;
wire        cp0_d_rd_en;
wire [31:0] cp0_d_addr;
wire [31:0] cp0_d_wr_data;
reg  [31:0] cp0_d_rd_data;
wire [31:0] cp0_i_addr;
wire [31:0] cp0_i_data;

wire [31:0] tcm_d_rd_data;
wire        uart_tx_stat;
wire [7 :0] uart_rx_data;
wire        uart_rx_stat;

// ---------------- 時脈：100 MHz -> 10 MHz ----------------
`ifdef SIM
assign cp0_clk = CLK100MHZ;          // 模擬時直接使用輸入時脈
`else
wire clk_fb, clk_mmcm;
MMCME2_BASE #(
    .CLKIN1_PERIOD   (10.0),         // 輸入 100 MHz
    .CLKFBOUT_MULT_F (10.0),         // VCO = 1000 MHz
    .DIVCLK_DIVIDE   (1),
    .CLKOUT0_DIVIDE_F(100.0)         // 1000 / 100 = 10 MHz
) cpu_clock_gen (
    .CLKIN1  (CLK100MHZ),
    .CLKFBIN (clk_fb),
    .CLKFBOUT(clk_fb),
    .CLKOUT0 (clk_mmcm),
    .LOCKED  (),
    .PWRDWN  (1'b0),
    .RST     (1'b0),
    .CLKOUT0B(), .CLKOUT1(), .CLKOUT1B(), .CLKOUT2(), .CLKOUT2B(),
    .CLKOUT3(), .CLKOUT3B(), .CLKOUT4(), .CLKOUT5(), .CLKOUT6(), .CLKFBOUTB()
);
BUFG cpu_clk_bufg (.I(clk_mmcm), .O(cp0_clk));
`endif

// ====================================================================
// |                         YOUR CPU CORE HERE                       |
// ====================================================================
`ifdef USE_PIPELINE
PipelineCPU_FPGA
`else
SingleCycleCPU_FPGA
`endif
CPU_core(
    .clk       (cp0_clk),
    .start     (~rst),

    .byteMask  (cp0_d_byte_mask),
    .memWrite  (cp0_d_wr_valid),
    .memRead   (cp0_d_rd_en),
    .address   (cp0_d_addr),
    .writeData (cp0_d_wr_data),
    .readData  (cp0_d_rd_data),

    .readAddr  (cp0_i_addr),
    .inst      (cp0_i_data)
);
// ====================================================================

TCM_wrapper
TCM_inst(
    .clk            (cp0_clk),
    .d_rd_byte_mask (cp0_d_byte_mask),
    .d_wr_valid     (cp0_d_wr_valid & (cp0_d_addr[31:28] == 4'h0)),
    .d_rd_en        (cp0_d_rd_en),
    .d_addr         (cp0_d_addr),
    .d_wr_data      (cp0_d_wr_data),
    .d_rd_data      (tcm_d_rd_data),
    .i_addr         (cp0_i_addr),
    .i_data         (cp0_i_data)
);

uart_tx
uart_tx_inst(
    .clk       (cp0_clk),
    .rst       (rst),
    .wr_valid  (cp0_d_wr_valid & (cp0_d_addr[31:28] == 4'hA) & (cp0_d_addr[3:0] == 4'h0)),
    .byte_in   (cp0_d_wr_data[7:0]),
    .wr_ready  (uart_tx_stat),
    .tx_serial (uart_rxd_out)
);

uart_rx
uart_rx_inst(
    .clk       (cp0_clk),
    .rst       (rst),
    .rd_ready  (uart_rx_stat),
    .rd_valid  (cp0_d_wr_valid & (cp0_d_addr[31:28] == 4'hA) & (cp0_d_addr[3:0] == 4'h3)),
    .byte_data (uart_rx_data),
    .uart_rx   (uart_txd_in)
);

always @(*) begin
    if (cp0_d_addr[31:28] == 4'hA) begin
        if      (cp0_d_addr[3:0] == 4'h0) cp0_d_rd_data = {31'b0, uart_tx_stat};
        else if (cp0_d_addr[3:0] == 4'h2) cp0_d_rd_data = {31'b0, uart_rx_stat};
        else                              cp0_d_rd_data = {24'h0, uart_rx_data};
    end
    else if (cp0_d_addr[31:28] == 4'hB)   cp0_d_rd_data = 32'b0;
    else                                  cp0_d_rd_data = tcm_d_rd_data;
end

SelfCheckLED
self_check(
    .clk      (cp0_clk),
    .rst      (rst),
    .data_in  (cp0_d_wr_data),
    .addr_in  (cp0_d_addr),
    .wr_valid (cp0_d_wr_valid & (cp0_d_addr[31:28] == 4'hB)),
    .led      (led),
    .led_r    (led0_r),
    .led_g    (led0_g),
    .led_b    (led0_b)
);

// ---------------- 同步重置 ----------------
always @(posedge cp0_clk) begin
    if (!ck_rst) sync_rst_sr <= 6'b111_111;
    else         sync_rst_sr <= (sync_rst_sr << 1);
end
always @(posedge cp0_clk) rst <= sync_rst_sr[5];

endmodule
