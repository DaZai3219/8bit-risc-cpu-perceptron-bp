`timescale 1ns/1ps

module control_unit(
  input  logic       clk,
  input  logic       rst,
  input  logic [7:0] IR,
  input  logic       r0_is_zero_in,
  input  logic       pred_taken_in,     // Live perceptron prediction in Decode
  input  logic       pred_latched_in,   // Latched prediction checked in Exec_Branch
  output logic       count_en,
  output logic       count_oe,
  output logic       ldr_pc,
  output logic       pc_restore,        // 1: restore PC+1 on T->NT mispredict
  output logic       bp_latch,          // Latch fallthrough PC and prediction in Decode
  output logic       bp_upd_en,         // Train perceptron in Exec_Branch
  output logic       we_ir,
  output logic       re_ir,
  output logic       we_mar,
  output logic       oe_mar,
  output logic       we_mdr,
  output logic       oe_mdr,
  output logic       reg_wr,
  output logic       reg_rd,
  output logic       reg_sel,
  output logic       rd_read_en,
  output logic [2:0] rd_addr,
  output logic [2:0] rs_addr,
  output logic       re_iram,
  output logic       we_iram,
  output logic       re_dram,
  output logic       we_dram,
  output logic [1:0] alu_sel,
  output logic       alu_oe,
  output logic       oe_dmem
);

  typedef enum logic [3:0] {
    Reset,
    Fetch,
    Fetch_1,
    Decode,
    Exec_ALU,
    Exec_Mem_Addr,
    Exec_Load_Read,
    Exec_Load_Wait,
    Exec_Load_Write,
    Exec_Store_Write,
    Exec_Branch,
    Branch_Recover
  } control_state;

  control_state state, next;

  wire [2:0] opcode = IR[7:5];
  assign rd_addr = IR[4:2];

  always_comb begin
    case (IR[1:0])
      2'b00: rs_addr = 3'd4;
      2'b01: rs_addr = 3'd5;
      2'b10: rs_addr = 3'd6;
      2'b11: rs_addr = 3'd7;
    endcase
  end

  task automatic zero;
    begin
      count_en   = 0; count_oe   = 0; ldr_pc     = 0;
      pc_restore = 0; bp_latch   = 0; bp_upd_en  = 0;
      we_ir      = 0; re_ir      = 0;
      we_mar     = 0; oe_mar     = 0;
      we_mdr     = 0; oe_mdr     = 0;
      reg_wr     = 0; reg_rd     = 0; reg_sel    = 0; rd_read_en = 0;
      re_iram    = 0; we_iram    = 0;
      re_dram    = 0; we_dram    = 0;
      alu_sel    = 2'b00; alu_oe = 0;
      oe_dmem    = 0;
    end
  endtask

  always_ff @(posedge clk or posedge rst) begin
    if (rst) state <= Reset;
    else     state <= next;
  end

  always_comb begin
    zero();
    next = state;

    case (state)

      Reset: begin
        next = Fetch;
      end

      Fetch: begin
        re_iram = 1'b1;
        next = Fetch_1;
      end

      Fetch_1: begin
        we_ir    = 1'b1;
        count_en = 1'b1;
        next     = Decode;
      end

      Decode: begin
        case (opcode)
          3'b000, 3'b001, 3'b010, 3'b011: next = Exec_ALU;
          3'b100, 3'b101:                 next = Exec_Mem_Addr;

          // BEQ Rd: speculatively apply perceptron prediction immediately
          3'b110: begin
            bp_latch = 1'b1;
            if (pred_taken_in) begin
              rd_read_en = 1'b1;
              reg_sel    = 1'b1; // Drive R[rd] onto internal_bus
              ldr_pc     = 1'b1;
            end
            next = Exec_Branch;
          end

          // JMP Rd: unconditional jump to R[rd]
          3'b111: begin
            rd_read_en = 1'b1;
            reg_sel    = 1'b1;   // Drive R[rd] onto internal_bus
            ldr_pc     = 1'b1;
            next       = Fetch;
          end

          default: next = Fetch;
        endcase
      end

      Exec_ALU: begin
        alu_sel = opcode[1:0];
        alu_oe  = 1'b1;
        reg_sel = 1'b1;
        reg_wr  = 1'b1;
        next    = Fetch;
      end

      Exec_Mem_Addr: begin
        rd_read_en = 1'b1;
        reg_sel    = 1'b0; // MAR <= R[rs]
        we_mar     = 1'b1;

        if (opcode == 3'b100)
          next = Exec_Load_Read;
        else
          next = Exec_Store_Write;
      end

      Exec_Load_Read: begin
        re_dram = 1'b1;
        next    = Exec_Load_Write;
      end

      Exec_Load_Wait: begin
        next = Exec_Load_Write;
      end

      Exec_Load_Write: begin
        oe_dmem = 1'b1;
        reg_sel = 1'b1;
        reg_wr  = 1'b1;
        next    = Fetch;
      end

      Exec_Store_Write: begin
        rd_read_en = 1'b1;
        reg_sel    = 1'b1; // DMEM[MAR] <= R[rd]
        we_dram    = 1'b1;
        next       = Fetch;
      end

      // Resolve BEQ, train perceptron, and check for misprediction
      Exec_Branch: begin
        bp_upd_en = 1'b1;
        if (pred_latched_in != r0_is_zero_in)
          next = Branch_Recover; // 1-cycle misprediction penalty
        else
          next = Fetch;          // Correct prediction: PC already valid
      end

      // Misprediction recovery: restore PC+1 or load target R[rd]
      Branch_Recover: begin
        ldr_pc = 1'b1;
        if (r0_is_zero_in) begin
          // Predicted NT, actually Taken -> load R[rd]
          rd_read_en = 1'b1;
          reg_sel    = 1'b1;
          pc_restore = 1'b0;
        end else begin
          // Predicted Taken, actually NT -> restore fallthrough PC+1
          pc_restore = 1'b1;
        end
        next = Fetch;
      end

      default: next = Fetch;

    endcase
  end

endmodule