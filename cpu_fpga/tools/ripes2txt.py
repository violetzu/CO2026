#!/usr/bin/env python3
# ============================================================
# ripes2txt.py —— 把 Ripes 產生的機器碼轉成 Lab3 / Lab4 的 TEST_INSTRUCTIONS.txt
#
# 用法：
#   1. 在 Ripes 的 Editor 中間 Executable code（View mode 選 Binary 或 Disassembled），
#      全選機器碼複製，貼到一個文字檔，例如 ripes.txt
#   2. python3 ripes2txt.py ripes.txt > TEST_INSTRUCTIONS.txt
#
# 每一行可以是 32 位元的二進位，或 8 位數的十六進位（可帶位址，例如 "4:  000380e7"）。
# 輸出格式：每個指令 4 行、每行 8 位元，高位元組在前，最後一行是空行。
# ============================================================
import re, sys

def parse(lines):
    words = []
    for line in lines:
        b = re.findall(r'(?<![01])[01]{32}(?![01])', line)
        if b:
            words.append(int(b[0], 2)); continue
        h = re.findall(r'(?<![0-9A-Fa-fx])(?:0x)?([0-9A-Fa-f]{8})(?![0-9A-Fa-f])', line)
        if h:
            words.append(int(h[-1], 16))
    return words

def main():
    src = open(sys.argv[1]) if len(sys.argv) > 1 else sys.stdin
    words = parse(src.read().splitlines())
    if not words:
        sys.exit("找不到機器碼：請確認貼上的是 Ripes 右側的 Binary 或十六進位內容")
    if len(words) > 32:
        print("警告：超過 32 個指令，Lab3/Lab4 的指令記憶體只有 128 bytes", file=sys.stderr)
    out = []
    for w in words:
        for s in (24, 16, 8, 0):
            out.append(format((w >> s) & 0xFF, '08b'))
    sys.stdout.write('\n'.join(out) + '\n')
    print(f"轉換完成：{len(words)} 個指令", file=sys.stderr)

if __name__ == '__main__':
    main()
