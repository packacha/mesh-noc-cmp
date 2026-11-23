// ID/EX-MEM pipeline reg
// carries decoded control + operand data (already WB->ID forwarded) to EX
// port addresses also go along, EX uses them for WB->EX forwarding
module id_exmem_reg(
    input          clk,
    input          reset,
    input          flush,      // branch stall -> put a bubble (all 0 = nop) into EX
    input          hold,
    input          NOOP,
    input [0:17]   function_1hot,
    input [0:4]    rD,
    input [0:4]    rf_port0_address,
    input [0:4]    rf_port1_address,
    input [0:63]    rf_port0_data,
    input [0:63]    rf_port1_data,
    input          regwr_en,
    input [0:1]    WW_Rtype,
    input [0:7]    byte_en,     // PPP byte write enables
    input [0:15]   immediate_address,   // mem address for ld/st
    input          is_load,
    input          is_store,
    input          wb_sel,

    output reg        EX_NOOP,
    output reg [0:17]   EX_function_1hot,
    output reg [0:4]    EX_rD,
    output reg [0:4]    EX_rf_port0_address,
    output reg [0:4]    EX_rf_port1_address,
    output reg [0:63]   EX_rf_port0_data,
    output reg [0:63]   EX_rf_port1_data,
    output reg          EX_regwr_en,
    output reg [0:1]    EX_WW_Rtype,
    output reg [0:7]    EX_byte_en,
    output reg [0:15]   EX_immediate_address,
    output reg      EX_is_load,
    output reg      EX_is_store,
    output reg      EX_wb_sel

    );

wire clear = reset | (flush & !hold);

// clear -> everything 0, regwr_en/is_load/is_store = 0 so it does nothing
always @(posedge clk) begin
    if(clear) begin
        EX_NOOP <= 1'b0;
        EX_function_1hot <= 18'd0;
        EX_rD <= 5'd0;
        EX_rf_port0_address <= 5'd0;
        EX_rf_port1_address <= 5'd0;
        EX_rf_port0_data <= 64'd0;
        EX_rf_port1_data <= 64'd0;
        EX_regwr_en <= 1'b0;
        EX_WW_Rtype <= 2'd0;
        EX_byte_en <= 8'd0;
        EX_immediate_address <= 16'd0;
        EX_is_load  <= 1'b0;
        EX_is_store <= 1'b0;
        EX_wb_sel <= 1'b0;
    end else if (!hold) begin
        EX_NOOP <= NOOP;
        EX_function_1hot <= function_1hot;
        EX_rD <= rD;
        EX_rf_port0_address <= rf_port0_address;
        EX_rf_port1_address <= rf_port1_address;
        EX_rf_port0_data <= rf_port0_data;
        EX_rf_port1_data <= rf_port1_data;
        EX_regwr_en <= regwr_en;
        EX_WW_Rtype <= WW_Rtype;
        EX_byte_en <= byte_en;
        EX_immediate_address <= immediate_address;
        EX_is_load  <= is_load;
        EX_is_store <= is_store;
        EX_wb_sel <= wb_sel;
    end
end
endmodule
