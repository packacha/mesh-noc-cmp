module exmem_wb_reg(
    input              clk,
    input              reset,
    input              flush,
    input              hold,
    input              regwr_en,
    input      [0:4]   rD,
    input      [0:7]   byte_en,     // PPP byte write enables (byte 0 = MSB)
    input              wb_sel,      // WB_ALU or WB_MEM
    input      [0:63]  alu_result,
    input              from_nic,    // load data comes from the NIC

    output reg         WB_regwr_en,
    output reg [0:4]   WB_rD,
    output reg [0:7]   WB_byte_en,
    output reg         WB_wb_sel,
    output reg [0:63]  WB_alu_result,
    output reg         WB_from_nic
    );

    wire clear = reset | (flush & !hold);

always @(posedge clk) begin
    if(clear) begin
        WB_regwr_en <= 1'b0;
        WB_rD <= 5'd0;
        WB_byte_en <= 8'd0;
        WB_wb_sel <= 1'b0;
        WB_alu_result <= 64'd0;
        WB_from_nic <= 1'b0;
    end else if (!hold) begin
        WB_regwr_en <= regwr_en;
        WB_rD <= rD;
        WB_byte_en <= byte_en;
        WB_wb_sel <= wb_sel;
        WB_alu_result <= alu_result;
        WB_from_nic <= from_nic;
    end
end
endmodule
