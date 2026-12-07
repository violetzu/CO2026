# branch / jalr operands produced just before (EX), by a load (MEM), and two before
    addi t0, zero, 3
    addi t1, zero, 0
loop:
    addi t1, t1, 2
    addi t0, t0, -1
    bne  t0, zero, loop
    addi sp, sp, -4
    sw   t1, 0(sp)
    lw   t2, 0(sp)
    beq  t2, t1, skip1
    addi s0, zero, 111
skip1:
    lw   t3, 0(sp)
    addi s1, zero, 1
    blt  s1, t3, skip2
    addi s2, zero, 222
skip2:
    addi a0, zero, 64
    jalr ra, 0(a0)
    addi s3, zero, 333
    nop
    nop
    nop
    nop
    nop
    nop
    addi s4, zero, 44
    bge  s4, t1, done
    addi s5, zero, 555
done:
    addi s6, ra, 0
end: beq zero, zero, end
