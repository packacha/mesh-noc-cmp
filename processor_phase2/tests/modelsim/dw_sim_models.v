////////////////////////////////////////////////////////////////////////////
// Behavioral stand-ins for DW_div and DW_sqrt, used ONLY to simulate on a
// machine without the Synopsys DesignWare library (ModelSim on Windows).
// They model the unsigned (tc_mode = 0) behavior the design relies on:
//   DW_div : divisor 0 -> quotient all ones, remainder = dividend
//   DW_sqrt: floor of the integer square root
// The official flow (makefile, NC-Sim) compiles the real DesignWare
// models from $SYNOPSYS_DC/dw/sim_ver instead of this file.
////////////////////////////////////////////////////////////////////////////
module DW_div (a, b, quotient, remainder, divide_by_0);
    parameter a_width  = 8;
    parameter b_width  = 8;
    parameter tc_mode  = 0;
    parameter rem_mode = 1;

    input  [a_width-1:0] a;
    input  [b_width-1:0] b;
    output [a_width-1:0] quotient;
    output [b_width-1:0] remainder;
    output               divide_by_0;

    assign divide_by_0 = (b == 0);
    assign quotient    = (b == 0) ? {a_width{1'b1}} : a / b;
    assign remainder   = (b == 0) ? a[b_width-1:0]  : a % b;
endmodule

module DW_sqrt (a, root);
    parameter width   = 8;
    parameter tc_mode = 0;

    input  [width-1:0]       a;
    output [(width+1)/2-1:0] root;

    reg [(width+1)/2-1:0] r;
    reg [width:0]         trial;
    integer i;

    // Bit-by-bit restoring square root, MSB first
    always @* begin
        r = 0;
        for (i = (width+1)/2 - 1; i >= 0; i = i - 1) begin
            trial = (r | ({{width{1'b0}}, 1'b1} << i));
            trial = trial * trial;
            if (trial <= a)
                r = r | ({{width{1'b0}}, 1'b1} << i);
        end
    end
    assign root = r;
endmodule
