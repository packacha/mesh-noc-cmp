// ID stage decoder (combinational)
// fields (big endian): op [0:5], rD [6:10], rA [11:15], rB [16:20],
// PPP [21:23], WW [24:25], func [26:31], imm [16:31] for ld/st/branch
// regfile read + branch decision are done in cardinal_cpu / hazard_unit
module ID_stage(
    input [0:31]    inst,

    //instruction mode select
    output          NOOP,
    output reg [0:17]   function_1hot,

    output [0:4]    rD,
    //Rtype instruction partitioning
    output [0:4]    rd_rf_port0,
    output [0:4]    rd_rf_port1,
    output          regwr_en,
    output [0:1]    WW_Rtype,
    output reg [0:7]    byte_en,
    
    //Mtype instruction partitioning
    output [0:15]   immediate_address,
    output          is_load,
    output          is_store,
    output          wb_sel,
    output          is_bez,
    output          is_bnez
);
// encodings (were in cpu_defs.vh; copied here so design/ needs no include)
localparam [0:5] OP_RTYPE = 6'b101010;  // all ALU / SFU ops
localparam [0:5] OP_VLD   = 6'b100000;  // load
localparam [0:5] OP_VSD   = 6'b100001;  // store
localparam [0:5] OP_VBEZ  = 6'b100010;  // branch if (rD) == 0
localparam [0:5] OP_VBNEZ = 6'b100011;  // branch if (rD) != 0
localparam [0:5] OP_VNOP  = 6'b111100;  // no-op
localparam [0:31] INST_VNOP = 32'hF000_0000;
localparam [0:5] FN_VAND   = 6'b000001;
localparam [0:5] FN_VOR    = 6'b000010;
localparam [0:5] FN_VXOR   = 6'b000011;
localparam [0:5] FN_VNOT   = 6'b000100;
localparam [0:5] FN_VMOV   = 6'b000101;
localparam [0:5] FN_VADD   = 6'b000110;
localparam [0:5] FN_VSUB   = 6'b000111;
localparam [0:5] FN_VMULEU = 6'b001000;
localparam [0:5] FN_VMULOU = 6'b001001;
localparam [0:5] FN_VSLL   = 6'b001010;
localparam [0:5] FN_VSRL   = 6'b001011;
localparam [0:5] FN_VSRA   = 6'b001100;
localparam [0:5] FN_VRTTH  = 6'b001101;
localparam [0:5] FN_VDIV   = 6'b001110;
localparam [0:5] FN_VMOD   = 6'b001111;
localparam [0:5] FN_VSQEU  = 6'b010000;
localparam [0:5] FN_VSQOU  = 6'b010001;
localparam [0:5] FN_VSQRT  = 6'b010010;
localparam FN_COUNT = 18;
localparam F_AND   = 0;
localparam F_OR    = 1;
localparam F_XOR   = 2;
localparam F_NOT   = 3;
localparam F_MOV   = 4;
localparam F_ADD   = 5;
localparam F_SUB   = 6;
localparam F_MULEU = 7;
localparam F_MULOU = 8;
localparam F_SLL   = 9;
localparam F_SRL   = 10;
localparam F_SRA   = 11;
localparam F_RTTH  = 12;
localparam F_DIV   = 13;
localparam F_MOD   = 14;
localparam F_SQEU  = 15;
localparam F_SQOU  = 16;
localparam F_SQRT  = 17;
localparam [0:1] WW_B = 2'b00;  //  8-bit lanes (8 lanes)
localparam [0:1] WW_H = 2'b01;  // 16-bit lanes (4 lanes)
localparam [0:1] WW_W = 2'b10;  // 32-bit lanes (2 lanes)
localparam [0:1] WW_D = 2'b11;  // 64-bit       (1 lane)
localparam WB_ALU = 1'b0;  // ALU / SFU result
localparam WB_MEM = 1'b1;  // data memory read data
//NOTE: BEZ and BNEZ are considered Mtype here because of format of instruction, not actual function

wire [0:5] top6 = inst[0:5];
assign rD = inst[6:10];
wire [0:4] rB = inst[16:20];

// port0 = rA, port1 = rB for R-type, rD for store / branch
// (store data and branch compare value both come from port1)
assign rd_rf_port0 = inst[11:15];
assign immediate_address = inst[16:31];

assign NOOP = (top6 == OP_VNOP);
wire Rtype = (top6 == OP_RTYPE);
assign rd_rf_port1 = Rtype ? rB : rD;
// write rD only for a legal R-type (one-hot not 0) or a load
assign WW_Rtype = inst[24:25];
assign regwr_en = (Rtype & |function_1hot) | is_load;
assign is_load = (top6 == OP_VLD);
assign wb_sel  = (top6 == OP_VLD) ? WB_MEM : WB_ALU;
assign is_store = (top6 == OP_VSD);
assign is_bez = (top6 == OP_VBEZ);
assign is_bnez = (top6 == OP_VBNEZ);

wire [0:2] PPP = inst[21:23];

// func -> one-hot for EX, PPP -> byte write enables (byte 0 = MSB)
// undefined func gives one-hot 0 -> acts like nop
// (load byte_en is not used, WB_stage forces FF for loads)
wire [0:5] Function_Rtype = inst[26:31];
always @(*) begin
    function_1hot = {FN_COUNT{1'b0}};
    byte_en = 8'h00;
    if (Rtype) begin
        case (Function_Rtype)
            FN_VAND:    function_1hot[F_AND] = 1'b1;
            FN_VOR:     function_1hot[F_OR] = 1'b1;
            FN_VXOR:    function_1hot[F_XOR] = 1'b1;
            FN_VNOT:    function_1hot[F_NOT] = 1'b1;
            FN_VMOV:    function_1hot[F_MOV] = 1'b1;
            FN_VADD:    function_1hot[F_ADD] = 1'b1;
            FN_VSUB:    function_1hot[F_SUB] = 1'b1;
            FN_VMULEU:  function_1hot[F_MULEU] = 1'b1;
            FN_VMULOU:  function_1hot[F_MULOU] = 1'b1;
            FN_VSLL:    function_1hot[F_SLL] = 1'b1;
            FN_VSRL:    function_1hot[F_SRL] = 1'b1;
            FN_VSRA:    function_1hot[F_SRA] = 1'b1;
            FN_VRTTH:   function_1hot[F_RTTH] = 1'b1;
            FN_VDIV:    function_1hot[F_DIV] = 1'b1;
            FN_VMOD:    function_1hot[F_MOD] = 1'b1;
            FN_VSQEU:   function_1hot[F_SQEU] = 1'b1;
            FN_VSQOU:   function_1hot[F_SQOU] = 1'b1;
            FN_VSQRT:   function_1hot[F_SQRT] = 1'b1;
            default:    function_1hot = {FN_COUNT{1'b0}};
        endcase
        case (PPP)
        3'b000:  byte_en = 8'b1111_1111;
        3'b001:  byte_en = 8'b1111_0000;
        3'b010:  byte_en = 8'b0000_1111;
        3'b011:  byte_en = 8'b1010_1010;
        3'b100:  byte_en = 8'b0101_0101;
        default: byte_en = 8'b0000_0000;
        endcase
        // illegal -> NOP: reserved PPP, or MUL/SQ with WW=11
        if ((PPP > 3'b100) ||
            ((WW_Rtype == WW_D) && (function_1hot[F_MULEU] || function_1hot[F_MULOU] ||
                                    function_1hot[F_SQEU]  || function_1hot[F_SQOU])))
            function_1hot = {FN_COUNT{1'b0}};
    end
end
endmodule