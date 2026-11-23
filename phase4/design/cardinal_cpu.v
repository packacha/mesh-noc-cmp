////////////////////////////////////////////////////////////////////////////
// Cardinal processor - top-level module (EE577B Phase 3)
// Phase 2 pipeline + NIC ports (header kept as given in the framework).
//
// NIC address decoding (memAddr = addr_out = {16'b0, immediate}):
//   addr_out[16:17] = 11 -> load/store goes to the NIC: nicEn = 1,
//   nicWrEn = 1 for a store, addr_nic = addr_out[30:31], din_nic = store
//   data, memEn = memWrEn = 0. Otherwise data memory as in Phase 2.
//   NIC load data comes on dout_nic in the cycle after the request (same as
//   d_in), so WB picks dout_nic or d_in with a flag from EX/MEM.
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
    output [0:63] d_out,      // store data to the data memory
    output [0:1]  addr_nic,   // NIC register address (memAddr[30:31])
    output [0:63] din_nic,    // store data to the NIC (NIC port d_in)
    input  [0:63] dout_nic,   // load data from the NIC (NIC port d_out)
    output        nicEn,      // NIC enable (load or store to a NIC address)
    output        nicWrEn     // NIC write enable (store to a NIC address)
);


    //note: define/assign wires in the section that they appear
    //
    // pipeline: IF -> if_id_reg -> ID (+regfile, fwd) -> id_exmem_reg
    //           -> EX_MEM (alu/sfu + dmem, fwd) -> exmem_wb_reg -> WB
    // forwarding is only from WB (to ID and to EX), per byte.
    // only stall: branch in ID needs rD that EX is still computing (1 cycle).
    // taken branch flushes the instr in IF (no delay slot).

    // =====================================================================
    // Reg File
    // =====================================================================
    wire rf_wrEn;
    wire [0:4] rf_wrAddr;
    wire [0:63] rf_wrData;
    wire [0:7] rf_wrByteEn;
    wire [0:4] rf_rdAddr0;
    wire [0:63] rf_rdData0;
    wire [0:4] rf_rdAddr1;
    wire [0:63] rf_rdData1;

    register_file rf(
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
    // EX_stall: EX needs more cycles -> freeze IF, ID (0 with the DW units)
    wire EX_stall;
    wire IF_hold;
    wire branch_detect;
    wire hz_IF_hold, hz_branch_detect, hz_ifid_hold, hz_ifid_flush;
    wire hz_idexmem_hold, hz_idexmem_flush;
    assign IF_hold       = hz_IF_hold & !EX_stall;
    assign branch_detect = hz_branch_detect & !EX_stall;
    wire [0:31] branch_target_pc;
    wire        IF_after_stall;
    wire        resolve_taken;
    wire [0:31] IF_fetch_inst;


    IF_stage IF(
        .clk(clk),
        .reset(reset),
        .hold(IF_hold),
        .freeze(EX_stall),
        .branch_detect(branch_detect),
        .branch_target_pc(branch_target_pc),
        .resolve_taken(resolve_taken),
        .inst_in(inst_in),
        .pc_out(pc_out),
        .after_stall(IF_after_stall),
        .fetch_inst(IF_fetch_inst)
        );


    // =====================================================================
    // IF/ID register
    // =====================================================================
    wire [0:31] ID_inst;
    wire ifid_flush = hz_ifid_flush & !EX_stall;
    wire ifid_hold  = hz_ifid_hold | EX_stall;

    if_id_reg if_id(
        .clk(clk),
        .reset(reset),
        .flush(ifid_flush),
        .hold(ifid_hold),
        .imem_inst(IF_fetch_inst),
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
    wire [0:7] ID_byte_en;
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
        .byte_en(ID_byte_en),
        .immediate_address(ID_immediate_address),
        .is_load(ID_is_load),
        .is_store(ID_is_store),
        .wb_sel(ID_wb_sel),
        .is_bez(ID_is_bez),
        .is_bnez(ID_is_bnez)
        );

    // =====================================================================
    // ID forwarding (WB -> ID)
    // =====================================================================
    wire [0:63] rf_port0_data;
    wire [0:63] rf_port1_data;

    forward_unit ID_fwd_port0(
        .rd_addr(rf_rdAddr0),
        .rd_data(rf_rdData0),
        .wb_wrEn(rf_wrEn),
        .wb_rD(rf_wrAddr),
        .wb_byte_en(rf_wrByteEn),
        .wb_data(rf_wrData),
        .fwd_data(rf_port0_data)
        );

    forward_unit ID_fwd_port1(
        .rd_addr(rf_rdAddr1),
        .rd_data(rf_rdData1),
        .wb_wrEn(rf_wrEn),
        .wb_rD(rf_wrAddr),
        .wb_byte_en(rf_wrByteEn),
        .wb_data(rf_wrData),
        .fwd_data(rf_port1_data)
        );

    // =====================================================================
    // ID/EX-MEM register
    // =====================================================================
    wire idexmem_flush = hz_idexmem_flush;
    wire idexmem_hold  = hz_idexmem_hold | EX_stall;   // hold wins over flush
    wire idexmem_NOOP;
    wire [0:17] idexmem_function_1hot;
    wire [0:4] idexmem_rD;
    wire [0:4] idexmem_port0_address;
    wire [0:4] idexmem_port1_address;
    wire [0:63] idexmem_port0_data;
    wire [0:63] idexmem_port1_data;
    wire idexmem_regwr_en;
    wire [0:1] idexmem_WW_Rtype;
    wire [0:7] idexmem_byte_en;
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
        .byte_en(ID_byte_en),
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
        .EX_byte_en(idexmem_byte_en),
        .EX_immediate_address(idexmem_immediate_address),
        .EX_is_load(idexmem_is_load),
        .EX_is_store(idexmem_is_store),
        .EX_wb_sel(idexmem_wb_sel)
        );

    // =====================================================================
    // Hazard unit (branch resolve + branch stall)
    // =====================================================================
    wire ID_stall;

    hazard_unit hazard(
        .is_bez(ID_is_bez),
        .is_bnez(ID_is_bnez),
        .ID_rD(ID_rD),
        .rD_data(rf_port1_data),          // forwarded
        .immediate_address(ID_immediate_address),
        .after_stall(IF_after_stall),

        .EX_regwr_en(idexmem_regwr_en),
        .EX_rD(idexmem_rD),

        .stall(ID_stall),
        .branch_detect(hz_branch_detect),
        .resolve_taken(resolve_taken),
        .branch_target_pc(branch_target_pc),

        .IF_hold(hz_IF_hold),
        .ifid_hold(hz_ifid_hold),
        .ifid_flush(hz_ifid_flush),
        .idexmem_hold(hz_idexmem_hold),
        .idexmem_flush(hz_idexmem_flush)
        );


    // =====================================================================
    // EX-MEM stage
    // =====================================================================
    wire [0:63] EX_alu_result;
    wire        EX_is_nic;

    EX_MEM_stage EX_MEM(
        .function_1hot(idexmem_function_1hot),
        .WW_Rtype(idexmem_WW_Rtype),
        .port0_address(idexmem_port0_address),
        .port1_address(idexmem_port1_address),
        .port0_data(idexmem_port0_data),
        .port1_data(idexmem_port1_data),
        .immediate_address(idexmem_immediate_address),
        .is_load(idexmem_is_load),
        .is_store(idexmem_is_store),

        .wb_wrEn(rf_wrEn),
        .wb_rD(rf_wrAddr),
        .wb_byte_en(rf_wrByteEn),
        .wb_data(rf_wrData),

        .alu_result(EX_alu_result),
        .EX_stall(EX_stall),

        .addr_out(addr_out),
        .memEn(memEn),
        .memWrEn(memWrEn),
        .d_out(d_out),

        .addr_nic(addr_nic),
        .din_nic(din_nic),
        .nicEn(nicEn),
        .nicWrEn(nicWrEn),
        .is_nic(EX_is_nic)
    );

    // =====================================================================
    // EX-MEM/WB register
    // =====================================================================
    wire        exmemwb_flush = EX_stall;   // bubble into WB while EX is stalled
    wire        exmemwb_hold  = 1'b0;       // WB never stalls
    wire        exmemwb_regwr_en;
    wire [0:4]  exmemwb_rD;
    wire [0:7]  exmemwb_byte_en;
    wire        exmemwb_wb_sel;
    wire [0:63] exmemwb_alu_result;
    wire        exmemwb_from_nic;


    exmem_wb_reg exmem_wb(
        .clk(clk),
        .reset(reset),
        .flush(exmemwb_flush),
        .hold(exmemwb_hold),
        .regwr_en(idexmem_regwr_en),
        .rD(idexmem_rD),
        .byte_en(idexmem_byte_en),
        .wb_sel(idexmem_wb_sel),
        .alu_result(EX_alu_result),
        .from_nic(EX_is_nic),

        .WB_regwr_en(exmemwb_regwr_en),
        .WB_rD(exmemwb_rD),
        .WB_byte_en(exmemwb_byte_en),
        .WB_wb_sel(exmemwb_wb_sel),
        .WB_alu_result(exmemwb_alu_result),
        .WB_from_nic(exmemwb_from_nic)
    );

    // =====================================================================
    // WB stage
    // =====================================================================
    WB_stage WB(
        .WB_regwr_en(exmemwb_regwr_en),
        .WB_rD(exmemwb_rD),
        .WB_byte_en(exmemwb_byte_en),
        .WB_wb_sel(exmemwb_wb_sel),
        .WB_alu_result(exmemwb_alu_result),
        .d_in(d_in),
        .WB_from_nic(exmemwb_from_nic),
        .dout_nic(dout_nic),

        .rf_wrEn(rf_wrEn),
        .rf_wrAddr(rf_wrAddr),
        .rf_wrData(rf_wrData),
        .rf_wrByteEn(rf_wrByteEn)
    );
    
    
    

endmodule
