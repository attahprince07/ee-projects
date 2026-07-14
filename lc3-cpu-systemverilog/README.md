# LC-3 CPU in SystemVerilog

A multi-cycle implementation of the LC-3 processor in synthesizable SystemVerilog, verified with self-checking testbenches in simulation. This is a learning project: I studied the LC-3 ISA at the assembly level in my computer architecture coursework, and this project implements the machine underneath it, the datapath and FSM control unit that actually execute those instructions.

## What it implements

The full user-mode LC-3 instruction set:

| Class | Instructions |
|---|---|
| Arithmetic / logic | ADD (reg and imm), AND (reg and imm), NOT |
| Loads | LD, LDR, LDI, LEA |
| Stores | ST, STR, STI |
| Control flow | BR (all nzp combinations), JMP/RET, JSR/JSRR |
| System | TRAP (x25 halts the machine; other vectors jump through the trap vector table) |

RTI and the interrupt system are not implemented.

## Architecture

The design is a classic multi-cycle machine built around a synchronous memory: an address presented in one state is answered with data in the next. The control unit is a single FSM with ten states:

```
FETCH -> IR -> EX -> (back to FETCH, or into a memory sequence)

Memory sequences:
  LD/LDR:  EX (issue address) -> LDWB (write DR, set CC)
  LDI:     EX -> LDI2 (latch pointer) -> LDI3 (issue final address) -> LDWB
  STI:     EX -> STI2 (latch pointer) -> STI3 (write)
  TRAP:    EX (issue vector address) -> TRAP2 (PC <= vector)
```

Datapath components live in their own modules:

- `rtl/regfile.sv` - 8x16 register file, two combinational read ports, one synchronous write port
- `rtl/alu.sv` - ADD / AND / NOT / pass-through
- `rtl/lc3_cpu.sv` - FSM control, PC/IR/MAR/CC registers, operand muxing
- `rtl/memory.sv` - 64K x 16 synchronous memory, initialized from a hex image

Design decisions worth noting:

- PC increments during fetch, so all PC-relative offsets are computed against the incremented PC, matching the ISA definition.
- The register file's second read port normally reads IR[2:0], but stores keep their source register in IR[11:9], so that port's address muxes on the store opcodes.
- LEA does not set condition codes, following the 2019 (3rd edition) revision of the ISA.
- JSR writes R7 and updates PC in the same cycle using nonblocking assignments, so JSR R7-relative corner cases resolve with the old R7 value, as they should.

## Verification

`tb/tb_lc3.sv` is a self-checking testbench. It loads a program image with `$readmemh`, releases reset, runs until the CPU halts (with a watchdog timeout), then checks architectural state against hand-computed expected values.

Two hand-assembled programs in `sw/` cover every implemented instruction:

- `prog1` - sums a 5-element array with a pointer loop (LD, LDR, ADD, AND, BR), stores the result (ST), then calls a subroutine (JSR) that negates it (NOT, ADD) and returns (RET). Checks five registers and one memory location, including the R7 return address.
- `prog2` - indirect loads and stores through pointers (LDI, STI) and address generation (LEA).

Each `.asm` file is the readable source; the matching `.hex` is the hand-assembled image. Hand-assembling these found a real bug during development, except the bug was in my encoding, not the RTL: I mis-encoded the SR1 field of an ADD and the simulation traced the X back to an uninitialized register read. That debugging session (waveform, then a register monitor, then decoding the instruction word bit by bit) is exactly the kind of thing this project was for.

## Running it

Requires [Icarus Verilog](http://iverilog.icarus.com/) (v12+ for the SystemVerilog subset used here):

```sh
./run.sh
```

Expected output:

```
PASS: test 1, all checks passed
PASS: test 2, all checks passed
```

The testbench also dumps `waves.vcd` for viewing in GTKWave.

## Next steps

- Assemble programs with a real assembler (lc3as) instead of by hand
- Synthesize to the Intel DE2-115 board with memory-mapped I/O for the switches and hex displays
- Add the interrupt system and RTI
