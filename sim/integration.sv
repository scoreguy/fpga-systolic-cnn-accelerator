module integration;
 reg clk=0,rst=1,iv=0,ordy=0; reg [7:0] din;
 wire ir,ov; wire [7:0] dout;
 always #5 clk=~clk;
 pointwise dut(clk,rst,iv,din,ir,ov,dout,ordy);
 reg [7:0] xs[0:18431],ws[0:127],ys[0:36863],sh[0:15];
 reg [31:0] bs[0:15],ms[0:15];
 integer sent=0,received=0,cycle=0,idx,ch,f,base,slot;
 integer spacing=1; reg [7:0] actual[0:36863];
 initial begin
   if ($test$plusargs("SLOW")) spacing=8;
   $readmemh("x.hex",xs); $readmemh("w.hex",ws); $readmemh("output.hex",ys);
   $readmemh("mult.hex",ms); $readmemh("shift.hex",sh); $readmemh("b.hex",bs);
   @(negedge clk); rst=0;
   while(received<36864) begin
     iv=sent<18704 && cycle%spacing==0; ordy=cycle%spacing==0;
     if(sent<128) din=ws[sent];
     else if(sent<272) begin
        idx=sent-128; ch=idx/9; f=idx%9;
        if(f<4) din=bs[ch]>>(8*f);
        else if(f<8) din=ms[ch]>>(8*(f-4));
        else din=sh[ch];
     end else if(sent<18704) din=xs[sent-272];
     @(posedge clk);
     if(iv && ir) sent=sent+1;
     if(ov && ordy) begin
       base=received/32; slot=received%4;
       idx=(base*2+slot/2)*16+(received%32)/4*2+slot%2;
       if(dout!==ys[idx]) $fatal(1,"Mismatch output %d",idx);
       actual[idx]=dout; received=received+1;
     end
     cycle=cycle+1;
     if(cycle>3000000) $fatal;
     @(negedge clk);
   end
   $writememh("actual.hex",actual); $display("PASS spacing=%d cycles=%d bytes_in=%d bytes_out=%d",spacing,cycle,sent,received);
   $finish;
 end
endmodule


