module if_id_reg(
    input              clk,
    input              reset,
    input      [0:31]  imem_inst,
    output reg [0:31]  ID_inst,
    input              flush,
    input              hold
        );

always @(posedge clk) begin
    if(reset) begin
        ID_inst<= 32'b0;
    end else begin
        if (flush) ID_inst <= 32'hF000_0000; //NO-OP
        else if (hold) ID_inst <= ID_inst;
        else ID_inst <= imem_inst;
    end
end
endmodule