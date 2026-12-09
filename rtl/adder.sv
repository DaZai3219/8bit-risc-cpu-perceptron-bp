module adder1bit(input bit A,B,Cin, 
output bit Sum,Cout);

always_comb begin
Sum= A^B^Cin;
Cout=(A&B)|(B&Cin)|(A&Cin);
end

endmodule

module adder(input bit [7:0]A,B,
output bit [7:0]Sum,
output bit Cout);

bit C[6:0];

adder1bit FA1(A[0],B[0],0,Sum[0],C[0]);
adder1bit FA2(A[1],B[1],C[0],Sum[1],C[1]);
adder1bit FA3(A[2],B[2],C[1],Sum[2],C[2]);
adder1bit FA4(A[3],B[3],C[2],Sum[3],C[3]);
adder1bit FA5(A[4],B[4],C[3],Sum[4],C[4]);
adder1bit FA6(A[5],B[5],C[4],Sum[5],C[5]);
adder1bit FA7(A[6],B[6],C[5],Sum[6],C[6]);
adder1bit FA8(A[7],B[7],C[6],Sum[7],Cout);

endmodule