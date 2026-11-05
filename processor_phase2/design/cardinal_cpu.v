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
    // Reg File
    // =====================================================================
    wire rf_wrEn;
    wire rf_wrAddr;
    wire rf_wrData;
    wire rf_wrByteEn;
    wire rf_rdAddr0;
    wire rf_rdData0;
    wire rf_rdAddr1;
    wire rf_rdData1;

    register_file reg(
        .clk(clk),
        .reset(reset),
        .wrEn(rf_wrEn),
        .wrAddr(rf_wrAddr),
        .wrData(rf_wrData),
        .wrByteEn(rf_wrByteEn),
        .rdAddr0(rf_rdAddr0),
        .rdData0(rf_rdData0),
        .rdAddr1(rf_rdAddr1),
        .rdData1(rf_rdData1)
    );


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
    wire [0:17] ID_function_1hot;
    wire [0:4] ID_rD;
    wire ID_regwr_en;
    wire [0:1] ID_WW_Rtype;
    wire [0:15] ID_immediate_address;
    wire          ID_is_load;
    wire          ID_is_store;
    wire          ID_wb_sel;
    wire          ID_is_bez;
    wire          ID_is_bnez;

    ID_stage ID(
        .inst(ID_inst),
        .NOOP(ID_NOOP),
        .function_1hot(ID_function_1hot),
        .rD(ID_rD),
        .rd_rf_port0(rf_rdAddr0),
        .rd_rf_port1(rf_rdAddr1),
        .regwr_en(ID_regwr_en),
        .WW_Rtype(ID_WW_Rtype),
        .immediate_address(ID_immediate_address),
        .is_load(ID_is_load),
        .is_store(ID_is_store),
        .wb_sel(ID_wb_sel),
        .is_bez(ID_is_bez),
        .is_bnez(ID_is_bnez),
        );

    // =====================================================================
    // ID/EX-MEM register
    // =====================================================================
    wire idexmem_flush;
    wire idexmem_hold;
    wire idexmem_NOOP;
    wire [0:17] idexmem_function_1hot;
    wire [0:4] idexmem_rD;
    wire [0:4] idexmem_port0_address;
    wire [0:4] idexmem_port1_address;
    wire [0:63] idexmem_port0_data;
    wire [0:63] idexmem_port1_data;
    wire idexmem_regwr_en;
    wire [0:1] idexmem_WW_Rtype;
    wire [0:15] idexmem_immediate_address;
    wire idexmem_is_load;
    wire idexmem_is_store;
    wire idexmem_wb_sel;

    id_exmem_reg id_exmem(
        .clk(clk),
        .reset(reset),
        .flush(idexmem_flush),
        .hold(idexmem_hold),
        .NOOP(ID_NOOP),
        .function_1hot(ID_function_1hot),
        .rD(ID_rD),
        .rf_port0_address(rf_rdAddr0),
        .rf_port1_address(rf_rdAddr1),
        .rf_port0_data(rf_port0_data),
        .rf_port1_data(rf_port1_data),
        .regwr_en(ID_regwr_en),
        .WW_Rtype(ID_WW_Rtype),
        .immediate_address(ID_immediate_address),
        .is_load(ID_is_load),
        .is_store(ID_is_store),
        .wb_sel(ID_wb_sel),

        .EX_NOOP(idexmem_NOOP),
        .EX_function_1hot(idexmem_function_1hot),
        .EX_rD(idexmem_rD),
        .EX_rf_port0_address(idexmem_port0_address),
        .EX_rf_port1_address(idexmem_port1_address),
        .EX_rf_port0_data(idexmem_port0_data),
        .EX_rf_port1_data(idexmem_port1_data),
        .EX_regwr_en(idexmem_regwr_en),
        .EX_WW_Rtype(idexmem_WW_Rtype),
        .EX_immediate_address(idexmem_immediate_address),
        .EX_is_load(idexmem_is_load),
        .EX_is_store(idexmem_is_store),
        .EX_wb_sel(idexmem_wb_sel)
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
