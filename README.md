# 8-Bit RISC-Style CPU with Integrated Perceptron Branch Predictor

A custom 8-bit Harvard-architecture CPU designed in synthesizable SystemVerilog, integrated with a multiplier-free perceptron branch predictor and verified via a self-checking testbench in Vivado xsim.

## Repository Navigation

| Directory | Contents | Documentation |
|-----------|----------|---------------|
| `rtl/` | Synthesizable SystemVerilog CPU datapath, FSM control unit, and perceptron branch predictor | [RTL Architecture & Module Guide](rtl/README.md) |
| `tb/` | Self-checking integrated CPU testbench and standalone perceptron unit testbench | [Verification & Testbench Guide](tb/README.md) |

---

## Architectural Overview

The processor implements a multi-cycle, 8-bit Harvard RISC-style microarchitecture with separate 256-byte instruction and data memories (`imem` and `dmem`), an 8-register general-purpose register file (`R0`–`R7`), an 8-bit ALU, and a speculative branch prediction unit.

### Core Specifications

* **Architecture:** 8-bit Harvard (separate 8-bit address space for instruction and data memory: 256 B each)
* **Instruction Width:** 8-bit fixed-width RISC-style encoding
* **Register File:** Eight 8-bit registers (`R0`–`R7`); dual combinational read ports (`Rd`, `Rs`), single synchronous write port (`Rd`)
* **ALU Operations:** 8-bit `ADD`, `SUB`, `AND`, `OR` with Carry/Borrow flags
* **Control Path:** 12-state synchronous FSM (`control_unit.sv`) with speculative branch execution and 1-cycle misprediction recovery
* **Branch Predictor:** 4-entry, 4-bit history perceptron predictor with 5-bit saturating signed weights (`-16` to `+15`) and multiplier-free dot-product/update logic

---

## Instruction Set Architecture (ISA)

All instructions follow a fixed 8-bit format:

```text
  7     5   4     2   1   0
+---------+---------+-------+
| Opcode  |   Rd    |  Rs   |
| (3-bit) | (R0-R7) | (R4-7)|
+---------+---------+-------+
```

* `Rd` (`IR[4:2]`): Selects any of the 8 registers (`R0`–`R7`) as destination, store data source, or branch/jump target address.
* `Rs` (`IR[1:0]`): Maps to the upper four registers (`2'b00 -> R4`, `2'b01 -> R5`, `2'b10 -> R6`, `2'b11 -> R7`) to keep instructions within 8 bits.
* `R0`: Serves as the implicit zero-comparison register for `BEQ` (`r0_is_zero = (R0 == 8'h00)`).

| Opcode | Mnemonic | Syntax | RTL Operation | Cycles |
|:------:|:--------:|--------|---------------|:------:|
| `000` | `ADD` | `ADD Rd, Rs` | `Rd <- Rd + Rs` | 4 |
| `001` | `SUB` | `SUB Rd, Rs` | `Rd <- Rd - Rs` | 4 |
| `010` | `AND` | `AND Rd, Rs` | `Rd <- Rd & Rs` | 4 |
| `011` | `OR`  | `OR Rd, Rs`  | `Rd <- Rd \| Rs` | 4 |
| `100` | `LD`  | `LD Rd, Rs`  | `Rd <- DMEM[Rs]` | 6 |
| `101` | `ST`  | `ST Rd, Rs`  | `DMEM[Rs] <- Rd` | 5 |
| `110` | `BEQ` | `BEQ Rd`     | `if (R0 == 0) PC <- Rd` | 4 (hit) / 5 (miss) |
| `111` | `JMP` | `JMP Rd`     | `PC <- Rd` | 3 |

---

## Datapath & Execution Flow

The datapath connects the Register File, ALU, Memory Address Register (`MAR`), Memory Data Register (`MDR`), Program Counter (`PC`), and Data Memory (`dmem`) over a priority-arbitrated 8-bit `internal_bus` and an 8-bit `external_bus` for memory writes.

1. **Fetch (`Fetch` -> `Fetch_1`):** Reads `IMEM[PC]`, captures `branch_pc_q <= PC`, latches the instruction into `IR`, and increments `PC` (`PC + 1`).
2. **Decode (`Decode`):** Decodes `IR[7:5]`. ALU and memory ops branch to their execution states. `JMP` loads `PC <= R[rd]` immediately. `BEQ` queries the perceptron using `branch_pc_q[1:0]`, latches `fallthrough_pc_q <= PC` and `pred_latched_q`, and speculatively loads `PC <= R[rd]` if predicted taken.
3. **Execute & Writeback:**
   * **ALU (`Exec_ALU`):** Drives `alu_out` onto `internal_bus` and writes `R[rd]`.
   * **Load (`Exec_Mem_Addr` -> `Exec_Load_Read` -> `Exec_Load_Write`):** Loads `MAR <= R[rs]`, reads `DMEM[MAR]`, and writes `R[rd]`.
   * **Store (`Exec_Mem_Addr` -> `Exec_Store_Write`):** Loads `MAR <= R[rs]` and writes `R[rd]` to `DMEM[MAR]` via `external_bus`.
4. **Branch Resolution (`Exec_Branch` -> `Branch_Recover`):**
   * Pulses `bp_upd_en` for 1 cycle to train the perceptron and shift the branch outcome into history.
   * **Prediction Hit:** `PC` is already correct; FSM returns directly to `Fetch` (0-cycle penalty).
   * **Misprediction:** FSM enters `Branch_Recover` for 1 cycle to load `R[rd]` (missed taken) or restore `fallthrough_pc_q` (missed not-taken).

---

## Perceptron Branch Predictor

The branch predictor (`rtl/perceptron.sv`) implements a hardware-friendly Jiménez & Lin perceptron classifier indexed by `PC[1:0]`:

* **Prediction:** Computes the combinational dot product using the selected entry's bias weight $w_0$, four history weights $w_1 \dots w_4$, and 4-bit local branch history $x_1 \dots x_4 \in \{+1, -1\}$:
  $$y = w_0 + \sum_{i=1}^{4} w_i \cdot x_i$$
  If $y \ge 0$, predict **Taken** (`+1`); otherwise predict **Not Taken** (`-1`).
* **Multiplier-Free Implementation:** Because $x_i$ and the actual outcome $t$ are restricted to $\{+1, -1\}$, all multiplications reduce to conditional add/subtract logic, eliminating DSP/multiplier overhead.
* **Training Rule:** On `bp_upd_en`, if the prediction was wrong (`taken != pred`) or confidence is low (`|y| <= THETA`, default `THETA = 6`), each weight updates with 5-bit signed saturation (`-16` to `+15`):
  $$w_i \leftarrow \text{sat}(w_i + t \cdot x_i), \quad x_0 = +1$$
  The actual outcome $t$ is then shifted into the entry's 4-stage history register.

---

## Quick Start (Simulation)

### Vivado Command Line
```bash
xvlog --sv rtl/*.sv tb/tb_cpu_perceptron.sv
xelab tb_cpu_perceptron -debug typical -s cpu_sim
xsim cpu_sim -runall
```

### Vivado GUI
1. Add all files under `rtl/` as **Design Sources**.
2. Add `tb/tb_cpu_perceptron.sv` as a **Simulation Source** and set it as top.
3. Run **Behavioral Simulation**, then execute `run all` in the Tcl console to run through `$finish`.

See [tb/README.md](tb/README.md) for the full test program, assertions, and expected output (`7/9` branch hits, `77.8%` accuracy).

---

## License

MIT License — see [LICENSE](LICENSE).
