# 8-Bit RISC-Style CPU with Integrated Perceptron Branch Predictor

A custom 8-bit Harvard-architecture CPU implemented in synthesizable SystemVerilog, integrated with a multiplier-free perceptron branch predictor and verified through a self-checking testbench in Vivado xsim.

## Key Features

* **Custom 8-Bit RISC-Style ISA:** 8-bit fixed-width instructions supporting arithmetic, bitwise logic, load/store memory access, conditional branching (`BEQ`), and unconditional jumps (`JMP`).
* **Harvard Datapath:** Separate 256-byte instruction memory (`imem`) and 256-byte data memory (`dmem`), eight 8-bit general-purpose registers (`R0`–`R7`), 8-bit ALU, MAR, MDR, IR, and multi-cycle FSM control unit.
* **Perceptron Branch Predictor:**
  * 4-entry perceptron table indexed by branch address `PC[1:0]`.
  * 4-bit local branch history (`+1` / `-1`) and 5 signed saturating 5-bit weights per entry (`w0` bias + `w1..w4` history weights).
  * **Multiplier-free datapath:** Dot product and weight updates use sign-controlled add/subtract logic instead of hardware multipliers.
  * **Speculative execution & recovery:** Predicts `BEQ` in `Decode`, verifies and trains via a gated `upd_en` pulse in `Exec_Branch`, incurs **0 penalty cycles** on a hit, and recovers in **1 cycle** (`Branch_Recover`) on a misprediction.
* **Self-Checking Verification:** Automated SystemVerilog testbench validating all 8 instructions, loop control flow, all four prediction/outcome cases, and live branch prediction accuracy counters.

---

## Instruction Set Architecture (ISA)

All instructions are 8 bits wide:

```text
+-----------+--------------------+-------------------+
|  [7:5]    |       [4:2]        |       [1:0]       |
|  Opcode   |   Rd (R0 - R7)     |   Rs (R4 - R7)    |
+-----------+--------------------+-------------------+
