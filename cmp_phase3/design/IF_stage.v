// IF stage: PC register
// pc_out goes to imem (async read), so the instr comes back same cycle.
//
// branch stall cycle:
//   if a vbez/vbnez needs a rD thats still in EX, it waits 1 cycle in ID
//   (hazard_unit stall). before this IF just sat on the next word in that
//   cycle and then flushed it when taken -> 2 cycles lost per taken branch.
//   now in the stall cycle IF keeps the next word (fall-through) in alt_inst
//   and fetches the branch target. next cycle ID knows the result:
//     taken     -> target word already in IF, goes to ID, no flush
//     not taken -> alt_inst goes to ID, pc goes on at fall-through + 4
//   so only the stall cycle is lost either way. no prediction here.
module IF_stage(
    input           clk,
    input           reset,
    input           branch_detect,      // taken branch from hazard_unit (ID), no stall before it
    input           hold,               // branch stall in ID
    input           freeze,             // EX needs more cycles: keep everything (EX_stall, 0 now)
    input   [0:31]  branch_target_pc,   // target of the branch in ID
    input           resolve_taken,      // cycle after a stall: branch result
    input   [0:31]  inst_in,            // word from imem at pc_out
    output  [0:31]  pc_out,
    output          after_stall,        // this cycle is the one after a branch stall
    output  [0:31]  fetch_inst          // word that goes to IF/ID
    );

localparam inc = 32'd4;
reg [0:31] pc;
reg        stall_d;         // last cycle was a branch stall
reg [0:31] alt_inst;        // fall-through word saved in the stall cycle
reg [0:31] alt_pc;          // its pc

assign pc_out      = pc;
assign after_stall = stall_d;
// after a stall, a not-taken branch takes the saved fall-through word
assign fetch_inst  = (stall_d && !resolve_taken) ? alt_inst : inst_in;

// priority: reset > taken branch > stall (fetch target) > after stall > pc+4
always @(posedge clk) begin
    if(reset) begin
        pc       <= 32'b0;
        stall_d  <= 1'b0;
        alt_inst <= 32'b0;
        alt_pc   <= 32'b0;
    end else if (!freeze) begin
        stall_d <= hold;
        if (branch_detect) pc <= branch_target_pc;
        else if (hold) begin
            alt_inst <= inst_in;
            alt_pc   <= pc;
            pc       <= branch_target_pc;
        end
        else if (stall_d && !resolve_taken) pc <= alt_pc + inc;
        else pc <= pc + inc;
    end
end
endmodule
