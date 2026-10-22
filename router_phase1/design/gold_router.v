// 5 port mesh router (N, E, S, W, PE), 2 VCs per channel, XY routing,
// rotating priority arbitration. 2 cycle latency per hop without contention.
// Internal port index: 0 = N, 1 = E, 2 = S, 3 = W, 4 = PE
module gold_router #(
    parameter PACKET_SIZE = 64,
    parameter X           = 0,
    parameter Y           = 0
) (
    input                    clk,
    input                    reset,
    output reg               polarity,

    input                    nsi,
    output                   nri,
    input  [PACKET_SIZE-1:0] ndi,
    output                   nso,
    input                    nro,
    output [PACKET_SIZE-1:0] ndo,

    input                    esi,
    output                   eri,
    input  [PACKET_SIZE-1:0] edi,
    output                   eso,
    input                    ero,
    output [PACKET_SIZE-1:0] edo,

    input                    ssi,
    output                   sri,
    input  [PACKET_SIZE-1:0] sdi,
    output                   sso,
    input                    sro,
    output [PACKET_SIZE-1:0] sdo,

    input                    wsi,
    output                   wri,
    input  [PACKET_SIZE-1:0] wdi,
    output                   wso,
    input                    wro,
    output [PACKET_SIZE-1:0] wdo,

    input                    pesi,
    output                   peri,
    input  [PACKET_SIZE-1:0] pedi,
    output                   peso,
    input                    pero,
    output [PACKET_SIZE-1:0] pedo
);

    localparam P = PACKET_SIZE;

    // polarity: 0 during reset, toggles every edge after reset.
    // all routers share clk/reset so every node has the same value
    always @(posedge clk) begin
        if (reset)
            polarity <= 1'b0;
        else
            polarity <= ~polarity;
    end

    // group the 5 ports into buses so the ports can be generated
    wire [4:0]     in_si = {pesi, wsi, ssi, esi, nsi};
    wire [5*P-1:0] in_di = {pedi, wdi, sdi, edi, ndi};
    wire [4:0]     in_ri;
    assign {peri, wri, sri, eri, nri} = in_ri;

    wire [4:0]     out_ro = {pero, wro, sro, ero, nro};
    wire [4:0]     out_so;
    wire [5*P-1:0] out_do;
    assign {peso, wso, sso, eso, nso} = out_so;
    assign {pedo, wdo, sdo, edo, ndo} = out_do;

    // in_req[i*5 + o]  : input i requests output o
    // out_gnt[o*5 + i] : output o grants input i
    wire [24:0]    in_req;
    wire [24:0]    out_gnt;
    wire [5*P-1:0] in_pkt;
    wire [4:0]     in_gnt;

    genvar i, o;

    generate
        for (i = 0; i < 5; i = i + 1) begin : g_input_port
            router_input_port #(
                .PACKET_SIZE (P),
                .X           (X),
                .Y           (Y)
            ) u_input_port (
                .clk      (clk),
                .reset    (reset),
                .polarity (polarity),
                .si       (in_si[i]),
                .ri       (in_ri[i]),
                .di       (in_di[i*P +: P]),
                .req      (in_req[i*5 +: 5]),
                .pkt_out  (in_pkt[i*P +: P]),
                .gnt      (in_gnt[i])
            );

            // an input only requests one output, so at most one grant
            assign in_gnt[i] = out_gnt[0*5 + i] | out_gnt[1*5 + i]
                             | out_gnt[2*5 + i] | out_gnt[3*5 + i]
                             | out_gnt[4*5 + i];
        end
    endgenerate

    // every output sees all 5 inputs; turns that XY never makes just stay 0.
    // keeps one output module for all ports (lecture 9: reuse modules)
    generate
        for (o = 0; o < 5; o = o + 1) begin : g_output_port
            wire [4:0] req_to_output = {in_req[4*5 + o], in_req[3*5 + o],
                                        in_req[2*5 + o], in_req[1*5 + o],
                                        in_req[0*5 + o]};

            router_output_port #(
                .PACKET_SIZE (P),
                .IS_PE_PORT  (o == 4)
            ) u_output_port (
                .clk      (clk),
                .reset    (reset),
                .polarity (polarity),
                .req      (req_to_output),
                .pkt_in   (in_pkt),
                .gnt      (out_gnt[o*5 +: 5]),
                .so       (out_so[o]),
                .ro       (out_ro[o]),
                .dout     (out_do[o*P +: P])
            );
        end
    endgenerate

endmodule
