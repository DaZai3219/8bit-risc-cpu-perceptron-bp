`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 28.09.2025 13:56:43
// Design Name: 
// Module Name: memorycell_8bit
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////
module Register #(
    parameter WIDTH = 8
)(
    input  logic             clk,
    input  logic             rst,
    input  logic [WIDTH-1:0] Din,
    input  logic             wr_en,
    input  logic             rd_en,
    output logic [WIDTH-1:0] stored_data,
    inout  logic [WIDTH-1:0] Dout
);

    logic [WIDTH-1:0] q_reg; 
    
    assign stored_data = q_reg;
    assign Dout = (rd_en) ? q_reg : 'z;

    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
            q_reg <= '0;
        end else if (wr_en) begin
            q_reg <= Din;
        end
    end

endmodule

