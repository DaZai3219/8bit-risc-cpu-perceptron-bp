`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12.11.2025 14:35:59
// Design Name: 
// Module Name: pc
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
module pc(
  input logic [7:0]pc_in,
  input logic count_en,
  input logic ldr_pc,
  input logic rst,
  input logic clk,
  output logic [7:0]pc_out);
    
    
    always_ff @(posedge clk) begin
    
    if(rst) pc_out<=8'b0000_0000;
    else if(ldr_pc) pc_out <= pc_in;
    else if(count_en) pc_out<= pc_out+1;
    end
    

endmodule
