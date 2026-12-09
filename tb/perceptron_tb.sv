module perceptron_tb;

    logic clk = 0;
    logic rst = 0;

    logic signed [1:0] taken;      
    logic signed [1:0] sel;       
    logic signed [3:0]y;
    logic signed [1:0]pred;

    perceptron DUT (
        .clk(clk),
        .rst(rst),
        .taken(taken),
        .sel(sel),
        .y(y),
        .pred(pred)
    );

    always #5 clk = ~clk;

    initial begin
        
        rst = 1;
        taken = 0;
        sel = 0;
        #20;
        rst = 0;

        sel = 0;
        taken = 1;
      $display("-----------------------------------------------------------------");
      $display("Time | Taken | Pred | y | Weights (w0 w1 w2 w3 w4)");
      $display("-----------------------------------------------------------------");
        @(posedge clk);
$display("$time | %0d | %0d | %0d | %0d %0d %0d %0d %0d", taken, DUT.pred, DUT.y, DUT.w[0][0], DUT.w[0][1], DUT.w[0][2], DUT.w[0][3], DUT.w[0][4]);
        @(posedge clk);
        taken = 1;
$display("%0t | %0d | %0d | %0d | %0d %0d %0d %0d %0d",$time, taken, DUT.pred, DUT.y, DUT.w[0][0], DUT.w[0][1], DUT.w[0][2], DUT.w[0][3], DUT.w[0][4]);

        @(posedge clk);
        taken = -1;
$display("%0t | %0d | %0d | %0d | %0d %0d %0d %0d %0d",$time, taken, DUT.pred, DUT.y, DUT.w[0][0], DUT.w[0][1], DUT.w[0][2], DUT.w[0][3], DUT.w[0][4]);
        @(posedge clk);
        taken = 1;
$display("%0t | %0d | %0d | %0d | %0d %0d %0d %0d %0d",$time, taken, DUT.pred, DUT.y, DUT.w[0][0], DUT.w[0][1], DUT.w[0][2], DUT.w[0][3], DUT.w[0][4]);
        @(posedge clk);
        taken = -1;
$display("%0t | %0d | %0d | %0d | %0d %0d %0d %0d %0d",$time, taken, DUT.pred, DUT.y, DUT.w[0][0], DUT.w[0][1], DUT.w[0][2], DUT.w[0][3], DUT.w[0][4]);
        @(posedge clk);
        taken = -1;
$display("%0t | %0d | %0d | %0d | %0d %0d %0d %0d %0d",$time, taken, DUT.pred, DUT.y, DUT.w[0][0], DUT.w[0][1], DUT.w[0][2], DUT.w[0][3], DUT.w[0][4]);
        @(posedge clk);
        taken = 1;
$display("%0t | %0d | %0d | %0d | %0d %0d %0d %0d %0d",$time, taken, DUT.pred, DUT.y, DUT.w[0][0], DUT.w[0][1], DUT.w[0][2], DUT.w[0][3], DUT.w[0][4]);
        @(posedge clk);     
        taken = 1;
$display("%0t | %0d | %0d | %0d | %0d %0d %0d %0d %0d",$time, taken, DUT.pred, DUT.y, DUT.w[0][0], DUT.w[0][1], DUT.w[0][2], DUT.w[0][3], DUT.w[0][4]);
        
         $finish;
    end

endmodule
