// forwarding mux, one per operand (use for ID port0/port1 and EX port0/port1)
// if WB is writing the reg we read, take the WB bytes it writes, keep the rest
// works per byte so PPP partial writes merge right
module forward_unit(
    input [0:4]     rd_addr,      // reg being read
    input [0:63]    rd_data,      // value from regfile / pipeline reg
    input           wb_wrEn,      // from WB_stage (already 0 for r0)
    input [0:4]     wb_rD,
    input [0:7]     wb_byte_en,
    input [0:63]    wb_data,
    output [0:63]   fwd_data
    );

// r0 is always 0, never forward into it
wire hit = wb_wrEn & (wb_rD == rd_addr) & (rd_addr != 5'd0);

genvar i;
generate
    for (i = 0; i < 8; i = i + 1) begin : byte_mux
        assign fwd_data[i*8 +: 8] = (hit & wb_byte_en[i]) ? wb_data[i*8 +: 8] : rd_data[i*8 +: 8];
    end
endgenerate

endmodule
