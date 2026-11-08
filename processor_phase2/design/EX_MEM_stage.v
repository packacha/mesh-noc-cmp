// EX-MEM stage: ALU/SFU for Rtype, and drives data memory for load/store
// all lanes computed for the WW width, PPP byte select is done at WB
// byte/bit 0 is the MSB, lane k of width W is x[k*W +: W]
module EX_MEM_stage(
    input [0:17]    function_1hot,
    input [0:1]     WW_Rtype,
    input  [0:4]   port0_address,
    input  [0:4]   port1_address,
    input [0:63]    port0_data,     // rA
    input [0:63]    port1_data,     // rB for Rtype, rD for store
    input [0:15]    immediate_address,
    input           is_load,
    input           is_store,

    input          wb_wrEn,
    input  [0:4]   wb_rD,
    input  [0:7]   wb_byte_en,
    input  [0:63]  wb_data,

    output reg [0:63]   alu_result,
    output         EX_stall,

    // data memory (sampled at the edge that ends this stage)
    output [0:31]   addr_out,
    output          memEn,
    output          memWrEn,
    output [0:63]   d_out
    );
`include "cpu_defs.vh"

wire [0:63] a;
wire [0:63] b;

assign EX_stall = 1'b0;

forward_unit fwd_port0(
    .rd_addr(port0_address),
    .rd_data(port0_data),
    .wb_wrEn(wb_wrEn),
    .wb_rD(wb_rD),
    .wb_byte_en(wb_byte_en),
    .wb_data(wb_data),
    .fwd_data(a)
    );

forward_unit fwd_port1(
    .rd_addr(port1_address),
    .rd_data(port1_data),
    .wb_wrEn(wb_wrEn),
    .wb_rD(wb_rD),
    .wb_byte_en(wb_byte_en),
    .wb_data(wb_data),
    .fwd_data(b)
    );

// ---------------- memory ----------------
assign memEn    = is_load | is_store;
assign memWrEn  = is_store;
assign addr_out = {16'd0, immediate_address};
assign d_out    = b;

// separate loop var per always block (no shared integer -> no latch)
integer i_add, i_mul, i_sh, i_rot;

// ---------------- add / sub ----------------
// 8 byte adders, carry cut at lane boundaries
// sub = a + ~b + 1 (the +1 goes in at the LSB byte of every lane)
wire sub = function_1hot[F_SUB];
wire [0:63] b_add = sub ? ~b : b;
reg [0:63] sum;
reg [8:0]  byte_sum;
reg        carry;

always @(*) begin
    i_add = 0;
    carry = sub;
    for (i_add = 7; i_add >= 0; i_add = i_add - 1) begin
        byte_sum = {1'b0, a[i_add*8 +: 8]} + {1'b0, b_add[i_add*8 +: 8]} + {8'd0, carry};
        sum[i_add*8 +: 8] = byte_sum[7:0];
        // does carry go into the next byte (same lane) or restart
        case (WW_Rtype)
            WW_B:    carry = sub;
            WW_H:    carry = (i_add % 2 != 0) ? byte_sum[8] : sub;
            WW_W:    carry = (i_add % 4 != 0) ? byte_sum[8] : sub;
            default: carry = byte_sum[8];
        endcase
    end
end

// ---------------- mul / square ----------------
// even (odd) lanes multiplied, result is double width
// square uses a for both operands. WW=d not defined for these
wire odd = function_1hot[F_MULOU] | function_1hot[F_SQOU];
wire sq  = function_1hot[F_SQEU]  | function_1hot[F_SQOU];
wire [0:63] mul_b = sq ? a : b;
reg [0:63] mul;

always @(*) begin
    i_mul = 0;
    mul = 64'd0;
    case (WW_Rtype)
        WW_B:
            for (i_mul = 0; i_mul < 4; i_mul = i_mul + 1)
                mul[i_mul*16 +: 16] = a[i_mul*16 + (odd ? 8 : 0) +: 8] * mul_b[i_mul*16 + (odd ? 8 : 0) +: 8];
        WW_H:
            for (i_mul = 0; i_mul < 2; i_mul = i_mul + 1)
                mul[i_mul*32 +: 32] = a[i_mul*32 + (odd ? 16 : 0) +: 16] * mul_b[i_mul*32 + (odd ? 16 : 0) +: 16];
        WW_W:
            mul = a[(odd ? 32 : 0) +: 32] * mul_b[(odd ? 32 : 0) +: 32];
        default:
            mul = 64'd0;
    endcase
end

// ---------------- shifts ----------------
// shift amount = low log2(W) bits of the matching lane of b
reg [0:63] shl, shr, sha;
reg [7:0]  x8;
reg [15:0] x16;
reg [31:0] x32;
reg [2:0]  s8;
reg [3:0]  s16;
reg [4:0]  s32;
reg [5:0]  s64;

always @(*) begin
    i_sh = 0;
    shl = 64'd0; shr = 64'd0; sha = 64'd0;
    x8 = 8'd0; x16 = 16'd0; x32 = 32'd0;
    s8 = 3'd0; s16 = 4'd0; s32 = 5'd0; s64 = 6'd0;
    case (WW_Rtype)
        WW_B:
            for (i_sh = 0; i_sh < 8; i_sh = i_sh + 1) begin
                x8 = a[i_sh*8 +: 8];
                s8 = b[i_sh*8 + 5 +: 3];
                shl[i_sh*8 +: 8] = x8 << s8;
                shr[i_sh*8 +: 8] = x8 >> s8;
                sha[i_sh*8 +: 8] = $signed(x8) >>> s8;
            end
        WW_H:
            for (i_sh = 0; i_sh < 4; i_sh = i_sh + 1) begin
                x16 = a[i_sh*16 +: 16];
                s16 = b[i_sh*16 + 12 +: 4];
                shl[i_sh*16 +: 16] = x16 << s16;
                shr[i_sh*16 +: 16] = x16 >> s16;
                sha[i_sh*16 +: 16] = $signed(x16) >>> s16;
            end
        WW_W:
            for (i_sh = 0; i_sh < 2; i_sh = i_sh + 1) begin
                x32 = a[i_sh*32 +: 32];
                s32 = b[i_sh*32 + 27 +: 5];
                shl[i_sh*32 +: 32] = x32 << s32;
                shr[i_sh*32 +: 32] = x32 >> s32;
                sha[i_sh*32 +: 32] = $signed(x32) >>> s32;
            end
        default: begin
            s64 = b[58 +: 6];
            shl = a << s64;
            shr = a >> s64;
            sha = $signed(a) >>> s64;
        end
    endcase
end

// ---------------- rotate by half ----------------
// swap upper and lower half of every lane
reg [0:63] rot;

always @(*) begin
    i_rot = 0;
    case (WW_Rtype)
        WW_B:    for (i_rot = 0; i_rot < 8; i_rot = i_rot + 1)
                     rot[i_rot*8 +: 8]   = {a[i_rot*8 + 4 +: 4],    a[i_rot*8 +: 4]};
        WW_H:    for (i_rot = 0; i_rot < 4; i_rot = i_rot + 1)
                     rot[i_rot*16 +: 16] = {a[i_rot*16 + 8 +: 8],   a[i_rot*16 +: 8]};
        WW_W:    for (i_rot = 0; i_rot < 2; i_rot = i_rot + 1)
                     rot[i_rot*32 +: 32] = {a[i_rot*32 + 16 +: 16], a[i_rot*32 +: 16]};
        default:     rot = {a[32 +: 32], a[0 +: 32]};
    endcase
end

// ---------------- div / mod / sqrt (DesignWare) ----------------
// unsigned (tc_mode 0). div by 0 -> quotient all 1s, remainder = a
// one instance set per width, WW picks the result
wire [0:63] quo8, rem8, quo16, rem16, quo32, rem32, quo64, rem64;
wire [0:63] rt8, rt16, rt32, rt64;
wire [0:14] div_by_0;   // not used, just so no port is left open

genvar g;
generate
    for (g = 0; g < 8; g = g + 1) begin : div8
        DW_div #(.a_width(8), .b_width(8), .tc_mode(0), .rem_mode(1)) u_div (
            .a(a[g*8 +: 8]), .b(b[g*8 +: 8]),
            .quotient(quo8[g*8 +: 8]), .remainder(rem8[g*8 +: 8]), .divide_by_0(div_by_0[g]));
        DW_sqrt #(.width(8), .tc_mode(0)) u_sqrt (.a(a[g*8 +: 8]), .root(rt8[g*8 + 4 +: 4]));
        assign rt8[g*8 +: 4] = 4'd0;
    end
    for (g = 0; g < 4; g = g + 1) begin : div16
        DW_div #(.a_width(16), .b_width(16), .tc_mode(0), .rem_mode(1)) u_div (
            .a(a[g*16 +: 16]), .b(b[g*16 +: 16]),
            .quotient(quo16[g*16 +: 16]), .remainder(rem16[g*16 +: 16]), .divide_by_0(div_by_0[8 + g]));
        DW_sqrt #(.width(16), .tc_mode(0)) u_sqrt (.a(a[g*16 +: 16]), .root(rt16[g*16 + 8 +: 8]));
        assign rt16[g*16 +: 8] = 8'd0;
    end
    for (g = 0; g < 2; g = g + 1) begin : div32
        DW_div #(.a_width(32), .b_width(32), .tc_mode(0), .rem_mode(1)) u_div (
            .a(a[g*32 +: 32]), .b(b[g*32 +: 32]),
            .quotient(quo32[g*32 +: 32]), .remainder(rem32[g*32 +: 32]), .divide_by_0(div_by_0[12 + g]));
        DW_sqrt #(.width(32), .tc_mode(0)) u_sqrt (.a(a[g*32 +: 32]), .root(rt32[g*32 + 16 +: 16]));
        assign rt32[g*32 +: 16] = 16'd0;
    end
endgenerate

DW_div #(.a_width(64), .b_width(64), .tc_mode(0), .rem_mode(1)) u_div64 (
    .a(a), .b(b), .quotient(quo64), .remainder(rem64), .divide_by_0(div_by_0[14]));
DW_sqrt #(.width(64), .tc_mode(0)) u_sqrt64 (.a(a), .root(rt64[32 +: 32]));
assign rt64[0 +: 32] = 32'd0;

reg [0:63] quo, rem, root;
always @(*) begin
    case (WW_Rtype)
        WW_B:    begin quo = quo8;  rem = rem8;  root = rt8;  end
        WW_H:    begin quo = quo16; rem = rem16; root = rt16; end
        WW_W:    begin quo = quo32; rem = rem32; root = rt32; end
        default: begin quo = quo64; rem = rem64; root = rt64; end
    endcase
end

// ---------------- result select (one hot) ----------------
// no bit set (load/store/branch/nop/illegal) -> 0
always @(*) begin
    alu_result = 64'd0;
    if (function_1hot[F_AND])   alu_result = a & b;
    if (function_1hot[F_OR])    alu_result = a | b;
    if (function_1hot[F_XOR])   alu_result = a ^ b;
    if (function_1hot[F_NOT])   alu_result = ~a;
    if (function_1hot[F_MOV])   alu_result = a;
    if (function_1hot[F_ADD] | function_1hot[F_SUB])    alu_result = sum;
    if (function_1hot[F_MULEU] | function_1hot[F_MULOU] |
        function_1hot[F_SQEU]  | function_1hot[F_SQOU]) alu_result = mul;
    if (function_1hot[F_SLL])   alu_result = shl;
    if (function_1hot[F_SRL])   alu_result = shr;
    if (function_1hot[F_SRA])   alu_result = sha;
    if (function_1hot[F_RTTH])  alu_result = rot;
    if (function_1hot[F_DIV])   alu_result = quo;
    if (function_1hot[F_MOD])   alu_result = rem;
    if (function_1hot[F_SQRT])  alu_result = root;
end

endmodule
`default_nettype none