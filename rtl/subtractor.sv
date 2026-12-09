`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 06.10.2025 22:38:35
// Design Name: 
// Module Name: subtractor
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


module sub1bit(input bit A,B,Bin, 
output bit Dif,Bout);

always_comb begin
Dif= A^B^Bin;
Bout=(~A&B)|(B&Bin)|(~A&Bin);
end

endmodule

module subtractor(input bit [7:0]A,B,
output bit [7:0]Dif,
output bit Bout);

bit C[6:0];

sub1bit FS1(A[0],B[0],0,Dif[0],C[0]);
sub1bit FS2(A[1],B[1],C[0],Dif[1],C[1]);
sub1bit FS3(A[2],B[2],C[1],Dif[2],C[2]);
sub1bit FS4(A[3],B[3],C[2],Dif[3],C[3]);
sub1bit FS5(A[4],B[4],C[3],Dif[4],C[4]);
sub1bit FS6(A[5],B[5],C[4],Dif[5],C[5]);
sub1bit FS7(A[6],B[6],C[5],Dif[6],C[6]);
sub1bit FS8(A[7],B[7],C[6],Dif[7],Bout);

endmodule
