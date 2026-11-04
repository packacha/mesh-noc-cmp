// ============================================================================
// cpu_defs.vh -- shared encodings for the Cardinal processor (EE577B)
//
// Usage: include INSIDE each module body (localparams are module-scoped):
//     module ID_stage (...);
//         `include "cpu_defs.vh"
//         ...
// No include guard on purpose: every module needs its own copy.
// Bit numbering follows the ISA manual (big-endian, bit 0 = MSB).
// ============================================================================

// ---------------------------------------------------------------------------
// Instruction field positions (inst declared [0:31])
//   opcode = inst[0:5]    rD = inst[6:10]    rA  = inst[11:15]
//   rB     = inst[16:20]  WW = inst[24:25]   func = inst[26:31]
//   imm    = inst[16:31]  (load / store / branch)
// ---------------------------------------------------------------------------

// ---------------------------------------------------------------------------
// Opcodes (inst[0:5])
// ---------------------------------------------------------------------------
localparam [0:5] OP_RTYPE = 6'b101010;  // all ALU / SFU ops
localparam [0:5] OP_VLD   = 6'b100000;  // load
localparam [0:5] OP_VSD   = 6'b100001;  // store
localparam [0:5] OP_VBEZ  = 6'b100010;  // branch if (rD) == 0
localparam [0:5] OP_VBNEZ = 6'b100011;  // branch if (rD) != 0
localparam [0:5] OP_VNOP  = 6'b111100;  // no-op

// Full VNOP instruction word (used for reset / flush / bubbles)
localparam [0:31] INST_VNOP = 32'hF000_0000;

// ---------------------------------------------------------------------------
// R-type function codes (inst[26:31])
// ---------------------------------------------------------------------------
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

// ---------------------------------------------------------------------------
// One-hot R-type function vector: declare as  reg [0:FN_COUNT-1] function_1hot;
// Set with:   function_1hot[F_ADD] = 1'b1;
// Test with:  if (function_1hot[F_ADD]) ...
// ---------------------------------------------------------------------------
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

// ---------------------------------------------------------------------------
// One-hot M-type function vector:
// ---------------------------------------------------------------------------
localparam F_LD   = 1;
localparam F_SD   = 2;
localparam F_BEZ  = 3;
localparam F_BNEZ = 4;

// ---------------------------------------------------------------------------
// WW operand-width encodings (inst[24:25])
// ---------------------------------------------------------------------------
localparam [0:1] WW_B = 2'b00;  //  8-bit lanes (8 lanes)
localparam [0:1] WW_H = 2'b01;  // 16-bit lanes (4 lanes)
localparam [0:1] WW_W = 2'b10;  // 32-bit lanes (2 lanes)
localparam [0:1] WW_D = 2'b11;  // 64-bit       (1 lane)

// ---------------------------------------------------------------------------
// Writeback source select
// ---------------------------------------------------------------------------
localparam WB_ALU = 1'b0;  // ALU / SFU result
localparam WB_MEM = 1'b1;  // data memory read data