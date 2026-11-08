// IF/ID pipeline reg, holds the instr for ID stage
module if_id_reg(
    input              clk,
    input              reset,
    input              flush,      // taken branch -> kill the instr fetched behind it
    input              hold,       // branch stall -> keep the branch in ID
    input      [0:31]  imem_inst,
    output reg [0:31]  ID_inst
        );

    // flush puts 0 here (decodes to nothing, no write / no mem)
    // hold wins over flush
    wire clear = reset | (flush & !hold);

always @(posedge clk) begin
    if(clear) ID_inst<= 32'b0;
    else if (!hold) ID_inst <= imem_inst;
end
endmodule