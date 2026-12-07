# load-use stalls (ALU use, store-address use, store-data use)
    addi sp, sp, -16
    addi t0, zero, 12
    sw   t0, 0(sp)
    lw   t1, 0(sp)
    addi t2, t1, 3
    lw   t3, 0(sp)
    sw   t3, 4(sp)
    lw   t4, 4(sp)
    add  t5, t4, t4
    addi a0, sp, 0
    sw   a0, 8(sp)
    lw   a1, 8(sp)
    lw   a2, 0(a1)
    slt  a3, t1, t5
end: beq zero, zero, end
