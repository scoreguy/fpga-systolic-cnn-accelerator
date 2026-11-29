module trace_tile;
 integration tb();
 integer cycle=0;
 always @(posedge tb.clk) if (!tb.rst) begin
   if(cycle>=286 && cycle<310)
     $display("%0d,%0d,%0d,%0d,%0d,%0d",cycle,tb.dut.rows[0].cols[0].pe.enable,tb.dut.rows[0].cols[0].pe.activation,tb.dut.rows[0].cols[0].pe.weight,tb.dut.rows[0].cols[0].pe.product,tb.dut.rows[0].cols[0].pe.sum);
   cycle=cycle+1;
 end
endmodule
