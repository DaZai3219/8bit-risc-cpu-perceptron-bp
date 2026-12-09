`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 14.11.2025 02:57:28
// Design Name: 
// Module Name: Ram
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


module Ram(
  input  logic [7:0] din,
  input  logic [4:0] addr,
  input  logic       clk,
  input  logic       rst,
  input  logic       we,
  input  logic       re,
  output logic [7:0] dout
);
  logic [7:0] mem [0:31];
  
   initial begin
    for (int i = 0; i < 32; i = i + 1) begin
      mem[i] = 8'h00;
    end
  end 

  always_ff @(posedge clk) begin
      if (we && !re) begin
      mem[addr] <= din;
      dout <= mem[addr];  
    end else if (re && !we) begin
      dout <= mem[addr];
    end
  end
endmodule
