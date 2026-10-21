// Router output channel: one 64-bit buffer per VC, one arbiter per VC,
// send/ready handshake. Same module used for all 5 outputs.
module router_output_port #(
    parameter PACKET_SIZE = 64,
    parameter IS_PE_PORT  = 0
) (
    input                      clk,
    input                      reset,
    input                      polarity,

    input  [4:0]               req,     // req[i] from input port i
    input  [5*PACKET_SIZE-1:0] pkt_in,  // packet of input i at [i*P +: P]
    output [4:0]               gnt,

    output                     so,
    input                      ro,
    output [PACKET_SIZE-1:0]   dout
);

    localparam P = PACKET_SIZE;

    reg [P-1:0] vc0_buffer;
    reg [P-1:0] vc1_buffer;
    reg         vc0_full;
    reg         vc1_full;

    wire internal_vc      = polarity;
    wire external_vc      = ~polarity;
    wire external_vc_full = external_vc ? vc1_full : vc0_full;

    // separate arbiter per VC so each VC keeps its own priority
    wire [4:0] gnt_vc0;
    wire [4:0] gnt_vc1;

    rr_arbiter #(.N(5)) u_arbiter_vc0 (
        .clk      (clk),
        .reset    (reset),
        .enable   (internal_vc == 1'b0),
        .grant_ok (~vc0_full),          // only grant into an empty buffer
        .req      (req),
        .grant    (gnt_vc0)
    );

    rr_arbiter #(.N(5)) u_arbiter_vc1 (
        .clk      (clk),
        .reset    (reset),
        .enable   (internal_vc == 1'b1),
        .grant_ok (~vc1_full),
        .req      (req),
        .grant    (gnt_vc1)
    );

    assign gnt = gnt_vc0 | gnt_vc1;
    wire   packet_granted = |gnt;

    // AND-OR mux to select the granted packet
    wire [P-1:0] granted_packet =
          ({P{gnt[0]}} & pkt_in[0*P +: P])
        | ({P{gnt[1]}} & pkt_in[1*P +: P])
        | ({P{gnt[2]}} & pkt_in[2*P +: P])
        | ({P{gnt[3]}} & pkt_in[3*P +: P])
        | ({P{gnt[4]}} & pkt_in[4*P +: P]);

    // hop field [P-9:P-16] shifted at each hop like the ring router.
    // TA rules say hop is not checked, PE output leaves it as is
    wire [P-1:0] packet_hop_shifted = {granted_packet[P-1:P-8],
                                       1'b0,
                                       granted_packet[P-9:P-15],
                                       granted_packet[P-17:0]};

    wire [P-1:0] next_packet = (IS_PE_PORT != 0) ? granted_packet
                                                 : packet_hop_shifted;

    // Mealy: so must be 0 at any edge where ro = 0 (TA rule), so it is
    // generated combinationally from ro instead of a register
    assign so   = external_vc_full & ro;
    assign dout = external_vc ? vc1_buffer : vc0_buffer;

    // buffer is emptied at the edge where so = 1, otherwise the same
    // packet would be sent again
    wire write_vc0 = packet_granted & (internal_vc == 1'b0);
    wire write_vc1 = packet_granted & (internal_vc == 1'b1);
    wire sent_vc0  = so             & (external_vc == 1'b0);
    wire sent_vc1  = so             & (external_vc == 1'b1);

    always @(posedge clk) begin
        if (reset) begin
            vc0_buffer <= {P{1'b0}};
            vc1_buffer <= {P{1'b0}};
            vc0_full   <= 1'b0;
            vc1_full   <= 1'b0;
        end else begin
            if (write_vc0) begin
                vc0_buffer <= next_packet;
                vc0_full   <= 1'b1;
            end else if (sent_vc0) begin
                vc0_full   <= 1'b0;
            end

            if (write_vc1) begin
                vc1_buffer <= next_packet;
                vc1_full   <= 1'b1;
            end else if (sent_vc1) begin
                vc1_full   <= 1'b0;
            end
        end
    end

endmodule
