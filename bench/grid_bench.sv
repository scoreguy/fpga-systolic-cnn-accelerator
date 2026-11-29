module grid_bench #(parameter PERIOD=8);
    reg clk=0; always #5 clk=~clk;
    reg [7:0] x[0:18431],w[0:127],expected[0:36863],shift[0:15];
    reg [31:0] bias[0:15],mult[0:15];
    reg [7:0] left[0:1],top_weight[0:1],east[0:1],south[0:1];
    integer tick=-1;
    integer checked[0:3];
    genvar r,c;
    for(r=0;r<2;r=r+1) begin: row
        always @(posedge clk) east[r]<=left[r];
        for(c=0;c<2;c=c+1) begin: col
            if(r==0) always @(posedge clk) south[c]<=top_weight[c];
            integer t,k,tile,pixel,channel;
            wire signed [31:0] sum;
            wire signed [7:0] result;
            always @* begin
                t=tick-r-c;
                tile=t<0 ? 0 : t/PERIOD;
                k=t<0 ? -1 : t%PERIOD;
                pixel=2*(tile/8)+r;
                channel=2*(tile%8)+c;
            end
            mac_lane lane(clk,t>=0 && tile<9216 && k<8,k==0,
                c==0 ? left[r] : east[r],r==0 ? top_weight[c] : south[c],bias[channel],sum);
            requant quant(sum,mult[channel],shift[channel][4:0],result);
            initial checked[2*r+c]=0;
            always @(negedge clk) if(t>=0 && tile<9216 && k==7) begin
                if(result!==expected[pixel*16+channel]) $fatal(1,"Mismatch pixel %d channel %d",pixel,channel);
                checked[2*r+c]=checked[2*r+c]+1;
            end
        end
    end
    integer i,u,tile_id,offset;
    initial begin
        $readmemh("x.hex",x); $readmemh("w.hex",w); $readmemh("output.hex",expected);
        $readmemh("mult.hex",mult); $readmemh("shift.hex",shift); $readmemh("b.hex",bias);
        for(tick=0;tick<(9216-1)*PERIOD+10;tick=tick+1) begin
            for(i=0;i<2;i=i+1) begin
                u=tick-i; tile_id=u/PERIOD; offset=u%PERIOD;
                left[i]=0; top_weight[i]=0;
                if(u>=0 && tile_id<9216 && offset<8) begin
                    left[i]=x[(2*(tile_id/8)+i)*8+offset]^8'h80;
                    top_weight[i]=w[(2*(tile_id%8)+i)*8+offset];
                end
            end
            @(negedge clk); #1;
        end
        for(i=0;i<4;i=i+1) if(checked[i]!=9216) $fatal;
        $display("PASS period=%d outputs=36864 cycles=%d",PERIOD,tick);
        $finish;
    end
endmodule
module grid_stream; grid_bench #(8) test(); endmodule
module grid_drain; grid_bench #(10) test(); endmodule

