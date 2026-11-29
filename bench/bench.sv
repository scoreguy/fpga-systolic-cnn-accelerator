module bench;
    reg clk=0, first, enable;
    always #5 clk=~clk;
    reg [7:0] x[0:18431], w[0:127], activation, weight;
    reg [31:0] b[0:15], gold[0:36863], bias;
    wire signed [31:0] sum;
    mac_lane dut(clk,enable,first,activation,weight,bias,sum);
    reg [31:0] mult[0:15];
    reg [7:0] shift[0:15], expected[0:36863];
    integer p,c,k,cycles=0;
    wire signed [7:0] result;
    requant rq(sum,mult[c],shift[c][4:0],result);
    initial begin
        $readmemh("x.hex",x); $readmemh("w.hex",w);
        $readmemh("b.hex",b); $readmemh("gold.hex",gold);
        $readmemh("mult.hex",mult); $readmemh("shift.hex",shift); $readmemh("output.hex",expected); enable=1;
        for(p=0;p<2304;p=p+1)
            for(c=0;c<16;c=c+1) begin
                for(k=0;k<8;k=k+1) begin
                    activation=x[p*8+k]^8'h80;
                    weight=w[c*8+k]; bias=b[c]; first=(k==0);
                    @(negedge clk); cycles=cycles+1;
                end
                if(result!==expected[p*16+c]) $fatal(1,"requant mismatch %d %d: %d vs %d",p,c,result,$signed(expected[p*16+c])); if(sum!==gold[p*16+c]) $fatal(1,"Mismatch pixel %d channel %d",p,c);
            end
        $display("PASS 36864 accumulators; %d active MAC cycles",cycles);
        $finish;
    end
endmodule

