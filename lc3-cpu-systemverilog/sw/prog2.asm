; prog2.asm - indirect addressing and address generation.
; Exercises: LDI, STI, LEA, HALT
;
; Loads x00AA through a pointer, stores it through a second
; pointer, and materializes an address with LEA.

        .ORIG x3000
        LDI  R1, IND        ; R1 = mem[mem[IND]] = mem[x3100] = x00AA
        STI  R1, IND2       ; mem[mem[IND2]] = mem[x3101] = x00AA
        LEA  R2, IND        ; R2 = address of IND = x3004
        HALT
IND     .FILL x3100
IND2    .FILL x3101
        .END
