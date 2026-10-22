module cardinal_nic (
    input               clk, reset,
    input      [1:0]    addr,
    input      [63:0]   d_in,
    output reg [63:0]   d_out,
    input               nicEn, nicEnWr,
    input               net_si, //handshake signal from network: take packet
    output              net_ri, //handshake signal to network: ready to recieve packet
    input      [63:0]   net_di,
    output              net_so, //handshake signal to network: sending packet out
    input               net_ro, //handshake signal from network: ready for packet out
    output     [63:0]   net_do,
    input               net_polarity

);
localparam [1:0]    IN_BUFFER = 2'b00,
                    IN_STATUS_REG = 2'b01,
                    OUT_BUFFER = 2'b10,
                    OUT_STATUS_REG = 2'b11;

localparam VC_BIT = 63; //VC is the MSB of the packet (TA rules, packet format)

reg [63:0] buffer_in, buffer_out;
reg status_channel_in, status_channel_out; //empty or has data

//------Processor------
wire proc_wr = nicEn && nicEnWr;
wire proc_rd = nicEn && !nicEnWr;

//------Direction: NIC->Processor------
wire poll_in_status = proc_rd && (addr == IN_STATUS_REG);
wire read_in_buffer = proc_rd && (addr == IN_BUFFER) && status_channel_in;
wire poll_out_status = proc_rd && (addr == OUT_STATUS_REG);

//------Direction: Processor->NIC------
wire write_out_buffer = proc_wr && (addr == OUT_BUFFER) && !status_channel_out;

//------Direction: NIC->Network------
wire vc_match = (buffer_out[VC_BIT] != net_polarity); //VC1 goes out when polarity = 0, VC0 when polarity = 1
assign net_do = buffer_out;
assign net_so = (net_ro && status_channel_out && vc_match);

//------Direction: Network->NIC------
assign net_ri = ~status_channel_in;


always @(posedge clk) begin
    if (reset) begin
        buffer_in <= 64'd0;
        status_channel_in <= 1'b0;
        buffer_out <= 64'd0;
        status_channel_out <= 1'b0;
        d_out <= 64'd0;
    end else begin
        //----- Processor Reads: d_out-----
        if (poll_in_status) begin
            d_out <= {63'd0, status_channel_in};
        end else if (poll_out_status) begin
            d_out <= {63'd0, status_channel_out};
        end else if (read_in_buffer) begin
            d_out <= buffer_in;
            status_channel_in <= 1'b0;
        end else begin
            d_out <= 64'd0;
        end

        //----- Processor writes: buffer_out-----
        if (write_out_buffer) begin
            buffer_out <= d_in;
            status_channel_out <= 1'b1;
        end
        //----- NIC reads: net_do (not a register)-----
        if (net_so) begin
            status_channel_out <= 1'b0;
        end

        //----- NIC writes: buffer_in-----
        if (net_si && !status_channel_in) begin
            buffer_in <= net_di;
            status_channel_in <= 1'b1;
        end
    end
end

endmodule