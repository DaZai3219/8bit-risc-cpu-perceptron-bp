# RTL Design Documentation (`rtl/`)

This directory contains all synthesizable SystemVerilog modules for the 8-bit CPU and integrated perceptron branch predictor.

## Module Hierarchy

```text
cpu_top
├── u_pc         (pc.sv)           — 8-bit Program Counter
├── imem         (Ram.sv)          — 256x8 Instruction Memory
├── IR           (Register)        — 8-bit Instruction Register
├── u_perceptron (perceptron.sv)   — 4-entry Perceptron Branch Predictor
├── u_mar        (MAR.sv)          — 8-bit Memory Address Register
├── dmem         (Ram.sv)          — 256x8 Data Memory
├── MDR          (Register)        — 8-bit Memory Data Register
├── u_alu        (ALU.sv)          — 8-bit Arithmetic Logic Unit
│   ├── adder.sv                   — 8-bit Ripple-Carry Adder
│   ├── subtractor.sv              — 8-bit Subtractor
│   └── mux.sv                     — Operation Output Mux
└── CU           (control_unit.sv) — 12-State FSM Control Unit
```

*(Low-level storage primitives `memorycell_8bit.sv`, `memorycell_1bit.sv`, and `D_ff.sv` provide the structural flip-flop and register building blocks.)*

---

## Module Breakdown

### `cpu_top.sv`
Top-level processor integrating the datapath, register file (`gpr_q[7:0]`), memories, control unit, and perceptron predictor.
* **Bus Arbitration:** Drives `internal_bus` via a priority-encoded combinational mux (`alu_oe` > `oe_mdr` > `oe_mar` > `rd_read_en` > `oe_dmem`). Drives `external_bus` from `internal_bus` when `we_dram` is asserted.
* **PC Next-Address Mux:** `pc_in = pc_restore ? fallthrough_pc_q : internal_bus`, allowing `Branch_Recover` to restore `PC + 1` on a Taken-to-Not-Taken misprediction without routing `PC` onto `internal_bus`.
* **Branch Tracking & Counters:** Latches `branch_pc_q` on `re_iram` (`Fetch`), latches `fallthrough_pc_q` and `pred_latched_q` on `bp_latch` (`Decode`), and increments 16-bit performance counters (`bp_total_branches`, `bp_correct_preds`, `bp_mispreds`) on `bp_upd_en`.

### `control_unit.sv`
12-state synchronous FSM generating all datapath enables, memory read/write strobes, and branch predictor handshakes.

| State | Active Control Signals | Next State |
|-------|------------------------|------------|
| `Reset` | All deasserted | `Fetch` |
| `Fetch` | `re_iram = 1` (captures `branch_pc_q`) | `Fetch_1` |
| `Fetch_1` | `we_ir = 1`, `count_en = 1` | `Decode` |
| `Decode` | `BEQ`: `bp_latch = 1`; if `pred_taken_in`, `rd_read_en=1, reg_sel=1, ldr_pc=1`<br>`JMP`: `rd_read_en=1, reg_sel=1, ldr_pc=1` | `Exec_ALU` / `Exec_Mem_Addr` / `Exec_Branch` / `Fetch` |
| `Exec_ALU` | `alu_sel = opcode[1:0]`, `alu_oe = 1`, `reg_sel = 1`, `reg_wr = 1` | `Fetch` |
| `Exec_Mem_Addr` | `rd_read_en = 1`, `reg_sel = 0`, `we_mar = 1` (`MAR <= R[rs]`) | `Exec_Load_Read` (`LD`) / `Exec_Store_Write` (`ST`) |
| `Exec_Load_Read` | `re_dram = 1` | `Exec_Load_Write` |
| `Exec_Load_Write` | `oe_dmem = 1`, `reg_sel = 1`, `reg_wr = 1` (`R[rd] <= DMEM[MAR]`) | `Fetch` |
| `Exec_Store_Write` | `rd_read_en = 1`, `reg_sel = 1`, `we_dram = 1` (`DMEM[MAR] <= R[rd]`) | `Fetch` |
| `Exec_Branch` | `bp_upd_en = 1` (trains perceptron) | `Branch_Recover` (if mispredict) / `Fetch` (if hit) |
| `Branch_Recover` | `ldr_pc = 1`; if `r0_is_zero_in`, load `R[rd]`, else `pc_restore = 1` | `Fetch` |

### `perceptron.sv`
Synthesizable, multiplier-free branch predictor.
* **Parameters:** `THETA = 8'sd6` (confidence training threshold).
* **Storage:** `w[0:3][0:4]` (four 5-weight entries, 5-bit signed `-16..+15`) and `x[0:3][0:3]` (four 4-entry local history shift registers, 2-bit signed `{+1, -1, 0}`).
* **Combinational Path:** Reads `w[sel]` and `x[sel]` directly so `pred_taken` and 8-bit signed `y` are valid in the same `Decode` cycle.
* **Sequential Update:** Strictly gated by `upd_en` so multi-cycle non-branch states never corrupt weights or history. Uses `sat_update()` to clamp weights and prevent signed wraparound.

### `pc.sv`
8-bit synchronous Program Counter with reset to `8'h00`. `ldr_pc` takes priority over `count_en`.

### `ALU.sv`, `adder.sv`, `subtractor.sv`, `mux.sv`
8-bit combinational ALU supporting `ADD` (`2'b00`), `SUB` (`2'b01`), `AND` (`2'b10`), and `OR` (`2'b11`) with output enable `OE` and carry output `Cout`.

### `Ram.sv`, `MAR.sv`, `memorycell_8bit.sv`, `memorycell_1bit.sv`, `D_ff.sv`
Synchronous 256x8 RAM (`imem` and `dmem`), 8-bit address/instruction/data registers, and structural 1-bit/8-bit storage cells.