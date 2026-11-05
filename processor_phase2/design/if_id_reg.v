module if_id_reg(
    input              clk,
    input              reset,
    input              flush,
    input              hold,
    input      [0:31]  imem_inst,
    output reg [0:31]  ID_inst
        );

    wire clear = reset | (flush & !hold);

always @(posedge clk) begin
    if(clear) ID_inst<= 32'b0;
    else if (!hold) ID_inst <= imem_inst;
end
endmodule