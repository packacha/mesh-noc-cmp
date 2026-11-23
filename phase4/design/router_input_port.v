// Router input channel: one 64-bit buffer per VC + XY route decode.
// Same module used for N, E, S, W and PE inputs.
module router_input_port #(
    parameter PACKET_SIZE = 64,
    parameter X           = 0,
    parameter Y           = 0
) (
    input                    clk,
    input                    reset,
    input                    polarity,

    input                    si,
    output                   ri,
    input  [PACKET_SIZE-1:0] di,

    output [4:0]             req,       // one-hot {PE, W, S, E, N}
    output [PACKET_SIZE-1:0] pkt_out,
    input                    gnt
);

    localparam [4:0] REQ_N  = 5'b00001;
    localparam [4:0] REQ_E  = 5'b00010;
    localparam [4:0] REQ_S  = 5'b00100;
    localparam [4:0] REQ_W  = 5'b01000;
    localparam [4:0] REQ_PE = 5'b10000;

    localparam [1:0] MY_X = X;
    localparam [1:0] MY_Y = Y;

    reg [PACKET_SIZE-1:0] vc0_buffer;
    reg [PACKET_SIZE-1:0] vc1_buffer;
    reg                   vc0_full;
    reg                   vc1_full;

    // VC multiplexing: VC = polarity is forwarded inside the router,
    // VC = ~polarity is transferred on the channel (VC1 when polarity = 0)
    wire internal_vc      = polarity;
    wire external_vc      = ~polarity;

    wire external_vc_full = external_vc ? vc1_full : vc0_full;
    wire internal_vc_full = internal_vc ? vc1_full : vc0_full;

    // ri only shows whether the buffer for this phase is empty
    assign ri = ~external_vc_full;

    // sender only asserts si when ri = 1, so si alone writes the buffer
    wire accept_packet = si;

    // route is decoded the cycle after the packet is latched
    assign pkt_out = internal_vc ? vc1_buffer : vc0_buffer;

    // destination field positions from the TA packet format
    wire [1:0] dest_x = pkt_out[PACKET_SIZE-3:PACKET_SIZE-4];
    wire [1:0] dest_y = pkt_out[PACKET_SIZE-5:PACKET_SIZE-6];

    // XY routing: x first, then y. y increases downward, so larger y = south
    reg  [4:0] route;
    always @(*) begin
        if (dest_x > MY_X)
            route = REQ_E;
        else if (dest_x < MY_X)
            route = REQ_W;
        else if (dest_y > MY_Y)
            route = REQ_S;
        else if (dest_y < MY_Y)
            route = REQ_N;
        else
            route = REQ_PE;
    end

    assign req = internal_vc_full ? route : 5'b00000;

    // write goes to the external VC and clear comes from the internal VC,
    // so they are never on the same buffer in one cycle
    wire write_vc0 = accept_packet & (external_vc == 1'b0);
    wire write_vc1 = accept_packet & (external_vc == 1'b1);
    wire clear_vc0 = gnt           & (internal_vc == 1'b0);
    wire clear_vc1 = gnt           & (internal_vc == 1'b1);

    always @(posedge clk) begin
        if (reset) begin
            vc0_buffer <= {PACKET_SIZE{1'b0}};
            vc1_buffer <= {PACKET_SIZE{1'b0}};
            vc0_full   <= 1'b0;
            vc1_full   <= 1'b0;
        end else begin
            // latch data directly, no processing on the input side
            if (write_vc0) begin
                vc0_buffer <= di;
                vc0_full   <= 1'b1;
            end else if (clear_vc0) begin
                vc0_full   <= 1'b0;
            end

            if (write_vc1) begin
                vc1_buffer <= di;
                vc1_full   <= 1'b1;
            end else if (clear_vc1) begin
                vc1_full   <= 1'b0;
            end
        end
    end

endmodule
