; prog1.asm - array sum with a loop, subroutine call, and store.
; Exercises: LD, AND, ADD (imm and reg), LDR, BR, ST, JSR, NOT, RET, HALT
;
; Sums the 5 words at x3100 (1..5), stores the sum (15) at RESULT,
; then calls NEGATE to compute the two's complement of the sum into R5.

        .ORIG x3000
        LD   R1, PTR        ; R1 = x3100, array base
        AND  R2, R2, #0     ; R2 = running sum = 0
        AND  R3, R3, #0
        ADD  R3, R3, #5     ; R3 = loop count = 5
LOOP    LDR  R4, R1, #0     ; R4 = *R1
        ADD  R2, R2, R4     ; sum += R4
        ADD  R1, R1, #1     ; advance pointer
        ADD  R3, R3, #-1    ; count--
        BRp  LOOP
        ST   R2, RESULT     ; mem[RESULT] = 15
        JSR  NEGATE
        HALT                ; TRAP x25
NEGATE  NOT  R5, R2
        ADD  R5, R5, #1     ; R5 = -sum = -15
        RET                 ; JMP R7
PTR     .FILL x3100
RESULT  .FILL x0000
        .END
