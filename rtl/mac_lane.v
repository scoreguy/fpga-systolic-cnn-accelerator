module mac_lane(input clk, input enable, input first,
                input [7:0] activation_offset, input signed [7:0] weight,
                input signed [31:0] bias, output reg signed [31:0] sum);
    wire signed [8:0] activation = {1'b0, activation_offset};
    wire signed [16:0] product = activation * weight;
    always @(posedge clk)
        if (enable)
            sum <= (first ? bias : sum) + product;
endmodule
