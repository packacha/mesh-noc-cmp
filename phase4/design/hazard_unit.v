// branch resolve (in ID) + the one stall the pipeline needs
// - VBEZ/VBNEZ check rD in ID. rD comes through the ID forward_unit (port1),
//   so a value being written back this cycle is already seen
// - if the instr in EX writes the branch's rD, its result is not ready yet:
//   hold IF and IF/ID one cycle and put a bubble into ID/EX-MEM
// - taken branch: pc <- imm, flush the instr fetched behind it (no delay slot)
// - in the stall cycle IF already fetches the target (IF_stage), so a branch
//   resolved right after a stall needs no flush: IF picks the right word
// ALU/load/store operands never stall (WB->ID and WB->EX forwarding cover them)
module hazard_unit(
    // branch in ID
    input           is_bez,
    input           is_bnez,
    input [0:4]     ID_rD,
    input [0:63]    rD_data,            // forwarded port1 data
    input [0:15]    immediate_address,
    input           after_stall,        // IF: last cycle was a branch stall

    // instr in EX-MEM
    input           EX_regwr_en,
    input [0:4]     EX_rD,

    output          stall,
    output          branch_detect,      // to IF_stage
    output          resolve_taken,      // to IF_stage, used after a stall
    output [0:31]   branch_target_pc,

    // pipeline control
    output          IF_hold,
    output          ifid_hold,
    output          ifid_flush,
    output          idexmem_hold,
    output          idexmem_flush
    );

wire is_branch = is_bez | is_bnez;

// r0 never changes, so no need to wait for it
assign stall = is_branch & EX_regwr_en & (EX_rD == ID_rD) & (ID_rD != 5'd0);

wire rD_zero = (rD_data == 64'd0);
wire   taken = (is_bez & rD_zero) | (is_bnez & !rD_zero);
assign resolve_taken = taken;
// after a stall the target is already fetched -> no redirect / flush
assign branch_detect = !stall & !after_stall & taken;
assign branch_target_pc = {16'd0, immediate_address};

assign IF_hold       = stall;
assign ifid_hold     = stall;
assign ifid_flush    = branch_detect;
assign idexmem_hold  = 1'b0;
assign idexmem_flush = stall;       // bubble

endmodule
