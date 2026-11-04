module ID_stage(
    input [0:31]    inst,

    //instruction mode select
    output          NOOP,
    output          Rtype,
    output          Mtype,
    output reg [0:17]   function_1hot,

    output [0:4]    rD,
    //Rtype instruction partitioning
    output [0:4]    rA_Rtype,
    output [0:4]    rB_Rtype,
    output [0:1]    WW_Rtype,
    
    //Mtype instruction partitioning
    output [0:15]   address_Mtype
);
`include "cpu_defs.vh"

wire [0:5] top6 = inst[0:5];
assign rD = inst[6:10];


assign rA_Rtype = inst[11:15];
assign address_Mtype = inst[16:31];

assign NOOP = (top6 == OP_VNOP);
assign Rtype = (top6 == OP_RTYPE);
assign Mtype = (top6 == OP_VLD) || (top6 == OP_VSD) || (top6 == OP_VBEZ) || (top6 == OP_VBNEZ);
assign rB_Rtype = inst[16:20];
assign WW_Rtype = inst[24:25];

wire [0:5] Function_Rtype = inst[26:31];
always @(*) begin
    function_1hot = {FN_COUNT{1'b0}};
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

    end else if (Mtype) begin
        case (top6)
            OP_VLD:     function_1hot[F_LD] = 1'b1;
            OP_VSD:     function_1hot[F_SD] = 1'b1;
            OP_VBEZ:    function_1hot[F_BEZ] = 1'b1;
            OP_VBNEZ:   function_1hot[F_BNEZ] = 1'b1;
            default:    function_1hot = {FN_COUNT{1'b0}};
        endcase
    end
end
endmodule