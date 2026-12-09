`timescale 1ns/1ps

module tb_cpu_perceptron;

    logic clk = 1'b0;
    logic rst = 1'b1;

    cpu_top DUT (
        .clk(clk),
        .rst(rst)
    );

    always #5 clk = ~clk;

    int errors      = 0;
    int cycle_count = 0;

    task automatic check_eq(
        input string      name,
        input logic [7:0] actual,
        input logic [7:0] expected
    );
        if (actual !== expected) begin
            $error("[FAIL] %s: got 0x%02h, expected 0x%02h", name, actual, expected);
            errors++;
        end else begin
            $display("[PASS] %s = 0x%02h", name, actual);
        end
    endtask

    // Live monitor for each BEQ resolution and weight vector before update
    always @(posedge clk) begin
        if (!rst) begin
            cycle_count <= cycle_count + 1;
            if (DUT.bp_upd_en) begin
                $display("[Cycle %0d] BEQ @ PC=%0d (sel=%0d) | R0=%0d | y=%0d | Pred=%s | Actual=%s | %s | W=[%0d,%0d,%0d,%0d,%0d]",
                    cycle_count,
                    DUT.branch_pc_q,
                    DUT.branch_pc_q[1:0],
                    DUT.gpr_q[0],
                    DUT.perc_y_w,
                    DUT.pred_latched_q ? "T " : "NT",
                    DUT.r0_is_zero     ? "T " : "NT",
                    DUT.mispredict     ? "MISS -> RECOVER" : "HIT",
                    DUT.u_perceptron.w[DUT.branch_pc_q[1:0]][0],
                    DUT.u_perceptron.w[DUT.branch_pc_q[1:0]][1],
                    DUT.u_perceptron.w[DUT.branch_pc_q[1:0]][2],
                    DUT.u_perceptron.w[DUT.branch_pc_q[1:0]][3],
                    DUT.u_perceptron.w[DUT.branch_pc_q[1:0]][4]
                );
            end
        end
    end

    initial begin
        // --- 1. Clear Memories ---
        for (int i = 0; i < 256; i++) begin
            DUT.imem.mem[i] = 8'h00;
            DUT.dmem.mem[i] = 8'h00;
        end

        // --- 2. Load Test Program ---
        // ALU + Memory Chain
        DUT.imem.mem[0]  = 8'h94; // LD  R5, R4  -> R5 = DMEM[0] = 0x01
        DUT.imem.mem[1]  = 8'h99; // LD  R6, R5  -> R6 = DMEM[1] = 0x04
        DUT.imem.mem[2]  = 8'h9E; // LD  R7, R6  -> R7 = DMEM[4] = 0x0A
        DUT.imem.mem[3]  = 8'h1E; // ADD R7, R6  -> R7 = 0x0A + 0x04 = 0x0E
        DUT.imem.mem[4]  = 8'h3D; // SUB R7, R5  -> R7 = 0x0E - 0x01 = 0x0D
        DUT.imem.mem[5]  = 8'h5E; // AND R7, R6  -> R7 = 0x0D & 0x04 = 0x04
        DUT.imem.mem[6]  = 8'h7D; // OR  R7, R5  -> R7 = 0x04 | 0x01 = 0x05
        DUT.imem.mem[7]  = 8'hBE; // ST  R7, R6  -> DMEM[R6=4] = R7 = 0x05

        // Loop Setup (8 iterations -> 7 NT + 1 T)
        DUT.imem.mem[8]  = 8'h83; // LD  R0, R7  -> R0 = DMEM[5] = 0x08
        DUT.imem.mem[9]  = 8'h13; // ADD R4, R7  -> R4 = 0x05
        DUT.imem.mem[10] = 8'h11; // ADD R4, R5  -> R4 = 0x06
        DUT.imem.mem[11] = 8'h84; // LD  R1, R4  -> R1 = DMEM[6] = 0x11 (PC 17)
        DUT.imem.mem[12] = 8'h11; // ADD R4, R5  -> R4 = 0x07
        DUT.imem.mem[13] = 8'h88; // LD  R2, R4  -> R2 = DMEM[7] = 0x0E (PC 14)

        // Countdown Loop (BEQ @ PC=15 -> sel=3)
        DUT.imem.mem[14] = 8'h21; // SUB R0, R5  -> R0 = R0 - 1 (7..0)
        DUT.imem.mem[15] = 8'hC4; // BEQ R1      -> if (R0==0) PC = 17
        DUT.imem.mem[16] = 8'hE8; // JMP R2      -> PC = 14

        // Taken-Branch Verification (BEQ @ PC=20 -> sel=0, R0 is already 0)
        DUT.imem.mem[17] = 8'h11; // ADD R4, R5  -> R4 = 0x08
        DUT.imem.mem[18] = 8'h84; // LD  R1, R4  -> R1 = DMEM[8] = 0x16 (PC 22)
        DUT.imem.mem[19] = 8'h6D; // OR  R3, R5  -> R3 = 0x01
        DUT.imem.mem[20] = 8'hC4; // BEQ R1      -> Taken (pred=T, actual=T -> HIT), jumps to PC 22
        DUT.imem.mem[21] = 8'h0E; // ADD R3, R6  -> TRAP! Must be skipped (would make R3=0x05)
        DUT.imem.mem[22] = 8'h0D; // ADD R3, R5  -> R3 = 0x02 (completion sentinel)

        // --- 3. Initialize Data Memory ---
        DUT.dmem.mem[0] = 8'h01;  // Const 1
        DUT.dmem.mem[1] = 8'h04;  // Const 4 / DMEM pointer
        DUT.dmem.mem[4] = 8'h0A;  // Initial ALU operand
        DUT.dmem.mem[5] = 8'h08;  // Loop iterations (7 NT + 1 T)
        DUT.dmem.mem[6] = 8'h11;  // Loop exit PC = 17
        DUT.dmem.mem[7] = 8'h0E;  // Loop start PC = 14
        DUT.dmem.mem[8] = 8'h16;  // Skip-trap target PC = 22

        // --- 4. Reset (hold across 2 rising edges for sync + async reset blocks) ---
        rst = 1'b1;
        repeat (2) @(posedge clk);
        @(negedge clk);
        rst = 1'b0;

        // --- 5. Run until Sentinel (R3 == 0x02) or Watchdog ---
        fork
            begin : wait_done
                wait (DUT.gpr_q[3] == 8'h02);
                repeat (2) @(posedge clk);
            end
            begin : watchdog
                repeat (500) @(posedge clk);
                $error("[FAIL] Watchdog timeout! PC stuck at 0x%02h, R3=0x%02h", DUT.pc_out, DUT.gpr_q[3]);
                errors++;
            end
        join_any
        disable fork;

        // --- 6. Functional Assertions ---
        $display("\n================ FUNCTIONAL CHECKS ================");
        check_eq("R0 (Loop counter drained) ", DUT.gpr_q[0],    8'h00);
        check_eq("R1 (Final branch target)  ", DUT.gpr_q[1],    8'h16);
        check_eq("R2 (Loop start PC)        ", DUT.gpr_q[2],    8'h0E);
        check_eq("R3 (Sentinel, trap skipped)", DUT.gpr_q[3],   8'h02);
        check_eq("R4 (Final pointer)        ", DUT.gpr_q[4],    8'h08);
        check_eq("R5 (Const 1)              ", DUT.gpr_q[5],    8'h01);
        check_eq("R6 (Const 4)              ", DUT.gpr_q[6],    8'h04);
        check_eq("R7 (ALU chain result)     ", DUT.gpr_q[7],    8'h05);
        check_eq("DMEM[4] (STORE result)    ", DUT.dmem.mem[4], 8'h05);

        // --- 7. Branch Predictor Assertions & Summary ---
        $display("\n============== PERCEPTRON BP SUMMARY ==============");
        $display("Total Cycles      : %0d", cycle_count);
        $display("Total Branches    : %0d (expected 9)", DUT.bp_total_branches);
        $display("Correct Predicts  : %0d (expected 7)", DUT.bp_correct_preds);
        $display("Mispredictions    : %0d (expected 2)", DUT.bp_mispreds);
        if (DUT.bp_total_branches > 0) begin
            $display("Prediction Acc.   : %0.1f%%",
                (100.0 * DUT.bp_correct_preds) / DUT.bp_total_branches);
        end

        if (DUT.bp_total_branches !== 16'd9 || DUT.bp_correct_preds !== 16'd7 || DUT.bp_mispreds !== 16'd2) begin
            $error("[FAIL] Branch predictor counts mismatch (got %0d/%0d/%0d, expected 9/7/2)",
                DUT.bp_total_branches, DUT.bp_correct_preds, DUT.bp_mispreds);
            errors++;
        end

        if (errors == 0)
            $display("\n>>> ALL CPU + PERCEPTRON TESTS PASSED <<<");
        else
            $display("\n>>> TEST FAILED WITH %0d ERROR(S) <<<", errors);

        $finish;
    end

endmodule