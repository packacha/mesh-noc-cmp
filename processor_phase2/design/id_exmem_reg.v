module id_exmem_reg(
    input          clk,
    input          reset,
    input          flush,
    input          hold,
    input          NOOP,
    input          Rtype,
    input          Mtype,
    input [0:17]   function_1hot,
    input [0:4]    rD,
    input [0:4]    rA_Rtype,
    input [0:4]    rB_Rtype,
    input [0:1]    WW_Rtype,
    input [0:15]   address_Mtype,

    output reg        EX_NOOP,
    output reg        EX_Rtype,
    output reg        EX_Mtype,
    output reg [0:17]   EX_function_1hot,
    output reg [0:4]    EX_rD,
    output reg [0:4]    EX_rA_Rtype,
    output reg [0:4]    EX_rB_Rtype,
    output reg [0:1]    EX_WW_Rtype,
    output reg [0:15]   EX_address_Mtype

    );

    wire clear = reset | (flush & !hold);

always @(posedge clk) begin
    if(clear) begin
        EX_NOOP <= 1'b0;
        EX_Rtype <= 1'b0;
        EX_Mtype <= 1'b0;
        EX_function_1hot <= 18'd0;
        EX_rD <= 5'd0;
        EX_rA_Rtype <= 5'd0;
        EX_rB_Rtype <= 5'd0;
        EX_WW_Rtype <= 2'd0;
        EX_address_Mtype <= 16'd0;
    end else if (!hold) begin
        EX_NOOP <= NOOP;
        EX_Rtype <= Rtype;
        EX_Mtype <= Mtype;
        EX_function_1hot <= function_1hot;
        EX_rD <= rD;
        EX_rA_Rtype <= rA_Rtype;
        EX_rB_Rtype <= rB_Rtype;
        EX_WW_Rtype <= WW_Rtype;
        EX_address_Mtype <= address_Mtype;
    end
end
endmodule