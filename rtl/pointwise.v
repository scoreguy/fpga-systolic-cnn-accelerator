module pointwise(input clk,reset,input in_valid,input [7:0] in_data,output in_ready,
                 output out_valid,output [7:0] out_data,input out_ready);
    // Configuration stream: 128 weights, then 16 records of bias, multiplier,
    // and shift (little endian, 9 bytes per record). Next: two 8-channel pixels.
    localparam CONFIG=0, PARAM=1, INPUTS=2, COMPUTE=3, OUTPUTS=4;
    reg [2:0] state;
    reg [6:0] addr;
    reg [3:0] channel,field,step;
    reg [1:0] slot;
    reg [7:0] weights[0:127], pixels[0:15];
    reg [31:0] bias[0:15],mult[0:15];
    reg [4:0] shifts[0:15];
    reg [7:0] east[0:1],south[0:1];
    wire signed [31:0] sums[0:3];
    assign in_ready=state==CONFIG || state==PARAM || state==INPUTS;
    assign out_valid=state==OUTPUTS;
    wire [3:0] out_channel=channel+slot[0];
    requant output_scaler(sums[slot],mult[out_channel],shifts[out_channel],out_data);
    genvar r,c;
    for(r=0;r<2;r=r+1) begin: rows
        wire [2:0] ai=step-r;
        wire [7:0] left=pixels[r*8+ai]^8'h80;
        always @(posedge clk) east[r]<=left;
        for(c=0;c<2;c=c+1) begin: cols
            wire [2:0] wi=step-c;
            wire [7:0] top=weights[(channel+c)*8+wi];
            if(r==0) always @(posedge clk) south[c]<=top;
            mac_lane pe(clk,state==COMPUTE && step>=r+c && step<8+r+c,
                step==r+c,c==0?left:east[r],r==0?top:south[c],
                bias[channel+c],sums[2*r+c]);
        end
    end
    always @(posedge clk) begin
        if(reset) begin state<=CONFIG; addr<=0; channel<=0; field<=0; step<=0; slot<=0; end
        else case(state)
          CONFIG: if(in_valid) begin
              weights[addr]<=in_data; addr<=addr+1'b1;
              if(addr==127) state<=PARAM;
          end
          PARAM: if(in_valid) begin
              if(field<4) bias[channel][field[1:0]*8+:8]<=in_data;
              else if(field<8) mult[channel][field[1:0]*8+:8]<=in_data;
              else shifts[channel]<=in_data[4:0];
              if(field==8) begin
                  field<=0; channel<=channel+1'b1;
                  if(channel==15) state<=INPUTS;
              end else field<=field+1'b1;
          end
          INPUTS: if(in_valid) begin
              pixels[addr[3:0]]<=in_data;
              if(addr==15) begin addr<=0; step<=0; state<=COMPUTE; end
              else addr<=addr+1'b1;
          end
          COMPUTE: if(step==9) begin step<=0; slot<=0; state<=OUTPUTS; end
                   else step<=step+1'b1;
          OUTPUTS: if(out_ready) begin
              slot<=slot+1'b1;
              if(slot==3) begin channel<=channel+2;
                  state<=channel==14?INPUTS:COMPUTE;
              end
          end
        endcase
    end
endmodule
