module requant(input signed [31:0] acc, multiplier, input [4:0] shift,
               output reg signed [7:0] result);
    wire signed [63:0] product=acc*multiplier;
    wire signed [31:0] high=(product+64'sd1073741824) >>> 31;
    wire signed [31:0] mask=(32'sd1 << shift)-1;
    wire signed [31:0] rounded=(high >>> shift)+
        (((high & mask)>((mask >>> 1)+(high<0 ? 1 : 0))) ? 1 : 0);
    always @* begin
        if (rounded<0) result=-128;
        else if (rounded>255) result=127;
        else result=rounded-128;
    end
endmodule
