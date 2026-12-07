# ======================================================================
# 單元三軟體建置（Arty A7-100T 移植版）
# 原始檔：nycu-caslab CO-FPGA SW_dev/Makefile；修改：可切換工具鏈前綴
#   官方投影片自行編譯的 rv32i 工具鏈：  make
#   Ubuntu 套件 gcc-riscv64-unknown-elf：make CROSS=riscv64-unknown-elf-
# 產出 mem_preload.mem → 複製到 hw/ 並改名為 MEMORY_PRELOAD.mem
# ======================================================================
CROSS      ?= riscv32-unknown-elf-
CFLAGS     := -Wall -O2 -march=rv32i -mabi=ilp32 -fno-builtin -nostdlib
LDFLAGS    := -m elf32lriscv -T hello.ld

SOURCES    := cpu_lib.c hello.c
OBJECTS    := $(SOURCES:.c=.o)
EXECUTABLE := hello.elf
DUMP       := hello.objdump
BIN        := hello.bin
BINSTR     := mem_preload.mem

all: $(DUMP) $(BINSTR)

%.o: %.c
	$(CROSS)gcc $(CFLAGS) -c $< -o $@

$(EXECUTABLE): $(OBJECTS)
	$(CROSS)ld $(LDFLAGS) $(OBJECTS) -o $@

$(BIN): $(EXECUTABLE)
	$(CROSS)objcopy -O binary $< $@

$(BINSTR): $(BIN)
	xxd -b $< | awk '{print $$2 $$3 $$4 $$5 $$6 $$7}' | tr -d '\n' | awk '{gsub(/[^01]/, ""); printf "%-32s\n", $$0}' | fold -w 32 | awk '{printf "%-32s\n", $$0}' | tr ' ' '0' > $@

$(DUMP): $(EXECUTABLE)
	$(CROSS)objdump -d -s -x $< > $@

clean:
	rm -f $(OBJECTS) $(EXECUTABLE) $(BIN) $(DUMP) $(BINSTR)

.PHONY: all clean
