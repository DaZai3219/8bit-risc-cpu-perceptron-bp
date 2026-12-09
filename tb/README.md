# Verification & Testbench Documentation (`tb/`)

This directory contains the SystemVerilog testbenches used to verify the integrated CPU + perceptron predictor and the standalone perceptron module.

## Testbench Files

| File | Scope | Verification Type |
|------|-------|-------------------|
| `tb_cpu_perceptron.sv` | Full `cpu_top` (datapath + FSM + `perceptron`) | Self-checking with assertions, watchdog timer, live branch trace, and accuracy summary |
| `perceptron_tb.sv` | Standalone `perceptron` module | Directed branch-outcome stimulus verifying weight updates and dot-product sign |

---

## `tb_cpu_perceptron.sv` Test Plan

The integrated testbench loads a 23-instruction program into `DUT.imem.mem` and initial constants into `DUT.dmem.mem`, then runs until sentinel `R3 == 8'h02` (or a 500-cycle watchdog timeout).

### 1. Functional Coverage
* **Memory & ALU Chain (`PC 0–7`):** Loads operands from `DMEM[0]`, `DMEM[1]`, and `DMEM[4]`, runs `ADD` -> `SUB` -> `AND` -> `OR` on `R7` (`0x0A -> 0x0E -> 0x0D -> 0x04 -> 0x05`), and stores `R7` back to `DMEM[4]`.
* **Loop Setup (`PC 8–13`):** Loads loop counter `R0 = 8`, exit target `R1 = 17` (`0x11`), and loop start `R2 = 14` (`0x0E`).
* **Countdown Loop (`PC 14–16`):** Decrements `R0` from `8` down to `0`, executing `BEQ R1` at `PC = 15` (`sel = 3`) 8 times (7 Not Taken, 1 Taken) with `JMP R2` looping back.
* **Speculative Taken-Branch Trap Test (`PC 17–22`):** With `R0 == 0`, executes `BEQ R1` at `PC = 20` (`sel = 0`) targeting `PC = 22`. If the branch fails or mis-recovers, the trap instruction at `PC = 21` (`ADD R3, R6`) corrupts `R3` to `0x05` instead of `0x02`.

### 2. Branch Predictor Scenario Matrix

| Scenario | Predicted | Actual | Location | Verified Behavior |
|----------|:---------:|:------:|----------|-------------------|
| Cold start | Taken (`y=0`) | Not Taken | `PC=15`, Iter 1 | `Branch_Recover` restores `PC=16`; `w0` decrements to `-1` |
| Learned loop body | Not Taken (`y<0`) | Not Taken | `PC=15`, Iters 2–7 | 0-cycle penalty hit; weights reinforce |
| Loop exit | Not Taken (`y<0`) | Taken | `PC=15`, Iter 8 | `Branch_Recover` redirects `PC=17` |
| Cold taken branch | Taken (`y=0`) | Taken | `PC=20` | 0-cycle penalty hit; skips trap at `PC=21` |

---

## Running Simulations

### Vivado CLI (`xsim`)
```bash
# Integrated CPU + Perceptron self-checking testbench
xvlog --sv rtl/*.sv tb/tb_cpu_perceptron.sv
xelab tb_cpu_perceptron -debug typical -s cpu_sim
xsim cpu_sim -runall
```

### Vivado GUI
1. Set `tb_cpu_perceptron.sv` as the simulation top under **Simulation Sources**.
2. Click **Run Behavioral Simulation**.
3. Run `run all` in the Tcl console (the program completes in ~2000 ns, beyond Vivado's default 1000 ns stop time).

---

## Expected Output

```text
================ FUNCTIONAL CHECKS ================
[PASS] R0 (Loop counter drained)  = 0x00
[PASS] R1 (Final branch target)   = 0x16
[PASS] R2 (Loop start PC)         = 0x0e
[PASS] R3 (Sentinel, trap skipped)= 0x02
[PASS] R4 (Final pointer)         = 0x08
[PASS] R5 (Const 1)               = 0x01
[PASS] R6 (Const 4)               = 0x04
[PASS] R7 (ALU chain result)      = 0x05
[PASS] DMEM[4] (STORE result)     = 0x05

============== PERCEPTRON BP SUMMARY ==============
Total Branches    : 9 (expected 9)
Correct Predicts  : 7 (expected 7)
Mispredictions    : 2 (expected 2)
Prediction Acc.   : 77.8%

>>> ALL CPU + PERCEPTRON TESTS PASSED <<<
```