`timescale 1ns / 1ps
// ============================================================
// SelfCheckLED.v（Arty A7 沒有七段顯示器，改用 LED 顯示自我檢查狀態）
// 狀態機沿用官方 SevenSegmentErrorCode：
//
//   官方七段  意義                      RGB LD0      綠色 LD4~LD7
//   rst/t01   重置、等待 sw 自我測試      藍           0001 / 0010
//   E01       sw 寫入的資料錯誤            紅           1111 閃爍
//   run       自我測試通過，執行 main      綠           跑馬燈
//   End       main 已結束（exit）         青（綠＋藍）  1111
// ============================================================
module SelfCheckLED #(parameter BLINK_BIT = 21) (
    input             clk,
    input             rst,
    input      [31:0] data_in,
    input      [31:0] addr_in,
    input             wr_valid,     // CPU 寫入 0xBxxxxxxx 時為 1
    output reg [3:0]  led,
    output reg        led_r,
    output reg        led_g,
    output reg        led_b
);
    localparam S_RST = 3'd0, S_LW_TST = 3'd1, S_RUN = 3'd2, S_END = 3'd3, S_ERR_LW = 3'd4;
    reg [2:0] P, P_next;

    always @(*) begin
        P_next = P;
        case (P)
            S_RST:    P_next = S_LW_TST;
            S_LW_TST: if (wr_valid) begin
                          if (addr_in != data_in)           P_next = S_ERR_LW;
                          else if (addr_in[31:24] == 8'hBF) P_next = S_RUN;
                      end
            S_RUN:    if (wr_valid && data_in[3:0] == 4'h2) P_next = S_END;
            default:  P_next = P;
        endcase
    end

    always @(posedge clk or posedge rst)
        if (rst) P <= S_RST; else P <= P_next;

    reg [BLINK_BIT+1:0] cnt;
    always @(posedge clk or posedge rst)
        if (rst) cnt <= 0; else cnt <= cnt + 1'b1;
    wire       blink = cnt[BLINK_BIT];
    wire [1:0] pos   = cnt[BLINK_BIT+1:BLINK_BIT];

    always @(*) begin
        {led_r, led_g, led_b} = 3'b000;
        led = 4'b0000;
        case (P)
            S_RST:    begin led_b = 1'b1; led = 4'b0001; end
            S_LW_TST: begin led_b = 1'b1; led = 4'b0010; end
            S_ERR_LW: begin led_r = 1'b1; led = blink ? 4'b1111 : 4'b0000; end
            S_RUN:    begin led_g = 1'b1; led = 4'b0001 << pos; end
            S_END:    begin led_g = 1'b1; led_b = 1'b1; led = 4'b1111; end
            default:  ;
        endcase
    end
endmodule
