module ws_cell(input clk,load,input signed [7:0] new_weight,
 input [7:0] activation,input signed [31:0] incoming,
 output reg [7:0] east,output reg signed [31:0] down);
 reg signed [7:0] weight;
 wire signed [8:0] positive_activation={1'b0,activation};
 always @(posedge clk) begin
   if(load) weight<=new_weight;
   east<=activation;
   down<=incoming+positive_activation*weight;
 end
endmodule

module ws_test;
 localparam PIXELS=32;
 reg clk=0,load;
 always #5 clk=~clk;
 reg [7:0] x[0:18431],w[0:127],expected[0:36863],shift[0:15];
 reg [31:0] bias[0:15],mult[0:15];
 reg signed [31:0] partial[0:PIXELS-1][0:1],seed[0:1];
 reg [7:0] a[0:1],next_weight[0:3];
 wire [7:0] east[0:3];
 wire signed [31:0] down[0:3];
 wire signed [7:0] result[0:1];
 integer base,ch,k,t,j,p,cycles=0,weights=0,reads=0,writes=0,checked=0;
 genvar r,c;
 for(r=0;r<2;r=r+1) for(c=0;c<2;c=c+1) begin: cells
   ws_cell pe(clk,load,next_weight[2*r+c],c==0?a[r]:east[2*r],
              r==0?seed[c]:down[c],east[2*r+c],down[2*r+c]);
 end
 for(c=0;c<2;c=c+1) requant q(down[2+c],mult[ch+c],shift[ch+c][4:0],result[c]);
 initial begin
   $readmemh("x.hex",x); $readmemh("w.hex",w); $readmemh("output.hex",expected);
   $readmemh("mult.hex",mult); $readmemh("shift.hex",shift); $readmemh("b.hex",bias);
   for(base=0;base<2304;base=base+PIXELS)
    for(ch=0;ch<16;ch=ch+2)
     for(k=0;k<8;k=k+2) begin
      for(j=0;j<4;j=j+1) next_weight[j]=w[(ch+j%2)*8+k+j/2];
      load=1; @(negedge clk); cycles=cycles+1; weights=weights+4; load=0;
      for(t=0;t<PIXELS+2;t=t+1) begin
       for(j=0;j<2;j=j+1) begin
        p=t-j;
        a[j]=0; seed[j]=0;
        if(p>=0 && p<PIXELS) begin
         a[j]=x[(base+p)*8+k+j]^8'h80;
         if(k==0) seed[j]=bias[ch+j];
         else begin seed[j]=partial[p][j]; reads=reads+1; end
        end
       end
       @(negedge clk); cycles=cycles+1;
       for(j=0;j<2;j=j+1) begin
        p=t-1-j;
        if(p>=0 && p<PIXELS) begin
         if(k==6) begin
          if(result[j]!==expected[(base+p)*16+ch+j]) $fatal(1,"mismatch %d %d",base+p,ch+j);
          checked=checked+1;
         end else begin partial[p][j]=down[2+j]; writes=writes+1; end
        end
       end
      end
     end
   if(checked!=36864) $fatal;
   $display("PASS cycles=%d outputs=%d weight_bytes=%d partial_reads=%d partial_writes=%d",cycles,checked,weights,reads,writes);
   $finish;
 end
endmodule
