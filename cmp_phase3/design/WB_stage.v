module WB_stage(
    input              WB_regwr_en,
    input      [0:4]   WB_rD,
    input      [0:7]   WB_byte_en,
    input              WB_wb_sel,
    input      [0:63]  WB_alu_result,
    input      [0:63]  d_in,        // load data from data memory
    input              WB_from_nic, // the load in WB went to the NIC
    input      [0:63]  dout_nic,    // load data from the NIC (same timing as d_in)

    // register file write port
    output             rf_wrEn,
    output     [0:4]   rf_wrAddr,
    output     [0:63]  rf_wrData,   // also the value to forward from WB
    output     [0:7]   rf_wrByteEn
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

// Load data: the load drives memEn at the edge that ends EX/MEM, so dmem
// puts the data on d_in during this (WB) cycle. No extra register needed.
// NIC loads: dout_nic is valid in the same cycle as d_in would be.
wire [0:63] load_data = WB_from_nic ? dout_nic : d_in;
assign rf_wrData   = (WB_wb_sel == WB_MEM) ? load_data : WB_alu_result;

// Loads write all 8 bytes; R-type writes only the bytes PPP selects.
assign rf_wrByteEn = (WB_wb_sel == WB_MEM) ? 8'hFF : WB_byte_en;

// Register 0 is never written
assign rf_wrEn     = WB_regwr_en & (WB_rD != 5'd0);
assign rf_wrAddr   = WB_rD;

endmodule
