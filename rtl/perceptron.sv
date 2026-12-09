`timescale 1ns/1ps

module perceptron #(
    parameter logic signed [7:0] THETA = 8'sd6
)(
    input  logic              clk,
    input  logic              rst,
    input  logic              upd_en,     // 1-cycle pulse when BEQ resolves
    input  logic signed [1:0] taken,      // +1 (2'sd1) = Taken, -1 (-2'sd1) = Not Taken
    input  logic [1:0]        sel,        // Branch PC[1:0]

    output logic signed [7:0] y,          // Widened to prevent overflow (-80..+75)
    output logic signed [1:0] pred,       // +1 = Taken, -1 = Not Taken
    output logic              pred_taken  // 1 = Taken, 0 = Not Taken
);

    logic signed [4:0] w [0:3][0:4];      // 4 perceptrons x 5 weights (-16..+15)
    logic signed [1:0] x [0:3][0:3];      // 4 perceptrons x 4 history entries

    // Multiplier-free saturating weight update: wt <- clamp(wt + t * xi, -16, +15)
    function automatic logic signed [4:0] sat_update(
        input logic signed [4:0] wt,
        input logic signed [1:0] t,
        input logic signed [1:0] xi
    );
        logic signed [5:0] delta;
        logic signed [5:0] sum;

        if (xi == 2'sd0 || t == 2'sd0) delta =  6'sd0;
        else if (t == xi)              delta =  6'sd1;
        else                           delta = -6'sd1;

        sum = {wt[4], wt} + delta;
        if      (sum >  6'sd15) return  5'sd15;
        else if (sum < -6'sd16) return -5'sd16;
        else                    return  sum[4:0];
    endfunction

    // Combinational dot product (multiplier-free) so pred is valid in Decode
    always_comb begin : COMB_BLOCK
        y = {{3{w[sel][0][4]}}, w[sel][0]};

        for (int j = 0; j < 4; j++) begin
            if      (x[sel][j] ==  2'sd1) y = y + {{3{w[sel][j+1][4]}}, w[sel][j+1]};
            else if (x[sel][j] == -2'sd1) y = y - {{3{w[sel][j+1][4]}}, w[sel][j+1]};
        end

        pred_taken = (y >= 8'sd0);
        pred       = pred_taken ? 2'sd1 : -2'sd1;
    end

    logic signed [7:0] abs_y;
    assign abs_y = (y < 8'sd0) ? -y : y;

    // Sequential weight & history update gated strictly by upd_en
    always_ff @(posedge clk or posedge rst) begin : FF_BLOCK
        if (rst) begin
            for (int a = 0; a < 4; a++) begin
                for (int b = 0; b < 5; b++)
                    w[a][b] <= 5'sd0;
                for (int b = 0; b < 4; b++)
                    x[a][b] <= 2'sd0;
            end
        end else if (upd_en) begin
            // Train on misprediction or low confidence (|y| <= THETA)
            if ((taken != pred) || (abs_y <= THETA)) begin
                w[sel][0] <= sat_update(w[sel][0], taken, 2'sd1); // Bias x0 = +1
                for (int j = 0; j < 4; j++)
                    w[sel][j+1] <= sat_update(w[sel][j+1], taken, x[sel][j]);
            end

            // Shift local history for selected perceptron
            x[sel][0] <= x[sel][1];
            x[sel][1] <= x[sel][2];
            x[sel][2] <= x[sel][3];
            x[sel][3] <= taken;
        end
    end

endmodule