# 8-bit Multicycle Processor in VHDL

A minimal 8-bit multicycle processor with a fixed internal program ROM, a
registered 12-operation ALU and a Quartus II project for the Terasic DE1
(Cyclone II). Self-checking VHDL testbenches cover every input combination of
the ALU and its sub-units and compare the processor outputs with a reference
model on every clock edge.

## Verification status

| Item | Level | Status for this revision |
| --- | --- | --- |
| Self-checking testbenches (`tb/`) | simulation | included; the ModelSim runner has not been executed |
| Quartus II compilation | synthesis, fitting | not run |
| Timing analysis | static timing | constraints included; no timing report, no Fmax claim |
| Terasic DE1 | board | not tested |

An earlier revision of the design ran on a DE1 board (author statement, no
capture published). It predates the modulo-16 program counter fix and does not
validate the current sources.

## Key features

- Multicycle control FSM: `FETCH`, `DECODE`, `LOAD_IMM`, `WAIT_UAL`,
  `CAPTURE`, `WRITEBACK`, `HALT`.
- Fixed 16 x 8 instruction ROM, program counter PC (0..15), instruction
  register, operand registers A and B, result register R, flags Z/N/C/V.
- Registered 12-operation ALU with a `start`/`done` handshake: add/subtract,
  logic, shifts and rotation, a sequential 8 x 8 shift-add multiplier and a
  sequential 16-bit integer square root.
- DE1 wrapper that instantiates the processor unchanged: demonstration clock
  divider, reset synchronizer, LED and hexadecimal display outputs.

## Architecture

```text
                        fixed ROM, 16 x 8
                               |
                               | ROM[PC]
                               v
   +---------+           +-----------+           +-------------------------+
   |   PC    |---------->|    IR     |---------->|      control FSM        |
   |  0..15  |           +-----------+           | FETCH  DECODE  LOAD_IMM |
   +---------+                                   | WAIT_UAL  CAPTURE       |
                                                 | WRITEBACK  HALT         |
                                                 +-------------------------+
                                                   | load A/B   | start, OP  ^ done
                      immediate byte ROM[PC]       v            v            |
                     ---------------------->  +---------+   +---------+      |
                                              |  A, B   |-->|  ual_8  |------+
                                              +---------+   +---------+
                                                                 | RESULT, Z/N/C/V
                                                                 v
                                                          +-------------+
                                                          | R, Z/N/C/V  |---> outputs
                                                          +-------------+
```

A and B are loaded only from immediate bytes in the ROM. R is written only by
ALU operations and is never fed back into the datapath. The design has no data
memory, register file, branches, stack or external instruction memory.

### Modules

| Module | File | Type | Role |
| --- | --- | --- | --- |
| `proc_8` | `rtl/proc_8.vhd` | sequential | ROM, PC, IR, A/B/R, flags, control FSM |
| `ual_8` | `rtl/ual_8.vhd` | sequential | ALU: operation select, output registers, `start`/`done` FSM |
| `addsub_8` | `rtl/addsub_8.vhd` | combinational | 8-bit ripple-carry adder/subtractor |
| `logic_8` | `rtl/logic_8.vhd` | combinational | AND, OR, XOR, NOT A |
| `shifter_8` | `rtl/shifter_8.vhd` | combinational | SHL, SHR, SAR, ROL with shifted-out bit |
| `mult_shift_add` | `rtl/mult_shift_add.vhd` | sequential | unsigned 8 x 8 -> 16 shift-add multiplier, 8 iterations |
| `sqrt16` | `rtl/sqrt16.vhd` | sequential | integer square root of a 16-bit input, 8 iterations |

All sequential modules use an asynchronous active-low reset.

### Instruction timing

The control FSM executes one state per rising clock edge. In the table below,
**edge 1** is the rising edge on which the FSM executes `FETCH` for the
instruction. Each count ends with the instruction's last state, inclusive, and
the next `FETCH` follows on the next edge.

| Instruction | FSM state on each rising edge | Edges | R and flags written on |
| --- | --- | ---: | --- |
| `LOAD_A` / `LOAD_B` | `FETCH`, `DECODE`, `LOAD_IMM` | 3 | not written (A or B loaded on edge 3) |
| Single-step ALU op (0-9, C-F) | `FETCH`, `DECODE`, 4 x `WAIT_UAL`, `CAPTURE`, `WRITEBACK` | 8 | edge 7 |
| `MUL` | `FETCH`, `DECODE`, 12 x `WAIT_UAL`, `CAPTURE`, `WRITEBACK` | 16 | edge 15 |
| `SQRT` | `FETCH`, `DECODE`, 13 x `WAIT_UAL`, `CAPTURE`, `WRITEBACK` | 17 | edge 16 |
| `HALT` | `FETCH`, `DECODE`, then `HALT` on every later edge | - | never |

The ALU latency is 3, 11 or 12 edges, counted from the edge on which `ual_8`
accepts `start` to the edge on which it raises `done`. The FSM observes `done`
one edge later, so each instruction spends one more edge in `WAIT_UAL` than
the ALU latency.

## Instruction set

| Byte | Instruction | Behavior |
| --- | --- | --- |
| `0x10` | `LOAD_A` | A <- next ROM byte; PC skips the immediate |
| `0x11` | `LOAD_B` | B <- next ROM byte; PC skips the immediate |
| `0xFF` | `HALT` | FSM enters `HALT`; outputs hold their values |
| any other byte | ALU operation | low nibble selects the ALU opcode; the high nibble is ignored |

Both PC increments, in `FETCH` and in `LOAD_IMM`, are modulo 16, so the fetch
of ROM[15] keeps PC within its declared range.

### ALU operations

For every operation, Z = 1 when the 8-bit result is `0x00` and N = result
bit 7.

| Opcode | Mnemonic | Result | C | V |
| --- | --- | --- | --- | --- |
| `0` | `ADD` | (A + B) mod 256 | carry out (A + B > 255) | signed overflow |
| `1` | `SUB` | (A - B) mod 256 | borrow (A < B, unsigned) | signed overflow |
| `2` | `AND` | A and B | 0 | 0 |
| `3` | `OR` | A or B | 0 | 0 |
| `4` | `XOR` | A xor B | 0 | 0 |
| `5` | `NOT` | not A | 0 | 0 |
| `6` | `SHL` | logical shift left by 1 | A(7) | 0 |
| `7` | `SHR` | logical shift right by 1 | A(0) | 0 |
| `8` | `SAR` | arithmetic shift right by 1 | A(0) | 0 |
| `9` | `ROL` | rotate left by 1 | A(7) | 0 |
| `A` | `MUL` | low byte of the unsigned 16-bit product A x B | 0 | 0 |
| `B` | `SQRT` | floor(sqrt(`0x00` & A)) | 0 | 0 |
| `C`-`F` | unused | `0x00` (so Z = 1) | 0 | 0 |

- **SUB:** C is a borrow at the ALU level. The internal `addsub_8` unit
  outputs the raw adder carry (1 = no borrow), and `ual_8` inverts it.
- **MUL:** the high byte of the product is discarded and C/V are cleared, even
  when the product does not fit in 8 bits.
- **Unary operations** (NOT, shifts, ROL, SQRT) and opcodes C-F ignore B.
- **Reset** clears R and all four flags. Z therefore reads 0 after reset even
  though R = `0x00`, because Z is updated only by an ALU operation.

## Fixed ROM program

The ROM loads A = `0x19` (25) and B = `0x07` (7), then applies every ALU
operation except NOT and the unused opcodes.

| Addr | Byte(s) | Instruction | R | Z N C V |
| --- | --- | --- | --- | --- |
| 0-1 | `10 19` | `LOAD_A 0x19` | | |
| 2-3 | `11 07` | `LOAD_B 0x07` | | |
| 4 | `00` | `ADD` | `0x20` | 0 0 0 0 |
| 5 | `01` | `SUB` | `0x12` | 0 0 0 0 |
| 6 | `02` | `AND` | `0x01` | 0 0 0 0 |
| 7 | `03` | `OR` | `0x1F` | 0 0 0 0 |
| 8 | `04` | `XOR` | `0x1E` | 0 0 0 0 |
| 9 | `06` | `SHL` | `0x32` | 0 0 0 0 |
| 10 | `07` | `SHR` | `0x0C` | 0 0 1 0 |
| 11 | `08` | `SAR` | `0x0C` | 0 0 1 0 |
| 12 | `09` | `ROL` | `0x32` | 0 0 0 0 |
| 13 | `0A` | `MUL` | `0xAF` | 0 1 0 0 |
| 14 | `0B` | `SQRT` | `0x05` | 0 0 0 0 |
| 15 | `FF` | `HALT` | `0x05` held | 0 0 0 0 held |

Rising edges are counted from reset release, and edge 1 is the `FETCH` of
ROM[0]. The final result, `0x05`, is written on edge 110. The processor then
fetches `0xFF` from ROM[15] and remains in `HALT` with stable outputs.

## Verification

The eight tests below are self-checking VHDL testbenches. Each one prints a
`TB_RESULT <name> PASS` or `FAIL` line and stops with severity `failure` on a
failed verdict. The counts are those defined by the testbench sources.

| Test | Unit under test | Stimulus | Vectors | Directed checks |
| --- | --- | --- | ---: | ---: |
| `addsub_8` | `addsub_8` | exhaustive: mode x A x B | 131,072 | 0 |
| `logic_8` | `logic_8` | exhaustive: OP x A x B | 262,144 | 0 |
| `shifter_8` | `shifter_8` | exhaustive: OP x A | 1,024 | 0 |
| `mult_shift_add` | `mult_shift_add` | exhaustive: A x B | 65,536 | 7 |
| `sqrt16` | `sqrt16` | exhaustive: every 16-bit input | 65,536 | 7 |
| `ual_8` | `ual_8` | exhaustive: 16 opcodes x A x B | 1,048,576 | 12 |
| `proc_8_program` | `proc_8` | fixed program, reset during an ALU operation, full rerun | 15 result captures | 161 clock edges |
| `proc_8_halt` | `proc_8` | full program, HALT at ROM[15], 200 edges in HALT | 11 result captures | 318 clock edges |

The six exhaustive testbenches define **1,573,888** vectors in total.

### What is checked

- **Reference model.** `tb/tb_pkg.vhd` computes expected values with integer
  arithmetic rather than the ripple-carry and bit-slice structure of the RTL.
  Square roots are checked with the property
  r * r <= X < (r + 1) * (r + 1).
- **Exact latency.** Edge 1 is the edge that accepts `start`. `done` must stay
  low until the expected edge and be high on it: edge 9 for `mult_shift_add`,
  edge 10 for `sqrt16`, and edges 3, 11 and 12 for single-step operations, MUL
  and SQRT in `ual_8`. RESULT and the flags must not change before the last two
  edges of an ALU operation.
- **Handshake behavior.** `start` is held for 0, 1 or 2 edges after `done`
  rises, or pulsed for a single edge on the multiplier and square root. Their
  tests also change the inputs after the capture edge to confirm that the
  captured copy is used.
- **Asynchronous reset** during multiplication, square root, an ALU MUL and a
  processor ALU instruction, followed by recovery.
- **Processor, edge by edge.** R, Z, N, C and V are compared with an
  instruction-level model on every rising edge. The model results are also
  cross-checked against a hand-derived trace of the program.
- **HALT boundary.** The fetch of ROM[15] at PC = 15, entry into `HALT`, and
  200 further edges with frozen outputs.

### Running the tests with ModelSim

Requirement: ModelSim with `vsim` on the `PATH`. From the repository root:

```sh
vsim -c -do sim/modelsim/run_tests.do
```

The script rebuilds the local `work` library, compiles the RTL and testbenches
with `vcom -93`, runs the eight tests and prints one `[PASS]` or `[FAIL]` line
per test and a summary. Its exit code is 0 only when all tests pass.

## FPGA integration: Terasic DE1

| Item | Value |
| --- | --- |
| Board | Terasic DE1 |
| FPGA | Altera Cyclone II `EP2C20F484C7` |
| Tool | Quartus II (the project file records version 13.0) |
| Top level | `proc8_de1_top` (`fpga/de1/proc8_de1_top.vhd`) |
| Project files | `proc8_de1.qpf`, `proc8_de1.qsf`, `proc8_de1.sdc` |

### Board interface

| Board signal | Function |
| --- | --- |
| `CLOCK_50` | 50 MHz board clock |
| `KEY0` | active-low reset |
| `LEDR[7:0]` | result register R |
| `LEDG[0]` | Z |
| `LEDG[1]` | N |
| `LEDG[2]` | C |
| `LEDG[3]` | V |
| `HEX0` | low nibble of R, hexadecimal |
| `HEX1` | high nibble of R, hexadecimal |

Pin locations for the 28 port bits are listed in `fpga/de1/proc8_de1.qsf`.

### Wrapper

- **Demonstration clock.** `proc_8` has no clock-enable input. At 50 MHz, the
  110 edges up to the final result would last 2.2 µs. The wrapper therefore
  toggles a register every `CORE_CLK_HALF_PERIOD` = 3,125,000 cycles of
  `CLOCK_50`, giving an 8 Hz core clock. The final result then appears roughly
  14 seconds after reset release. The divisor is a generic.
- **Reset synchronizer.** `KEY0` passes through two registers: reset asserts
  asynchronously and deasserts synchronously to `CLOCK_50`. The core clock is
  held low during reset.
- **Seven-segment decoding.** Hexadecimal digits 0-F for the active-low DE1
  displays.

The project settings select VHDL-1993 and reserve all unused pins as
tri-stated inputs. The SDC file declares a 20 ns constraint on `CLOCK_50`, a
divide-by-6,250,000 generated clock for the core clock register and a false
path from the asynchronous `KEY0` input.

To compile, open `fpga/de1/proc8_de1.qpf` in Quartus II with Cyclone II device
support, or run from `fpga/de1/`:

```sh
quartus_sh --flow compile proc8_de1
```

## Repository structure

```text
rtl/             processor RTL: proc_8, ual_8 and the five ALU sub-units
tb/              self-checking testbenches and the reference package tb_pkg
sim/modelsim/    run_tests.do: ModelSim regression runner
fpga/de1/        DE1 top-level wrapper, Quartus II project, pins, SDC
```

## Limitations

- **ModelSim and Quartus II runs pending.** Neither the ModelSim runner nor the
  Quartus II compilation has been executed on this revision. Both need a
  workstation with these tools.
- **Default component binding.** `ual_8` and `proc_8` instantiate components
  without a configuration or `use` clause. The tool must bind each one to the
  entity of the same name in `work`.
- **Fixed program.** The ROM is a constant in `rtl/proc_8.vhd`, so a different
  program requires editing the RTL.
- **Minimal instruction set.** The only instructions are LOAD_A, LOAD_B, HALT
  and single ALU operations on A and B. There are no branches, data memory,
  register file or stack, and R cannot be used as an operand.
- **Silent MUL truncation.** The high byte of the product is discarded without
  setting C or V.
- **Generated core clock.** The 8 Hz clock is a register output, not a PLL
  output or a clock enable. No timing report covers it.

## Licensing

The processor core adapts an earlier educational design whose upstream
redistribution terms are not verified. The [MIT License](LICENSE) covers only
the original contributions of Mehdi Bouama: testbenches and reference model,
DE1 wrapper, ModelSim runner and documentation. See [NOTICE](NOTICE) for the
exact scope and attributions.
