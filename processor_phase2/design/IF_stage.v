module IF_stage(
    input           clk,
    input           reset,
    input           branch_detect,
    input           hold,
    input   [0:31]  branch_target_pc,
    output  [0:31]  pc_out
    );

localparam inc = 32'd4;
reg [0:31] pc;
assign pc_out = pc;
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