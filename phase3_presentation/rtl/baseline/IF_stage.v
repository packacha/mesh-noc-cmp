// IF stage: just the PC register
// pc_out goes to imem (async read), so the instr comes back same cycle
module IF_stage(
    input           clk,
    input           reset,
    input           branch_detect,      // taken branch from hazard_unit (ID)
    input           hold,               // branch stall, keep same pc
    input   [0:31]  branch_target_pc,
    output  [0:31]  pc_out
    );

localparam inc = 32'd4;
reg [0:31] pc;
assign pc_out = pc;
// priority: reset > taken branch > hold > pc+4
always @(posedge clk) begin
    if(reset) begin
        pc <= 32'b0;
    end else begin
        if (branch_detect) pc <= branch_target_pc;
        else if (hold) pc <= pc;
        else pc <= pc + inc;
    end
end
endmodule