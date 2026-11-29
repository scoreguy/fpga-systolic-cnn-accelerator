module live_top;
 integration tb();
 integer macs=0,cycles=0,fd;
 wire e0=tb.dut.rows[0].cols[0].pe.enable;
 wire e1=tb.dut.rows[0].cols[1].pe.enable;
 wire e2=tb.dut.rows[1].cols[0].pe.enable;
 wire e3=tb.dut.rows[1].cols[1].pe.enable;
 wire signed [7:0] weight=tb.dut.rows[0].cols[0].pe.weight;
 wire signed [8:0] activation=tb.dut.rows[0].cols[0].pe.activation;
 wire signed [16:0] product=tb.dut.rows[0].cols[0].pe.product;
 wire signed [31:0] sum=tb.dut.rows[0].cols[0].pe.sum;
 initial fd=$fopen("progress.csv","w");
 always @(posedge tb.clk) if(!tb.rst) begin
    cycles=cycles+1; macs=macs+e0+e1+e2+e3;
    if(cycles%1024==0 || cycles==147728) begin
      $fdisplay(fd,"%0d,%0d,%0d,%0d,%0d",cycles,macs,activation,weight,product);
      $fflush(fd);
    end
 end
endmodule
