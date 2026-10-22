// Gather testbench for gold_mesh_4x4 (lecture 9).
// Phase k: every node except k sends one packet to node k. Phase k starts
// only after the last packet of phase k-1 has arrived at node k-1.
// Logs: gather_phase<k>.res for node k, start_end_time.out for phase times.
// Packet: TA format, source = sender node, payload = destination node
// (lecture 9 recipe). VC: nodes 0-7 inject on VC0, nodes 8-15 on VC1.
// 250 MHz clock, reset released on negedge, inputs change on negedge,
// pero always 1 (PE never blocks).
`timescale 1ns/10ps

module tb_gold_mesh_4x4;

    parameter P = 64;

    reg             clk;
    reg             reset;
    reg  [15:0]     pesi_v;
    wire [15:0]     peri_v;
    reg  [16*P-1:0] pedi_v;
    wire [15:0]     peso_v;
    reg  [15:0]     pero_v;
    wire [16*P-1:0] pedo_v;
    wire [15:0]     polarity_v;

    gold_mesh_4x4 #(.PACKET_SIZE(P)) dut (
        .clk              (clk),
        .reset            (reset),
        .node0_pesi       (pesi_v[0]),
        .node0_peri       (peri_v[0]),
        .node0_pedi       (pedi_v[0*P +: P]),
        .node0_peso       (peso_v[0]),
        .node0_pero       (pero_v[0]),
        .node0_pedo       (pedo_v[0*P +: P]),
        .node0_polarity   (polarity_v[0]),
        .node1_pesi       (pesi_v[1]),
        .node1_peri       (peri_v[1]),
        .node1_pedi       (pedi_v[1*P +: P]),
        .node1_peso       (peso_v[1]),
        .node1_pero       (pero_v[1]),
        .node1_pedo       (pedo_v[1*P +: P]),
        .node1_polarity   (polarity_v[1]),
        .node2_pesi       (pesi_v[2]),
        .node2_peri       (peri_v[2]),
        .node2_pedi       (pedi_v[2*P +: P]),
        .node2_peso       (peso_v[2]),
        .node2_pero       (pero_v[2]),
        .node2_pedo       (pedo_v[2*P +: P]),
        .node2_polarity   (polarity_v[2]),
        .node3_pesi       (pesi_v[3]),
        .node3_peri       (peri_v[3]),
        .node3_pedi       (pedi_v[3*P +: P]),
        .node3_peso       (peso_v[3]),
        .node3_pero       (pero_v[3]),
        .node3_pedo       (pedo_v[3*P +: P]),
        .node3_polarity   (polarity_v[3]),
        .node4_pesi       (pesi_v[4]),
        .node4_peri       (peri_v[4]),
        .node4_pedi       (pedi_v[4*P +: P]),
        .node4_peso       (peso_v[4]),
        .node4_pero       (pero_v[4]),
        .node4_pedo       (pedo_v[4*P +: P]),
        .node4_polarity   (polarity_v[4]),
        .node5_pesi       (pesi_v[5]),
        .node5_peri       (peri_v[5]),
        .node5_pedi       (pedi_v[5*P +: P]),
        .node5_peso       (peso_v[5]),
        .node5_pero       (pero_v[5]),
        .node5_pedo       (pedo_v[5*P +: P]),
        .node5_polarity   (polarity_v[5]),
        .node6_pesi       (pesi_v[6]),
        .node6_peri       (peri_v[6]),
        .node6_pedi       (pedi_v[6*P +: P]),
        .node6_peso       (peso_v[6]),
        .node6_pero       (pero_v[6]),
        .node6_pedo       (pedo_v[6*P +: P]),
        .node6_polarity   (polarity_v[6]),
        .node7_pesi       (pesi_v[7]),
        .node7_peri       (peri_v[7]),
        .node7_pedi       (pedi_v[7*P +: P]),
        .node7_peso       (peso_v[7]),
        .node7_pero       (pero_v[7]),
        .node7_pedo       (pedo_v[7*P +: P]),
        .node7_polarity   (polarity_v[7]),
        .node8_pesi       (pesi_v[8]),
        .node8_peri       (peri_v[8]),
        .node8_pedi       (pedi_v[8*P +: P]),
        .node8_peso       (peso_v[8]),
        .node8_pero       (pero_v[8]),
        .node8_pedo       (pedo_v[8*P +: P]),
        .node8_polarity   (polarity_v[8]),
        .node9_pesi       (pesi_v[9]),
        .node9_peri       (peri_v[9]),
        .node9_pedi       (pedi_v[9*P +: P]),
        .node9_peso       (peso_v[9]),
        .node9_pero       (pero_v[9]),
        .node9_pedo       (pedo_v[9*P +: P]),
        .node9_polarity   (polarity_v[9]),
        .node10_pesi       (pesi_v[10]),
        .node10_peri       (peri_v[10]),
        .node10_pedi       (pedi_v[10*P +: P]),
        .node10_peso       (peso_v[10]),
        .node10_pero       (pero_v[10]),
        .node10_pedo       (pedo_v[10*P +: P]),
        .node10_polarity   (polarity_v[10]),
        .node11_pesi       (pesi_v[11]),
        .node11_peri       (peri_v[11]),
        .node11_pedi       (pedi_v[11*P +: P]),
        .node11_peso       (peso_v[11]),
        .node11_pero       (pero_v[11]),
        .node11_pedo       (pedo_v[11*P +: P]),
        .node11_polarity   (polarity_v[11]),
        .node12_pesi       (pesi_v[12]),
        .node12_peri       (peri_v[12]),
        .node12_pedi       (pedi_v[12*P +: P]),
        .node12_peso       (peso_v[12]),
        .node12_pero       (pero_v[12]),
        .node12_pedo       (pedo_v[12*P +: P]),
        .node12_polarity   (polarity_v[12]),
        .node13_pesi       (pesi_v[13]),
        .node13_peri       (peri_v[13]),
        .node13_pedi       (pedi_v[13*P +: P]),
        .node13_peso       (peso_v[13]),
        .node13_pero       (pero_v[13]),
        .node13_pedo       (pedo_v[13*P +: P]),
        .node13_polarity   (polarity_v[13]),
        .node14_pesi       (pesi_v[14]),
        .node14_peri       (peri_v[14]),
        .node14_pedi       (pedi_v[14*P +: P]),
        .node14_peso       (peso_v[14]),
        .node14_pero       (pero_v[14]),
        .node14_pedo       (pedo_v[14*P +: P]),
        .node14_polarity   (polarity_v[14]),
        .node15_pesi       (pesi_v[15]),
        .node15_peri       (peri_v[15]),
        .node15_pedi       (pedi_v[15*P +: P]),
        .node15_peso       (peso_v[15]),
        .node15_pero       (pero_v[15]),
        .node15_pedo       (pedo_v[15*P +: P]),
        .node15_polarity   (polarity_v[15])
    );

    // 4 ns clock (250 MHz)
    initial clk = 1'b0;
    always #2 clk = ~clk;

    integer phase;
    integer received;               // packets of the current phase received
    reg [15:0] source_seen;         // sources already received this phase
    time    last_arrival;
    time    phase_start;
    integer errors;
    integer total_received;

    integer res_file [0:15];
    integer time_file;
    reg [8*32:1] file_name;

    // packet waiting to be injected at each node
    reg [15:0]  pending;
    reg [P-1:0] pending_packet [0:15];

    // VC of each source node
    function vc_of_node;
        input integer node;
        begin
            vc_of_node = (node >= 8);
        end
    endfunction

    // packet format from the TA rules
    function [63:0] make_packet;
        input integer source;
        input integer dest;
        reg   [1:0]   dest_x, dest_y, source_x, source_y;
        reg   [3:0]   hops;
        reg   [7:0]   hop_field;
        begin
            dest_x    = dest % 4;
            dest_y    = dest / 4;
            source_x  = source % 4;
            source_y  = source / 4;
            hops      = ((dest_x > source_x) ? dest_x - source_x : source_x - dest_x)
                      + ((dest_y > source_y) ? dest_y - source_y : source_y - dest_y);
            hop_field = (8'h01 << hops) - 8'h01;
            make_packet = {vc_of_node(source), 1'b0, dest_x, dest_y, 2'b00,
                           hop_field, source[15:0], dest[31:0]};
        end
    endfunction

    // inject on negedge when peri = 1 and the packet VC matches the phase of
    // the next edge (VC1 when polarity = 0, VC0 when polarity = 1)
    integer drive_node;

    always @(negedge clk) begin
        for (drive_node = 0; drive_node < 16; drive_node = drive_node + 1) begin
            if (!reset && pending[drive_node] && peri_v[drive_node] &&
                (pending_packet[drive_node][P-1] == ~polarity_v[drive_node])) begin
                pesi_v[drive_node]          <= 1'b1;
                pedi_v[drive_node*P +: P]   <= pending_packet[drive_node];
                pending[drive_node]         <= 1'b0;
            end else begin
                pesi_v[drive_node]          <= 1'b0;
                pedi_v[drive_node*P +: P]   <= {P{1'b0}};
            end
        end
    end

    // log and check each arriving packet at posedge (only when peso = 1)
    integer monitor_node;
    integer source;
    reg [P-1:0] packet;
    reg [P-1:0] expected;

    always @(posedge clk) begin
        if (!reset) begin
            for (monitor_node = 0; monitor_node < 16; monitor_node = monitor_node + 1) begin
                if (peso_v[monitor_node] !== 1'b0 && peso_v[monitor_node] !== 1'b1) begin
                    errors = errors + 1;
                    $display("ERROR %0d: node%0d peso is X/Z", $time, monitor_node);
                end else if (peso_v[monitor_node]) begin
                    packet = pedo_v[monitor_node*P +: P];
                    source = packet[47:32];

                    $fdisplay(res_file[monitor_node],
                              "Phase=%0d, Time=%0d, Destination=%0d, Source=%0d, Packet Value=%h",
                              phase, $time, monitor_node, source, packet);

                    // checks: right node, all bits except hop unchanged,
                    // no duplicate, VC phase rule
                    expected = make_packet(source, phase);
                    if (monitor_node != phase) begin
                        errors = errors + 1;
                        $display("ERROR %0d: packet %h arrived at node%0d during phase %0d",
                                 $time, packet, monitor_node, phase);
                    end
                    if ({packet[63:56], packet[47:0]} !== {expected[63:56], expected[47:0]}) begin
                        errors = errors + 1;
                        $display("ERROR %0d: node%0d got %h, expected %h (hop ignored)",
                                 $time, monitor_node, packet, expected);
                    end
                    if (source > 15 || source == phase || source_seen[source]) begin
                        errors = errors + 1;
                        $display("ERROR %0d: node%0d unexpected or duplicate source %0d",
                                 $time, monitor_node, source);
                    end else begin
                        source_seen[source] = 1'b1;
                    end
                    if (packet[P-1] !== ~polarity_v[monitor_node]) begin
                        errors = errors + 1;
                        $display("ERROR %0d: node%0d VC%0d delivered in the wrong phase",
                                 $time, monitor_node, packet[P-1]);
                    end

                    received       = received + 1;
                    total_received = total_received + 1;
                    last_arrival   = $time;
                end
            end
        end
    end

    integer node;

    initial begin
        reset          = 1'b1;
        pesi_v         = 16'h0000;
        pedi_v         = {16*P{1'b0}};
        pero_v         = 16'hFFFF;
        pending        = 16'h0000;
        phase          = 0;
        received       = 0;
        source_seen    = 16'h0000;
        errors         = 0;
        total_received = 0;

        for (node = 0; node < 16; node = node + 1) begin
            $sformat(file_name, "gather_phase%0d.res", node);
            res_file[node] = $fopen(file_name);
        end
        time_file = $fopen("start_end_time.out");

        repeat (4) @(posedge clk);
        @(negedge clk) reset = 1'b0;

        for (phase = 0; phase < 16; phase = phase + 1) begin
            // phase starts the cycle after reset / after the previous phase
            @(posedge clk);
            phase_start = $time;
            #1;
            received    = 0;
            source_seen = 16'h0000;
            for (node = 0; node < 16; node = node + 1) begin
                if (node != phase) begin
                    pending_packet[node] = make_packet(node, phase);
                    pending[node]        = 1'b1;
                end
            end

            wait (received == 15);
            $fdisplay(time_file, "Phase=%0d, Start Time=%0d, End Time=%0d",
                      phase, phase_start, last_arrival);
            $display("phase %0d done: start %0d ns, end %0d ns", phase, phase_start, last_arrival);
        end

        for (node = 0; node < 16; node = node + 1)
            $fclose(res_file[node]);
        $fclose(time_file);

        $display("==================================================");
        $display("packets received: %0d (expected 240)", total_received);
        if (errors == 0 && total_received == 240)
            $display("tb_gold_mesh_4x4: PASSED");
        else
            $display("tb_gold_mesh_4x4: FAILED  (%0d errors)", errors);
        $display("==================================================");
        $finish;
    end

    // stop the run if packets get stuck
    initial begin
        #200000;
        $display("ERROR: timeout in phase %0d, %0d of 15 packets received", phase, received);
        $display("tb_gold_mesh_4x4: FAILED");
        $finish;
    end

endmodule
