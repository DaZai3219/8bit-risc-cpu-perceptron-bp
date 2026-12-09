`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 06.10.2025 23:29:15
// Design Name: 
// Module Name: MAR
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

module MAR(
    input  logic [4:0] Din,
    input  logic       clk,
    input  logic       rst,
    input  logic       wr_en,
    input  logic       rd_en,
    output logic [4:0] stored_data,
    inout  logic [4:0] Dout          // <-- Fixed width and type
);

    // Instantiate the generic Register module with WIDTH = 5
    Register #(.WIDTH(5)) u_reg (
        .clk(clk),
        .rst(rst),
        .Din(Din),
        .wr_en(wr_en),
        .rd_en(rd_en),
        .stored_data(stored_data),
        .Dout(Dout)
    );

endmodule
