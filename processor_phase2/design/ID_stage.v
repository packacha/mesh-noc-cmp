module ID_stage(
    input   [0:31]  inst,

);

wire [0:5] top6 = inst[0:5];
wire [0:4] rD = inst[6:10];

//Rtype instruction partitioning
wire [0:4] rA_Rtype = inst[11:15];
wire [0:4] rB_Rtype = inst[16:20];
wire [0:1] WW_Rtype = inst[24:25];
wire [0:5] Function_Rtype = inst[26:31];

//Mtype instruction partitioning
wire [0:15] address_Mtype = inst[16:31];

wire NOOP = (top6 == 6'b111100) ? 1:0;
wire Rtype = (top6 == 6'b101010) ? 1:0;
wire Mtype = (!NOOP && !Rtype) ? 1:0;

always @(*) begin
    
end
endmodule