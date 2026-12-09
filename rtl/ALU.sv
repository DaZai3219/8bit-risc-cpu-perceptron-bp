`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 28.09.2025 14:28:58
// Design Name: 
// Module Name: ALU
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


module ALU( input bit [7:0]A,[7:0]B, 
input bit [1:0]S,
input bit OE,
input bit rst,
output logic [7:0]result,
output logic Cout);

bit [7:0]Sum;
bit [7:0]Dif;
adder FA (.A(A),.B(B),.Sum(Sum),.Cout(Cout));
subtractor FS (.A(A),.B(B),.Dif(Dif),.Bout(Cout));

    always_comb begin
    if (rst) begin
     result =0;
     Cout=0;
    end
         
    else if(OE) begin
        case(S)
            3'b00: result = Sum;
            3'b01: result= Dif;
            3'b10: result= A&B;
            3'b11: result = A|B;
        endcase
     end
   end

endmodule

 