`timescale 1ns / 1ps
// ============================================================
// tb_cpu_top_arty.v —— 整個系統（CPU＋記憶體＋UART＋LED）的模擬
// 1. TCM 載入 C 程式（hw/MEMORY_PRELOAD.mem）
// 2. 解碼 UART TX，把 CPU 印出的字元顯示在終端機
// 3. 收到第一個提示後，經 UART RX 送出 'A'，讓程式印出 intro
// 以 -DSIM -DCPU_CLK=4608000 編譯（CPU 時脈 = 鮑率 × 40），加快模擬。
// 官方 uart_tx 每位元 CLKS_PER_BIT+1 = 41 個時脈；uart_rx 每位元 2×(CLKS_PER_HALF_BIT+1) = 42 個時脈。
// ============================================================
module tb_cpu_top_arty;
    localparam TBIT = 41;   // 解碼 CPU 送出的資料
    localparam RBIT = 42;   // 送資料給 CPU
    reg clk = 0, ck_rst = 0, rx = 1;
    always #5 clk = ~clk;
    wire tx; wire [3:0] led; wire r, g, b;

    cpu_top_arty dut (.CLK100MHZ(clk), .ck_rst(ck_rst), .uart_txd_in(rx),
                      .uart_rxd_out(tx), .led(led), .led0_r(r), .led0_g(g), .led0_b(b));

    reg [7:0] ch; integer i, nchar = 0, prompts = 0;
    reg [8*8-1:0] last = 0;
    always begin
        @(negedge tx);
        repeat (TBIT + TBIT/2) @(posedge clk);
        for (i = 0; i < 8; i = i + 1) begin ch[i] = tx; repeat (TBIT) @(posedge clk); end
        if (ch != 8'h0d) begin $write("%c", ch); $fflush; end
        nchar = nchar + 1;
        last = {last[8*7-1:0], ch};
        if (last[8*8-1:0] == {"intro:", 8'h0d, 8'h0a}) prompts = prompts + 1;
    end

    task send(input [7:0] c); integer j; begin
        rx = 0; repeat (RBIT) @(posedge clk);
        for (j = 0; j < 8; j = j + 1) begin rx = c[j]; repeat (RBIT) @(posedge clk); end
        rx = 1; repeat (RBIT*2) @(posedge clk);
    end endtask

    initial begin
        repeat (20) @(posedge clk); ck_rst = 1;
        wait (prompts == 1);
        $display("[TB] LED: RGB(r,g,b)=%b%b%b  LD7..LD4=%b  (green = run)", r, g, b, led);
        repeat (200) @(posedge clk);
        $display("[TB] send 'A'");
        send("A");
        wait (prompts == 2);
        repeat (2000) @(posedge clk);
        $display("[TB] PASS: received %0d characters", nchar);
        $finish;
    end
    initial begin #2_000_000_000; $display("\n[TB] TIMEOUT"); $finish; end
endmodule
