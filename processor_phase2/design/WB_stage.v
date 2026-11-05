module WB_stage(
    input              WB_regwr_en,
    input      [0:4]   WB_rD,
    input      [0:7]   WB_byte_en,
    input              WB_wb_sel,
    input      [0:63]  WB_alu_result,
    input      [0:63]  d_in,        // load data from data memory

    // register file write port
    output             rf_wrEn,
    output     [0:4]   rf_wrAddr,
    output     [0:63]  rf_wrData,   // also the value to forward from WB
    output     [0:7]   rf_wrByteEn
    );
`include "cpu_defs.vh"

// Load data: the load drives memEn at the edge that ends EX/MEM, so dmem
// puts the data on d_in during this (WB) cycle. No extra register needed.
assign rf_wrData   = (WB_wb_sel == WB_MEM) ? d_in : WB_alu_result;

// Loads write all 8 bytes; R-type writes only the bytes PPP selects.
assign rf_wrByteEn = (WB_wb_sel == WB_MEM) ? 8'hFF : WB_byte_en;

// Register 0 is never written
assign rf_wrEn     = WB_regwr_en & (WB_rD != 5'd0);
assign rf_wrAddr   = WB_rD;

endmodule
