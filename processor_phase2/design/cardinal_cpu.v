////////////////////////////////////////////////////////////////////////////
// Cardinal processor - top-level module (EE577B Project Phase 2)
//
// DO NOT CHANGE THE MODULE NAME OR THE PORT LIST BELOW.
// The grading testbench instantiates cardinal_cpu by these exact port names.
// If the module name, a port name, a direction or a width differs, the
// elaboration step (ncelab) stops with an error.
//
// Implement the 4-stage pipeline (IF, ID, EX/MEM, WB) described in the
// Phase 2 handout and the Cardinal Processor ISA manual. You may add any
// number of other modules and files in design/ (register file, ALU,
// decoder, ...); only this interface is fixed.
//
// Memory interface (models in include/, part of the testbench):
//   * Instruction memory: asynchronous. inst_in = IMEM[pc_out[22:29]].
//   * Data memory: synchronous. memEn, memWrEn, addr_out[24:31] and d_out
//     are sampled at a rising clock edge; a store is written at that edge,
//     and load data appears on d_in after that edge (for the next cycle).
////////////////////////////////////////////////////////////////////////////
module cardinal_cpu (
    input         clk,        // rising-edge clock
    input         reset,      // synchronous, active high
    input  [0:31] inst_in,    // instruction from the instruction memory
    input  [0:63] d_in,       // load data from the data memory
    output [0:31] pc_out,     // instruction memory address (byte address)
    output [0:31] addr_out,   // data memory address (64-bit word address)
    output        memEn,      // data memory enable (load or store)
    output        memWrEn,    // data memory write enable (store)
    output [0:63] d_out       // store data to the data memory
);

    // ---------------------------------------------------------------------
    // TODO: your design. Remove these placeholder assignments when you
    // drive the outputs from your pipeline.
    // ---------------------------------------------------------------------
    assign pc_out   = 32'd0;
    assign addr_out = 32'd0;
    assign memEn    = 1'b0;
    assign memWrEn  = 1'b0;
    assign d_out    = 64'd0;

    //note: define/assign wires in the section that they appear

    // =====================================================================
    // IF stage
    // =====================================================================
    wire IF_hold;

    IF_stage IF(
        .clk(clk),
        .reset(reset),
        .hold(IF_hold),
        .branch_detect(branch_detect),
        .branch_target_pc(branch_target_pc),
        .pc_out(pc_out)
        );


    // =====================================================================
    // IF/ID register
    // =====================================================================
    wire [0:31] ID_inst;
    wire ifid_flush;
    wire ifid_hold;

    if_id_reg if_id(
        .clk(clk),
        .reset(reset),
        .flush(ifid_flush),
        .hold(ifid_hold),
        .imem_inst(inst_in),
        .ID_inst(ID_inst)
        );

    // =====================================================================
    // ID stage
    // =====================================================================

    wire ID_NOOP;
    wire ID_Rtype;
    wire ID_Mtype;
    wire [0:17] ID_function_1hot;
    wire [0:4] ID_rD;
    wire [0:4] ID_rA_Rtype;
    wire [0:4] ID_rB_Rtype;
    wire [0:1] ID_WW_Rtype;
    wire [0:15] ID_address_Mtype;

    ID_stage ID(
        .inst(ID_inst),
        .NOOP(ID_NOOP),
        .Rtype(ID_Rtype),
        .Mtype(ID_Mtype),
        .function_1hot(ID_function_1hot),
        .rD(ID_rD),
        .rA_Rtype(ID_rA_Rtype),
        .rB_Rtype(ID_rB_Rtype),
        .WW_Rtype(ID_WW_Rtype),
        .address_Mtype(ID_address_Mtype)
        );

    // =====================================================================
    // ID/EX-MEM register
    // =====================================================================
    wire idexmem_flush;
    wire idexmem_hold;
    wire idexmem_NOOP;
    wire idexmem_Rtype;
    wire idexmem_Mtype;
    wire [0:17] idexmem_function_1hot;
    wire [0:4] idexmem_rD;
    wire [0:4] idexmem_rA_Rtype;
    wire [0:4] idexmem_rB_Rtype;
    wire [0:1] idexmem_WW_Rtype;
    wire [0:15] idexmem_address_Mtype;

    id_exmem_reg id_exmem(
        .clk(clk),
        .reset(reset),
        .flush(idexmem_flush),
        .hold(idexmem_hold),
        NOOP(ID_NOOP),
        Rtype(ID_Rtype),
        Mtype(ID_Mtype),
        function_1hot(ID_function_1hot),
        rD(ID_rD),
        rA_Rtype(ID_rA_Rtype),
        rB_Rtype(ID_rB_Rtype),
        WW_Rtype(ID_ww_Rtyp),
        address_Mtype(ID_address_Mtype),

        EX_NOOP(idexmem_NOOP),
        EX_Rtype(idexmem_Rtype),
        EX_Mtype(idexmem_Mtype),
        EX_function_1hot(idexmem_function_1hot),
        EX_rD(idexmem_rD),
        EX_rA_Rtype(idexmem_rA_Rtype),
        EX_rB_Rtype(idexmem_rB_Rtype),
        EX_WW_Rtype(idexmem_WW_Rtyp),
        EX_address_Mtype(idexmem_address_Mtype)
        );

    // =====================================================================
    // EX-MEM stage
    // =====================================================================
    EX_MEM_stage EX_MEM(

    );

    // =====================================================================
    // EX-MEM/WB register
    // =====================================================================
    exmem_wb_reg exmem_wb(
        .clk(clk),
        .reset(reset),
        .flush(),
        .hold(),
    );

    // =====================================================================
    // WB stage
    // =====================================================================
    WB_stage WB(
        .clk(clk),
        .reset(reset),
    );
    
    
    

endmodule
