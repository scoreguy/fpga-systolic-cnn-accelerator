module pair_bench #(parameter ROW=0);
    reg clk=0; always #5 clk=~clk;
    reg [7:0] x[0:18431], w[0:127], expected[0:36863], shifts[0:15];
    reg [31:0] b[0:15], mult[0:15];
    integer p,c,k,cycles=0;
    reg [7:0] a,forwarded,w0,w1;
    reg en0,en1,first0,first1;
    always @(posedge clk) forwarded<=a;
    wire signed [31:0] s0,s1;
    wire signed [7:0] y0,y1;
    mac_lane lane0(clk,en0,first0,a,w0,b[c],s0);
    mac_lane lane1(clk,en1,first1,ROW ? forwarded : a,w1,b[c+1],s1);
    requant r0(s0,mult[c],shifts[c][4:0],y0);
    requant r1(s1,mult[c+1],shifts[c+1][4:0],y1);
    initial begin
        $readmemh("x.hex",x); $readmemh("w.hex",w); $readmemh("b.hex",b);
        $readmemh("mult.hex",mult); $readmemh("shift.hex",shifts); $readmemh("output.hex",expected);
        for(p=0;p<2304;p=p+1)
            for(c=0;c<16;c=c+2) begin
                for(k=0;k<8+ROW;k=k+1) begin
                    en0=k<8; en1=k>=ROW;
                    first0=k==0; first1=k==ROW;
                    a=en0 ? x[p*8+k]^8'h80 : 0;
                    w0=en0 ? w[c*8+k] : 0;
                    w1=en1 ? w[(c+1)*8+k-ROW] : 0;
                    @(negedge clk); cycles=cycles+1;
                end
                if(y0!==expected[p*16+c] || y1!==expected[p*16+c+1]) $fatal;
            end
        $display("PASS ROW=%d cycles=%d",ROW,cycles);
        $finish;
    end
endmodule
