////////////////////////////////////////////////////////////////////////////
// Cardinal Network Interface Component - top-level module (EE577B Phase 3)
//
// DO NOT CHANGE THE MODULE NAME OR THE PORT LIST BELOW.
// The NIC grading testbench instantiates cardinal_nic by these exact port
// names (Figure 2 and Table 1 of the corrected NIC specification). The
// write enable is named nicWrEn, as in the corrected specification and in
// the Phase 3 handout; if your Project 1 NIC uses nicEnWr,
// rename the port.
//
// Register map (Table 2), selected by addr[0:1]:
//   00  input channel buffer        read only; a read empties the buffer
//   01  input channel status        read only
//   10  output channel buffer       write only
//   11  output channel status       read only
// Unsupported accesses are ignored. A store to an occupied output buffer is
// ignored. A status read returns the bit on d_out[63], d_out[0:62] = 0.
//
// Timing:
//   * Processor side: addr, d_in, nicEn and nicWrEn are sampled at the
//     rising clock edge; the selected register appears on d_out after that
//     edge (like the data memory). d_out is 0 after an edge at which nicEn
//     was 0.
//   * Network input channel: when net_si is 1 at a rising edge, net_di is
//     latched into the input buffer and net_ri (buffer empty) drops.
//   * Network output channel: the router samples net_so and net_do at
//     rising edges. A packet is taken at an edge where net_so = 1; at that
//     edge net_ro must be 1 and net_polarity must be ~vc (vc = bit 0 of
//     the packet; specification Figure 3, the phase in which the mesh
//     transfers that VC). This is the opposite of the Project 1 NIC
//     testbench rule. net_so may be registered (decided at the previous
//     edge, where the sampled polarity equals vc) or combinational.
//     Release the buffer only at an edge where net_so and net_ro are both
//     1 (the router accepted the packet); otherwise keep it and offer it
//     again.
//   * Reset (synchronous, active high): both buffers empty, both status
//     registers 0, net_so = 0, net_ri = 1, d_out = 0.
//
// Bit numbering: Phase 3 uses the Phase 2 processor convention, [0:63]
// with bit 0 the MSB (vc bit) and bit 63 the LSB (status bit on d_out).
// Project 1 declared the same ports as [63:0]. You may keep [63:0] and
// [1:0] declarations in this module: ports connect by name, MSB to MSB,
// so your Project 1 code (d_in[63] = vc, addr[1] = high address bit)
// stays right. Do not mix: a module declared [0:63] must use d_in[0] for
// the vc bit and addr[0] for the high address bit.
////////////////////////////////////////////////////////////////////////////
module cardinal_nic (
    input         clk,          // rising-edge clock
    input         reset,        // synchronous, active high
    // processor side
    input  [0:1]  addr,         // register select (Table 2)
    input  [0:63] d_in,         // packet from the processor
    output [0:63] d_out,        // register content to the processor
    input         nicEn,        // NIC enable
    input         nicWrEn,      // NIC write enable
    // router side, network input channel (router -> processor)
    input         net_si,       // router sends a packet
    output        net_ri,       // input channel buffer is empty
    input  [0:63] net_di,       // packet from the router
    // router side, network output channel (processor -> router)
    output        net_so,       // NIC sends a packet
    input         net_ro,       // router can accept a packet
    output [0:63] net_do,       // packet to the router
    input         net_polarity  // polarity of the connected router
);

    localparam [0:1] IN_BUFFER      = 2'b00,
                     IN_STATUS_REG  = 2'b01,
                     OUT_BUFFER     = 2'b10,
                     OUT_STATUS_REG = 2'b11;

    localparam VC_BIT = 0;      // vc is bit 0 (MSB) of a packet in [0:63]

    reg [0:63] buffer_in, buffer_out;
    reg        status_channel_in, status_channel_out;  // 1 = buffer has a packet
    reg [0:63] d_out_reg;

    //------ Processor ------
    wire proc_wr = nicEn &&  nicWrEn;
    wire proc_rd = nicEn && !nicWrEn;

    //------ NIC -> Processor ------
    wire poll_in_status  = proc_rd && (addr == IN_STATUS_REG);
    wire read_in_buffer  = proc_rd && (addr == IN_BUFFER);
    wire poll_out_status = proc_rd && (addr == OUT_STATUS_REG);

    //------ Processor -> NIC ------
    // only a store to 10 with an empty output buffer is taken.
    // stores to 00 / 01 / 11 are ignored
    wire write_out_buffer = proc_wr && (addr == OUT_BUFFER) && !status_channel_out;

    //------ NIC -> Network ------
    // VC1 goes out at an edge where polarity = 0, VC0 where polarity = 1
    // (mesh rule, spec Figure 3). net_so already has net_ro in it, so the
    // buffer is freed only at an edge where the router really takes it.
    wire vc_match = (buffer_out[VC_BIT] != net_polarity);
    assign net_do = buffer_out;
    assign net_so = net_ro && status_channel_out && vc_match;

    //------ Network -> NIC ------
    assign net_ri = ~status_channel_in;

    assign d_out = d_out_reg;

    always @(posedge clk) begin
        if (reset) begin
            buffer_in          <= 64'd0;
            status_channel_in  <= 1'b0;
            buffer_out         <= 64'd0;
            status_channel_out <= 1'b0;
            d_out_reg          <= 64'd0;
        end else begin
            //----- processor reads (d_out valid the cycle after nicEn) -----
            if (poll_in_status)
                d_out_reg <= {63'd0, status_channel_in};
            else if (poll_out_status)
                d_out_reg <= {63'd0, status_channel_out};
            else if (read_in_buffer)
                d_out_reg <= buffer_in;
            else
                d_out_reg <= 64'd0;

            // a load from 00 empties the input buffer
            if (read_in_buffer)
                status_channel_in <= 1'b0;

            //----- processor writes the output buffer -----
            if (write_out_buffer) begin
                buffer_out         <= d_in;
                status_channel_out <= 1'b1;
            end
            //----- router took the packet -----
            if (net_so)
                status_channel_out <= 1'b0;

            //----- router sends a packet in (only while net_ri = 1) -----
            if (net_si && !status_channel_in) begin
                buffer_in         <= net_di;
                status_channel_in <= 1'b1;
            end
        end
    end

endmodule
