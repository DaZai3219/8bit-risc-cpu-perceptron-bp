`timescale 1ns/1ps

module cpu_top (
    input  logic clk,
    input  logic rst
);

    logic [7:0] internal_bus;
    logic [7:0] external_bus;

    logic oe_dmem;
    logic ext_drive;

    logic count_en, ldr_pc, pc_restore;
    logic bp_latch, bp_upd_en;
    logic we_ir, re_ir;
    logic we_iram, re_iram;
    logic we_mar,  oe_mar;
    logic we_mdr,  oe_mdr;
    logic reg_wr,  reg_rd, reg_sel;
    logic rd_read_en;
    logic re_dram, we_dram;
    logic [1:0] alu_sel;
    logic alu_oe;

    // --- Branch Predictor Signals & Counters ---
    logic [7:0]        branch_pc_q;
    logic [7:0]        fallthrough_pc_q;
    logic              pred_taken_w;
    logic              pred_latched_q;
    logic signed [1:0] pred_s_w;
    logic signed [7:0] perc_y_w;
    logic signed [1:0] actual_taken_s;
    logic              mispredict;

    logic [15:0]       bp_total_branches;
    logic [15:0]       bp_correct_preds;
    logic [15:0]       bp_mispreds;

    // --- Program Counter ---
    logic [7:0] pc_out;
    logic [7:0] pc_in;
    assign pc_in = pc_restore ? fallthrough_pc_q : internal_bus;

    pc u_pc (
        .pc_in   (pc_in),
        .count_en(count_en),
        .ldr_pc  (ldr_pc),
        .rst     (rst),
        .clk     (clk),
        .pc_out  (pc_out)
    );

    // --- Instruction Memory ---
    logic [7:0] imem_q;
    Ram imem (
        .din (8'h00),
        .addr(pc_out),
        .clk (clk),
        .we  (we_iram),
        .re  (re_iram),
        .dout(imem_q)
    );

    logic re_dram_latched;
    always_ff @(posedge clk or posedge rst) begin
        if (rst) re_dram_latched <= 1'b0;
        else     re_dram_latched <= re_dram;
    end

    // --- Instruction Register ---
    logic [7:0] ir_out;
    Register IR (
        .Din        (imem_q),
        .clk        (clk),
        .rst        (rst),
        .wr_en      (we_ir),
        .rd_en      (re_ir),
        .stored_data(ir_out),
        .Dout       ()
    );

    // --- Register File ---
    logic [2:0] rd_addr;
    logic [2:0] rs_addr;
    logic [7:0] gpr_q [7:0];

    always_ff @(posedge clk) begin
        if (rst) begin
            for (int j = 0; j < 8; j++) gpr_q[j] <= 8'h00;
        end else if (reg_wr) begin
            gpr_q[rd_addr] <= internal_bus;
        end
    end

    logic [7:0] rs_data;
    logic [7:0] rd_data;

    always_comb begin
        rs_data = gpr_q[rs_addr];
        rd_data = gpr_q[rd_addr];
    end

    logic r0_is_zero;
    assign r0_is_zero     = (gpr_q[0] == 8'h00);
    assign actual_taken_s = r0_is_zero ? 2'sd1 : -2'sd1;
    assign mispredict     = (pred_latched_q != r0_is_zero);

    // --- Perceptron Branch Predictor ---
    perceptron #(
        .THETA(8'sd6)
    ) u_perceptron (
        .clk       (clk),
        .rst       (rst),
        .upd_en    (bp_upd_en),
        .taken     (actual_taken_s),
        .sel       (branch_pc_q[1:0]),
        .y         (perc_y_w),
        .pred      (pred_s_w),
        .pred_taken(pred_taken_w)
    );

    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
            branch_pc_q       <= 8'h00;
            fallthrough_pc_q  <= 8'h00;
            pred_latched_q    <= 1'b0;
            bp_total_branches <= 16'd0;
            bp_correct_preds  <= 16'd0;
            bp_mispreds       <= 16'd0;
        end else begin
            // Capture current instruction PC before Fetch_1 increments it
            if (re_iram) begin
                branch_pc_q <= pc_out;
            end

            // Capture fallthrough PC (PC+1) and prediction in Decode
            if (bp_latch) begin
                fallthrough_pc_q <= pc_out;
                pred_latched_q   <= pred_taken_w;
            end

            // Update accuracy counters on branch resolution
            if (bp_upd_en) begin
                bp_total_branches <= bp_total_branches + 16'd1;
                if (mispredict)
                    bp_mispreds      <= bp_mispreds + 16'd1;
                else
                    bp_correct_preds <= bp_correct_preds + 16'd1;
            end
        end
    end

    // --- MAR, Data Memory, MDR ---
    logic [7:0] mar_q;
    MAR u_mar (
        .Din        (internal_bus),
        .clk        (clk),
        .rst        (rst),
        .wr_en      (we_mar),
        .rd_en      (oe_mar),
        .stored_data(mar_q),
        .Dout       ()
    );

    logic [7:0] dmem_q;
    Ram dmem (
        .din (external_bus),
        .addr(mar_q),
        .clk (clk),
        .we  (we_dram),
        .re  (re_dram),
        .dout(dmem_q)
    );

    logic [7:0] mdr_out;
    Register MDR (
        .Din        (internal_bus),
        .clk        (clk),
        .rst        (rst),
        .wr_en      (we_mdr),
        .rd_en      (oe_mdr),
        .stored_data(mdr_out),
        .Dout       ()
    );

    // --- ALU ---
    logic [7:0] alu_out;
    ALU u_alu (
        .A     (rd_data),
        .B     (rs_data),
        .S     (alu_sel),
        .OE    (alu_oe),
        .rst   (rst),
        .result(alu_out),
        .Cout  ()
    );

    // --- Internal & External Buses ---
    typedef enum logic [2:0] {BUS_NONE, BUS_ALU, BUS_MDR, BUS_MAR, BUS_REG, BUS_DMEM} bus_src_e;
    bus_src_e bus_src;

    always_comb begin
        internal_bus = 8'h00;
        bus_src      = BUS_NONE;
        if      (alu_oe)     begin internal_bus = alu_out;                       bus_src = BUS_ALU;  end
        else if (oe_mdr)     begin internal_bus = mdr_out;                       bus_src = BUS_MDR;  end
        else if (oe_mar)     begin internal_bus = mar_q;                         bus_src = BUS_MAR;  end
        else if (rd_read_en) begin internal_bus = (reg_sel ? rd_data : rs_data); bus_src = BUS_REG;  end
        else if (oe_dmem)    begin internal_bus = dmem_q;                        bus_src = BUS_DMEM; end
    end

    assign ext_drive    = we_dram;
    assign external_bus = ext_drive ? internal_bus : 8'h00;

    // --- Control Unit ---
    control_unit CU (
        .clk            (clk),
        .rst            (rst),
        .IR             (ir_out),
        .r0_is_zero_in  (r0_is_zero),
        .pred_taken_in  (pred_taken_w),
        .pred_latched_in(pred_latched_q),
        .count_en       (count_en),
        .count_oe       (),
        .ldr_pc         (ldr_pc),
        .pc_restore     (pc_restore),
        .bp_latch       (bp_latch),
        .bp_upd_en      (bp_upd_en),
        .we_ir          (we_ir),
        .re_ir          (re_ir),
        .we_mar         (we_mar),
        .oe_mar         (oe_mar),
        .we_mdr         (we_mdr),
        .oe_mdr         (oe_mdr),
        .reg_wr         (reg_wr),
        .reg_rd         (reg_rd),
        .reg_sel        (reg_sel),
        .rd_read_en     (rd_read_en),
        .rd_addr        (rd_addr),
        .rs_addr        (rs_addr),
        .re_iram        (re_iram),
        .we_iram        (we_iram),
        .re_dram        (re_dram),
        .we_dram        (we_dram),
        .alu_sel        (alu_sel),
        .alu_oe         (alu_oe),
        .oe_dmem        (oe_dmem)
    );

    // --- Simulation Trace ---
    always_ff @(posedge clk) begin
        if (rst) begin
            $display("[%0t] RESET asserted; PC=%0h", $time, pc_out);
        end else begin
            if (re_iram)   $display("[%0t] FETCH: PC=%0h IMEM[PC]->imem_q=%0h", $time, pc_out, imem_q);
            if (we_ir)     $display("[%0t] IR LOAD: IR<=%0h (op=%0b rd=%0d rs=%0d)", $time, imem_q, imem_q[7:5], imem_q[4:2], (3'd4 + imem_q[1:0]));
            if (count_en)  $display("[%0t] PC INC request", $time);
            if (ldr_pc)    $display("[%0t] PC LOAD: PC <= %0h (%s)", $time, pc_in, pc_restore ? "RESTORE PC+1" : "TARGET");
            if (bp_upd_en) $display("[%0t] BP RESOLVE: PC=%0h sel=%0d y=%0d pred=%0b actual=%0b -> %s",
                                    $time, branch_pc_q, branch_pc_q[1:0], perc_y_w, pred_latched_q, r0_is_zero,
                                    mispredict ? "MISPREDICT" : "HIT");

            case (bus_src)
                BUS_ALU:  $display("[%0t] ALU: A=%0h B=%0h -> %0h", $time, rd_data, rs_data, internal_bus);
                BUS_MDR:  $display("[%0t] INTERNAL<=MDR  = %0h", $time, internal_bus);
                BUS_MAR:  $display("[%0t] INTERNAL<=MAR  = %0h", $time, internal_bus);
                BUS_REG:  $display("[%0t] INTERNAL<=REG  = %0h (from %s)", $time, internal_bus, (reg_sel ? "RD" : "RS"));
                BUS_DMEM: $display("[%0t] INTERNAL<=DMEM = %0h", $time, internal_bus);
                default: ;
            endcase

            if (we_mar)  $display("[%0t] MAR WRITE: MAR <= %0h", $time, internal_bus);
            if (re_dram) $display("[%0t] DMEM READ: addr=%0d -> dmem_q=%0h", $time, mar_q, dmem_q);
            if (we_dram) $display("[%0t] DMEM WRITE: addr=%0d <= %0h", $time, mar_q, external_bus);
            if (we_mdr)  $display("[%0t] MDR WRITE: MDR <= %0h", $time, internal_bus);
            if (reg_wr)  $display("[%0t] REG WRITE: R[%0d] <= %0h", $time, rd_addr, internal_bus);

            $display("[%0t] CTRL: IR=%0h PC=%0h ST=%0s", $time, ir_out, pc_out, CU.state.name());
        end
    end

endmodule