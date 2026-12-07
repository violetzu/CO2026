# EX/MEM and MEM/WB forwarding, store-data forwarding, double hazard
    addi t0, zero, 5
    addi t0, t0, 1
    add  t0, t0, t0
    add  t1, t0, t0
    sub  t2, t1, t0
    addi t3, zero, 7
    nop
    add  t4, t3, t2
    addi sp, sp, -8
    addi t5, zero, 99
    sw   t5, 0(sp)
    sw   t4, 4(sp)
    lw   s0, 0(sp)
    lw   s1, 4(sp)
    add  s2, s0, s1
end: beq zero, zero, end
