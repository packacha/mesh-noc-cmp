// Module level testbench for gold_router (router at x=1, y=1 = node 5).
// The testbench acts as the 4 neighbors and the PE.
// Tests follow lecture 9 / phase 1 guide:
//   T1 reset
//   T2 routing + hop update, every XY turn on VC0 and VC1
//   T3 VC multiplexing (VC0/VC1 alternate every cycle)
//   T4 handshake with blocking (Figure 5)
//   T5 arbitration: every output, all possible requesters at once,
//      priority change after contention, separate priority per VC
//   T6 exhaustive arbitration: every output, both VCs, every set of 2 or
//      more legal requesters, each set repeated so every member of the set
//      starts once as highest priority
//   T7 blocking on every output, both VCs
//   T8 random stress: random legal traffic on all inputs, random ro
// 250 MHz clock, reset released on negedge, inputs change on negedge.
`timescale 1ns/10ps

module tb_gold_router;

    parameter P = 64;

    localparam P_N  = 0;
    localparam P_E  = 1;
    localparam P_S  = 2;
    localparam P_W  = 3;
    localparam P_PE = 4;

    localparam [1:0] RTR_X = 2'd1;
    localparam [1:0] RTR_Y = 2'd1;

    localparam MAX_PACKETS   = 8192;
    localparam LOG_DEPTH     = 8192;
    localparam STRESS_COUNT  = 2000;

    // ports packed as 0=N 1=E 2=S 3=W 4=PE
    reg            clk;
    reg            reset;
    reg  [4:0]     si_v;
    wire [4:0]     ri_v;
    reg  [5*P-1:0] di_v;
    wire [4:0]     so_v;
    reg  [4:0]     ro_v;
    wire [5*P-1:0] do_v;
    wire           polarity;

    gold_router #(
        .PACKET_SIZE (P),
        .X           (1),
        .Y           (1)
    ) dut (
        .clk      (clk),
        .reset    (reset),
        .polarity (polarity),

        .nsi  (si_v[P_N]),  .nri  (ri_v[P_N]),  .ndi  (di_v[P_N*P +: P]),
        .nso  (so_v[P_N]),  .nro  (ro_v[P_N]),  .ndo  (do_v[P_N*P +: P]),

        .esi  (si_v[P_E]),  .eri  (ri_v[P_E]),  .edi  (di_v[P_E*P +: P]),
        .eso  (so_v[P_E]),  .ero  (ro_v[P_E]),  .edo  (do_v[P_E*P +: P]),

        .ssi  (si_v[P_S]),  .sri  (ri_v[P_S]),  .sdi  (di_v[P_S*P +: P]),
        .sso  (so_v[P_S]),  .sro  (ro_v[P_S]),  .sdo  (do_v[P_S*P +: P]),

        .wsi  (si_v[P_W]),  .wri  (ri_v[P_W]),  .wdi  (di_v[P_W*P +: P]),
        .wso  (so_v[P_W]),  .wro  (ro_v[P_W]),  .wdo  (do_v[P_W*P +: P]),

        .pesi (si_v[P_PE]), .peri (ri_v[P_PE]), .pedi (di_v[P_PE*P +: P]),
        .peso (so_v[P_PE]), .pero (ro_v[P_PE]), .pedo (do_v[P_PE*P +: P])
    );

    // 4 ns clock (250 MHz)
    initial clk = 1'b0;
    always #2 clk = ~clk;

    // expected results, indexed by packet id (= payload)
    reg [P-1:0] expected_packet [0:MAX_PACKETS-1];
    reg [2:0]   expected_port   [0:MAX_PACKETS-1];
    reg [2:0]   injected_port   [0:MAX_PACKETS-1];
    reg         in_flight       [0:MAX_PACKETS-1];
    reg         check_latency   [0:MAX_PACKETS-1];
    time        capture_time    [0:MAX_PACKETS-1];

    integer next_id;
    integer outstanding;
    integer delivered;
    integer errors;

    // arrival order at each output (used for arbitration checks)
    reg [2:0] arrival_source [0:5*LOG_DEPTH-1];
    integer   arrival_id     [0:5*LOG_DEPTH-1];
    integer   arrival_count  [0:4];

    // packet waiting to be driven on each input
    reg [4:0]   pending_valid;
    reg [P-1:0] pending_packet [0:4];
    integer     pending_id     [0:4];

    // expected arbiter priority, index out*2 + vc
    integer model_priority [0:9];

    reg     quiet;                  // 1 = do not print every delivered packet
    reg     stress_mode;            // 1 = ro driven randomly (T8)
    integer seed;
    integer initial_seed;

    // T8+ ordering: last delivered id per (input, VC, output) flow
    integer last_flow_id [0:49];    // index in*10 + vc*5 + out

    // T10: packets that were inside the router when reset hit
    reg     discarded    [0:MAX_PACKETS-1];
    integer stale_count;

    // T9: per-VC ro hold
    reg     vc_hold_active;
    integer vc_hold_port;
    reg     vc_hold_vc;

    function [8*2:1] port_name;
        input integer index;
        begin
            case (index)
                P_N:     port_name = "N ";
                P_E:     port_name = "E ";
                P_S:     port_name = "S ";
                P_W:     port_name = "W ";
                P_PE:    port_name = "PE";
                default: port_name = "--";
            endcase
        end
    endfunction

    // node on the other side of each input port
    function [1:0] source_x;
        input integer port;
        begin
            case (port)
                P_E:     source_x = 2'd2;
                P_W:     source_x = 2'd0;
                default: source_x = 2'd1;
            endcase
        end
    endfunction

    function [1:0] source_y;
        input integer port;
        begin
            case (port)
                P_N:     source_y = 2'd0;
                P_S:     source_y = 2'd2;
                default: source_y = 2'd1;
            endcase
        end
    endfunction

    function [3:0] distance;
        input [1:0] a;
        input [1:0] b;
        begin
            distance = (a > b) ? (a - b) : (b - a);
        end
    endfunction

    // packet format from the TA rules
    function [63:0] make_packet;
        input        vc;
        input [1:0]  dest_x;
        input [1:0]  dest_y;
        input [3:0]  hops;
        input [15:0] source;
        input [31:0] packet_id;
        reg   [7:0]  hop_field;
        begin
            hop_field   = (8'h01 << hops) - 8'h01;
            make_packet = {vc, 1'b0, dest_x, dest_y, 2'b00, hop_field, source, packet_id};
        end
    endfunction

    function [63:0] shift_hop;
        input [63:0] packet;
        begin
            shift_hop = {packet[63:56], 1'b0, packet[55:49], packet[47:0]};
        end
    endfunction

    // expected XY output for the router at (1,1)
    function [2:0] reference_route;
        input [1:0] dest_x;
        input [1:0] dest_y;
        begin
            if (dest_x != RTR_X)
                reference_route = (dest_x > RTR_X) ? P_E : P_W;
            else if (dest_y != RTR_Y)
                reference_route = (dest_y > RTR_Y) ? P_S : P_N;
            else
                reference_route = P_PE;
        end
    endfunction

    function integer count_ones;
        input [4:0] vector;
        integer b;
        begin
            count_ones = 0;
            for (b = 0; b < 5; b = b + 1)
                if (vector[b]) count_ones = count_ones + 1;
        end
    endfunction

    // first requester at or after "highest" in circular order
    function integer model_pick;
        input [4:0]   requests;
        input integer highest;
        integer step;
        integer candidate;
        begin
            model_pick = -1;
            for (step = 4; step >= 0; step = step - 1) begin
                candidate = (highest + step) % 5;
                if (requests[candidate]) model_pick = candidate;
            end
        end
    endfunction

    // drive a pending packet on negedge when ri = 1 and its VC matches the
    // phase of the next edge (VC1 when polarity = 0, VC0 when polarity = 1)
    integer drive_port;

    always @(negedge clk) begin
        for (drive_port = 0; drive_port < 5; drive_port = drive_port + 1) begin
            if (!reset && pending_valid[drive_port] && ri_v[drive_port] &&
                (pending_packet[drive_port][P-1] == ~polarity)) begin
                si_v[drive_port]                     <= 1'b1;
                di_v[drive_port*P +: P]              <= pending_packet[drive_port];
                pending_valid[drive_port]            <= 1'b0;
                capture_time[pending_id[drive_port]] <= $time + 2;
            end else begin
                si_v[drive_port]                     <= 1'b0;
                di_v[drive_port*P +: P]              <= {P{1'b0}};
            end
        end
    end

    // check every output channel at each posedge
    integer monitor_port;

    always @(posedge clk) begin
        if (!reset) begin
            for (monitor_port = 0; monitor_port < 5; monitor_port = monitor_port + 1) begin
                if (so_v[monitor_port] !== 1'b0 && so_v[monitor_port] !== 1'b1) begin
                    errors = errors + 1;
                    $display("ERROR %0t: %s so is X/Z", $time, port_name(monitor_port));
                end else if (so_v[monitor_port] && !ro_v[monitor_port]) begin
                    errors = errors + 1;
                    $display("ERROR %0t: %s so = 1 while ro = 0", $time, port_name(monitor_port));
                end else if (so_v[monitor_port]) begin
                    check_delivery(monitor_port, do_v[monitor_port*P +: P]);
                end
            end
        end
    end

    // port, data, duplicate, VC phase and latency checks
    task check_delivery;
        input integer   port;
        input [P-1:0]   packet;
        integer         id;
        integer         log_index;
        integer         flow;
        begin
            id = packet[31:0];
                        if (id < 0 || id >= next_id) begin
                errors = errors + 1;
                $display("ERROR %0t: %s delivered unknown packet %h", $time, port_name(port), packet);
            end else if (discarded[id]) begin
                errors      = errors + 1;
                stale_count = stale_count + 1;
                $display("ERROR %0t: %s delivered id %0d, which was in the router when reset was asserted",
                         $time, port_name(port), id);
            end else if (!in_flight[id]) begin
                errors = errors + 1;
                $display("ERROR %0t: %s delivered packet id %0d twice", $time, port_name(port), id);
            end else begin
                if (port != expected_port[id]) begin
                    errors = errors + 1;
                    $display("ERROR %0t: id %0d left on %s, expected %s", $time, id,
                             port_name(port), port_name(expected_port[id]));
                end
                if (packet !== expected_packet[id]) begin
                    errors = errors + 1;
                    $display("ERROR %0t: id %0d data %h, expected %h", $time, id,
                             packet, expected_packet[id]);
                end
                if (packet[P-1] !== ~polarity) begin
                    errors = errors + 1;
                    $display("ERROR %0t: id %0d (VC%0d) sent in the wrong phase (polarity=%b)",
                             $time, id, packet[P-1], polarity);
                end
                if (check_latency[id] && ($time - capture_time[id] != 8)) begin
                    errors = errors + 1;
                    $display("ERROR %0t: id %0d latency %0t, expected 2 cycles",
                             $time, id, $time - capture_time[id]);
                end

                if (!quiet)
                    $display("%0t  OUT %s  id=%0d  from %s  VC%0d  pkt=%h  (in at %0t)",
                             $time, port_name(port), id, port_name(injected_port[id]),
                             packet[P-1], packet, capture_time[id]);
                                flow = injected_port[id]*10 + expected_packet[id][P-1]*5 + expected_port[id];

                if (id < last_flow_id[flow]) begin
                    errors = errors + 1;
                    $display("ERROR %0t: id %0d out of order on flow %s VC%0d -> %s (id %0d already delivered)",
                             $time, id, port_name(injected_port[id]), expected_packet[id][P-1],
                             port_name(expected_port[id]), last_flow_id[flow]);
                end else begin
                    last_flow_id[flow] = id;
                end

                in_flight[id] = 1'b0;
                outstanding   = outstanding - 1;
                delivered     = delivered + 1;

                log_index                 = port*LOG_DEPTH + arrival_count[port];
                arrival_source[log_index] = injected_port[id];
                arrival_id[log_index]     = id;
                arrival_count[port]       = arrival_count[port] + 1;
            end
        end
    endtask

    // queue one packet on an input port
    task send;
        input integer in_port;
        input         vc;
        input [1:0]   dest_x;
        input [1:0]   dest_y;
        input         measure_latency;
        reg   [P-1:0] packet;
        reg   [3:0]   hops;
        integer       id;
        integer       out_port;
        begin
            wait (pending_valid[in_port] == 1'b0);

            id      = next_id;
            next_id = next_id + 1;

            hops     = distance(dest_x, source_x(in_port)) + distance(dest_y, source_y(in_port));
            packet   = make_packet(vc, dest_x, dest_y, hops,
                                   {14'd0, source_y(in_port)} * 4 + source_x(in_port), id);
            out_port = reference_route(dest_x, dest_y);

            expected_port[id]   = out_port;
            expected_packet[id] = (out_port == P_PE) ? packet : shift_hop(packet);
            injected_port[id]   = in_port;
            check_latency[id]   = measure_latency;
            in_flight[id]       = 1'b1;
            outstanding         = outstanding + 1;

            pending_packet[in_port] = packet;
            pending_id[in_port]     = id;
            pending_valid[in_port]  = 1'b1;
        end
    endtask

    task wait_idle;
        begin
            wait (outstanding == 0 && pending_valid == 5'b00000);
            @(posedge clk);
            #1;
        end
    endtask

    task check;
        input          condition;
        input [8*64:1] message;
        begin
            if (!condition) begin
                errors = errors + 1;
                $display("ERROR %0t: %0s", $time, message);
            end else begin
                $display("  ok: %0s", message);
            end
        end
    endtask

    task apply_reset;
        integer k;
        begin
            @(negedge clk) reset = 1'b1;
            repeat (3) @(posedge clk);
            #1;
            check(polarity === 1'b0,     "polarity = 0 during reset");
            check(so_v     === 5'b00000, "all so = 0 during reset");
            check(ri_v     === 5'b11111, "all ri = 1 during reset");
            @(negedge clk) reset = 1'b0;
            @(posedge clk);
            #1;
            check(polarity === 1'b1,     "polarity = 1 after first edge out of reset");
            @(posedge clk);
            #1;
            check(polarity === 1'b0,     "polarity toggles every cycle");
            for (k = 0; k < 10; k = k + 1)
                model_priority[k] = 0;
        end
    endtask

    // T2: one route, VC0 then VC1
    task route_case;
        input integer in_port;
        input [1:0]   dest_x;
        input [1:0]   dest_y;
        begin
            $display("-- route %s -> dest (%0d,%0d), expected output %s",
                     port_name(in_port), dest_x, dest_y,
                     port_name(reference_route(dest_x, dest_y)));
            send(in_port, 1'b0, dest_x, dest_y, 1'b1);
            wait_idle;
            send(in_port, 1'b1, dest_x, dest_y, 1'b1);
            wait_idle;
        end
    endtask

    // T4: ro low on one output, 3 packets queued, then ro released
    task block_case;
        input integer in_port;
        input [1:0]   dest_x;
        input [1:0]   dest_y;
        input         vc;
        integer       out_port;
        integer       first_id;
        integer       start_count;
        integer       k;
        begin
            out_port    = reference_route(dest_x, dest_y);
            first_id    = next_id;
            start_count = arrival_count[out_port];
            $display("-- block %s output (ro=0), 3 packets VC%0d from %s",
                     port_name(out_port), vc, port_name(in_port));

            @(negedge clk) ro_v[out_port] = 1'b0;
            send(in_port, vc, dest_x, dest_y, 1'b0);
            send(in_port, vc, dest_x, dest_y, 1'b0);
            send(in_port, vc, dest_x, dest_y, 1'b0);
            repeat (12) @(posedge clk);
            #1;
            check(outstanding == 3, "nothing delivered while ro = 0");
            check(pending_valid[in_port] == 1'b1, "third packet still waiting for ri");

            // ri of this VC is seen when polarity = ~vc
            @(negedge clk);
            if (polarity == vc) @(negedge clk);
            check(ri_v[in_port] == 1'b0, "input VC buffer full, ri = 0");

            ro_v[out_port] = 1'b1;
            $display("   %0t: ro released", $time);
            wait_idle;
            for (k = 0; k < 3; k = k + 1)
                check(arrival_id[out_port*LOG_DEPTH + start_count + k] == first_id + k,
                      "packets sent in order after ro returned");
        end
    endtask

    // T5: all requesters send to one output on the same edge; arrival order
    // at the output is the grant order
    task arbitration_round;
        input integer out_port;
        input [4:0]   requesters;
        input         vc;
        input [1:0]   dest_x;
        input [1:0]   dest_y;
        reg   [4:0]   remaining;
        integer       highest;
        integer       winner;
        integer       count;
        integer       expected_order [0:4];
        integer       start_count;
        integer       k;
        reg           order_ok;
        begin
            remaining = requesters;
            highest   = model_priority[out_port*2 + vc];
            count     = 0;
            while (remaining != 5'b00000) begin
                winner = model_pick(remaining, highest);
                if (count_ones(remaining) >= 2)
                    highest = (winner + 1) % 5;
                expected_order[count] = winner;
                count                 = count + 1;
                remaining[winner]     = 1'b0;
            end
            model_priority[out_port*2 + vc] = highest;

            start_count = arrival_count[out_port];
            @(posedge clk);
            #1;
            for (k = 0; k < 5; k = k + 1)
                if (requesters[k]) send(k, vc, dest_x, dest_y, 1'b0);
            wait_idle;

            order_ok = 1'b1;
            $write("   %s output VC%0d  grant order:", port_name(out_port), vc);
            for (k = 0; k < count; k = k + 1)
                $write(" %s", port_name(arrival_source[out_port*LOG_DEPTH + start_count + k]));
            $write("   expected:");
            for (k = 0; k < count; k = k + 1) begin
                $write(" %s", port_name(expected_order[k]));
                if (arrival_source[out_port*LOG_DEPTH + start_count + k] != expected_order[k])
                    order_ok = 1'b0;
            end
            $write("\n");
            if (!quiet || !order_ok)
                check(order_ok, "grant order follows rotating priority");
        end
    endtask

    // inputs that can request each output under XY routing
    function [4:0] legal_requesters;
        input integer out_port;
        begin
            case (out_port)
                P_N:     legal_requesters = 5'b11110;   // E, S, W, PE
                P_E:     legal_requesters = 5'b11000;   // W, PE
                P_S:     legal_requesters = 5'b11011;   // N, E, W, PE
                P_W:     legal_requesters = 5'b10010;   // E, PE
                default: legal_requesters = 5'b01111;   // N, E, S, W -> PE
            endcase
        end
    endfunction

    // a destination that routes to each output from the router at (1,1)
    function [1:0] dest_x_for;
        input integer out_port;
        begin
            case (out_port)
                P_E:     dest_x_for = 2'd3;
                P_W:     dest_x_for = 2'd0;
                default: dest_x_for = 2'd1;
            endcase
        end
    endfunction

    function [1:0] dest_y_for;
        input integer out_port;
        begin
            case (out_port)
                P_N:     dest_y_for = 2'd0;
                P_S:     dest_y_for = 2'd3;
                default: dest_y_for = 2'd1;
            endcase
        end
    endfunction

    // T6: every requester set of size >= 2 on every output and VC. A set of
    // n requesters is run n times in a row; each round starts with the input
    // that was granted last in the round before, so every member of the set
    // gets to start once as highest priority
    task arbitration_exhaustive;
        integer out_port;
        integer vc;
        integer requesters;
        integer round;
        integer rounds_run;
        begin
            rounds_run = 0;
            for (out_port = 0; out_port < 5; out_port = out_port + 1) begin
                for (vc = 0; vc < 2; vc = vc + 1) begin
                    for (requesters = 0; requesters < 32; requesters = requesters + 1) begin
                        if ((requesters & ~legal_requesters(out_port)) == 0 &&
                            count_ones(requesters) >= 2) begin
                            for (round = 0; round < count_ones(requesters); round = round + 1) begin
                                arbitration_round(out_port, requesters, vc,
                                                  dest_x_for(out_port), dest_y_for(out_port));
                                rounds_run = rounds_run + 1;
                            end
                        end
                    end
                end
            end
            $display("   %0d arbitration rounds checked", rounds_run);
        end
    endtask

    // destinations a packet can have when it arrives on each input
    function legal_destination;
        input integer in_port;
        input [1:0]   dest_x;
        input [1:0]   dest_y;
        begin
            case (in_port)
                P_N:     legal_destination = (dest_x == RTR_X) && (dest_y >= RTR_Y);
                P_S:     legal_destination = (dest_x == RTR_X) && (dest_y <= RTR_Y);
                P_E:     legal_destination = (dest_x <= RTR_X);
                P_W:     legal_destination = (dest_x >= RTR_X);
                default: legal_destination = !(dest_x == RTR_X && dest_y == RTR_Y);
            endcase
        end
    endfunction

    // T8: random ro on every output while stress_mode = 1
    always @(negedge clk) begin
        if (stress_mode)
            ro_v <= {($random(seed) % 4) != 0, ($random(seed) % 4) != 0,
                     ($random(seed) % 4) != 0, ($random(seed) % 4) != 0,
                     ($random(seed) % 4) != 0};
    end

    // T8: random legal packets on random inputs, all ports at the same time
    task random_stress;
        input integer count;
        integer n;
        integer in_port;
        reg     vc;
        reg [1:0] dest_x;
        reg [1:0] dest_y;
        begin
            quiet       = 1'b1;
            stress_mode = 1'b1;
            for (n = 0; n < count; n = n + 1) begin
                in_port = {$random(seed)} % 5;
                vc      = $random(seed);
                dest_x  = $random(seed);
                dest_y  = $random(seed);
                while (!legal_destination(in_port, dest_x, dest_y)) begin
                    dest_x = $random(seed);
                    dest_y = $random(seed);
                end
                send(in_port, vc, dest_x, dest_y, 1'b0);
            end
            wait (outstanding == 0 && pending_valid == 5'b00000);
            stress_mode = 1'b0;
            @(negedge clk) ro_v = 5'b11111;
            @(posedge clk);
            #1;
            quiet = 1'b0;
            check(outstanding == 0, "all random packets delivered once, unchanged, on the right port");
        end
    endtask

    // T9: block one VC of an output, check the other VC on the same output
    // still flows with normal latency, then release and drain in order
    task vc_independence_case;
        input integer in_blocked;
        input integer in_open;
        input [1:0]   dest_x;
        input [1:0]   dest_y;
        input         blocked_vc;
        integer       out_port;
        integer       first_blocked;
        integer       last_open;
        integer       blocked_start;
        integer       k;
        begin
            out_port = reference_route(dest_x, dest_y);
            $display("-- %s output: VC%0d held (ro=0 in its phase) from %s, VC%0d open from %s",
                     port_name(out_port), blocked_vc, port_name(in_blocked),
                     ~blocked_vc, port_name(in_open));

            @(posedge clk); #1;
            vc_hold_port   = out_port;
            vc_hold_vc     = blocked_vc;
            vc_hold_active = 1'b1;
            @(posedge clk); #1;

            first_blocked = next_id;
            send(in_blocked, blocked_vc, dest_x, dest_y, 1'b0);
            send(in_blocked, blocked_vc, dest_x, dest_y, 1'b0);
            for (k = 0; k < 4; k = k + 1)
                send(in_open, ~blocked_vc, dest_x, dest_y, 1'b1);
            last_open = next_id - 1;

            k = 0;
            while (in_flight[last_open] && k < 100) begin
                @(posedge clk);
                k = k + 1;
            end
            repeat (8) @(posedge clk);
            #1;
            check(!in_flight[last_open], "open VC delivered while other VC blocked");
            check(in_flight[first_blocked] && in_flight[first_blocked + 1],
                  "blocked VC held while ro = 0 in its phase");
            check(outstanding == 2, "only the blocked VC packets remain");

            blocked_start = arrival_count[out_port];
            @(posedge clk); #1;
            vc_hold_active = 1'b0;
            @(negedge clk) ro_v[out_port] = 1'b1;
            wait_idle;
            for (k = 0; k < 2; k = k + 1)
                check(arrival_id[out_port*LOG_DEPTH + blocked_start + k] == first_blocked + k,
                      "blocked VC drains in order after release");
        end
    endtask

    // T9: ro = 0 only on edges that serve vc_hold_vc. The next edge serves
    // VC ~polarity, so ro = 0 exactly when ~polarity == vc_hold_vc
    always @(negedge clk) begin
        if (vc_hold_active)
            ro_v[vc_hold_port] <= (polarity == vc_hold_vc);
    end

    // round 1 and 2 on VC0 show the priority change, round 3 on VC1 shows
    // VC1 keeps its own priority
    task arbitration_test;
        input integer out_port;
        input [4:0]   requesters;
        input [1:0]   dest_x;
        input [1:0]   dest_y;
        begin
            $display("-- arbitration on %s output, requesters %b (bit0=N .. bit4=PE)",
                     port_name(out_port), requesters);
            arbitration_round(out_port, requesters, 1'b0, dest_x, dest_y);
            arbitration_round(out_port, requesters, 1'b0, dest_x, dest_y);
            arbitration_round(out_port, requesters, 1'b1, dest_x, dest_y);
        end
    endtask

        // T10: TB-side bookkeeping for a reset: everything in flight is dropped
    task discard_all;
        integer d;
        begin
            pending_valid = 5'b00000;
            for (d = 0; d < next_id; d = d + 1)
                if (in_flight[d]) begin
                    in_flight[d] = 1'b0;
                    discarded[d] = 1'b1;
                end
            outstanding = 0;
        end
    endtask

    // T10: fill buffers behind blocked outputs, reset, check nothing old
    // comes out and the router accepts new traffic with normal latency
    task reset_during_traffic;
        begin
            $display("-- E and S outputs blocked, buffers filled, reset asserted mid-traffic");
            @(negedge clk) begin
                ro_v[P_E] = 1'b0;
                ro_v[P_S] = 1'b0;
            end

            // W -> E: output buffer and input buffer, both VCs
            send(P_W, 1'b0, 2'd3, 2'd1, 1'b0);
            send(P_W, 1'b1, 2'd3, 2'd1, 1'b0);
            send(P_W, 1'b0, 2'd3, 2'd1, 1'b0);
            send(P_W, 1'b1, 2'd3, 2'd1, 1'b0);
            // N -> S: same
            send(P_N, 1'b0, 2'd1, 2'd3, 1'b0);
            send(P_N, 1'b1, 2'd1, 2'd3, 1'b0);
            send(P_N, 1'b0, 2'd1, 2'd3, 1'b0);
            send(P_N, 1'b1, 2'd1, 2'd3, 1'b0);
            // PE -> E: stuck in PE input buffers behind the full E output
            send(P_PE, 1'b0, 2'd3, 2'd1, 1'b0);
            send(P_PE, 1'b1, 2'd3, 2'd1, 1'b0);
            // moving traffic on open outputs
            send(P_E, 1'b0, 2'd0, 2'd1, 1'b0);   // -> W
            send(P_S, 1'b1, 2'd1, 2'd1, 1'b0);   // -> PE

            @(posedge clk); #1;
            check(outstanding >= 10, "packets buffered in the router when reset hits");
            stale_count = 0;
            discard_all;
            ro_v = 5'b11111;      // open everything so stale data would show
            apply_reset;          // asserts reset on the next negedge

            repeat (20) @(posedge clk);
            #1;
            check(stale_count == 0, "no packet from before reset came out");
            @(negedge clk);
            check(ri_v === 5'b11111, "all ri = 1 after reset (one VC phase)");
            @(negedge clk);
            check(ri_v === 5'b11111, "all ri = 1 after reset (other VC phase)");

            // the paths that were full must work again with 2-cycle latency
            send(P_W, 1'b0, 2'd3, 2'd1, 1'b1);
            send(P_W, 1'b1, 2'd3, 2'd1, 1'b1);
            send(P_N, 1'b0, 2'd1, 2'd3, 1'b1);
            send(P_N, 1'b1, 2'd1, 2'd3, 1'b1);
            wait_idle;
            check(outstanding == 0, "new traffic after reset delivered");
        end
    endtask

    integer k;
    integer first_stream_id;
    integer        test_num; 
    reg [8*24:1]   test_name;

    initial begin
        $shm_open("waves.shm");
        $shm_probe(tb_gold_router, "AS");
        $timeformat(-9, 0, " ns", 8);
        reset         = 1'b1;
        si_v          = 5'b00000;
        di_v          = {5*P{1'b0}};
        ro_v          = 5'b11111;
        pending_valid = 5'b00000;
        quiet         = 1'b0;
        stress_mode   = 1'b0;
        if (!$value$plusargs("seed=%d", seed)) seed = 1;
        initial_seed   = seed;
        vc_hold_active = 1'b0;
        stale_count    = 0;
        $display("random seed = %0d", initial_seed);
        next_id       = 0;
        outstanding   = 0;
        delivered     = 0;
        errors        = 0;
        for (k = 0; k < 5; k = k + 1)
            arrival_count[k] = 0;
        for (k = 0; k < MAX_PACKETS; k = k + 1) begin
            in_flight[k] = 1'b0;
            discarded[k] = 1'b0;
        end
        for (k = 0; k < 50; k = k + 1)
            last_flow_id[k] = -1;

        $display("\n========== T1: reset ==========%0t", $time);
        test_num = 1; test_name = "T1 reset";
        apply_reset;

        $display("\n========== T2: routing (every XY turn, VC0 and VC1) ==========%0t", $time);
        test_num = 2; test_name = "T2: routing";
        route_case(P_N,  2'd1, 2'd2);       // N in -> S
        route_case(P_N,  2'd1, 2'd1);       // N in -> PE
        route_case(P_S,  2'd1, 2'd0);       // S in -> N
        route_case(P_S,  2'd1, 2'd1);       // S in -> PE
        route_case(P_E,  2'd0, 2'd1);       // E in -> W
        route_case(P_E,  2'd1, 2'd0);       // E in -> N
        route_case(P_E,  2'd1, 2'd3);       // E in -> S
        route_case(P_E,  2'd1, 2'd1);       // E in -> PE
        route_case(P_W,  2'd3, 2'd1);       // W in -> E
        route_case(P_W,  2'd1, 2'd0);       // W in -> N
        route_case(P_W,  2'd1, 2'd2);       // W in -> S
        route_case(P_W,  2'd1, 2'd1);       // W in -> PE
        route_case(P_PE, 2'd2, 2'd1);       // PE in -> E
        route_case(P_PE, 2'd0, 2'd1);       // PE in -> W
        route_case(P_PE, 2'd1, 2'd0);       // PE in -> N
        route_case(P_PE, 2'd1, 2'd3);       // PE in -> S

        $display("\n========== T3: VC multiplexing, 8 packets W -> E back to back ==========%0t", $time);
        test_num = 3; test_name = " T3: VC multiplexing";
        first_stream_id = next_id;
        for (k = 0; k < 8; k = k + 1)
            send(P_W, k % 2, 2'd3, 2'd1, 1'b1);
        wait_idle;
        for (k = 1; k < 8; k = k + 1)
            check(capture_time[first_stream_id + k] - capture_time[first_stream_id + k - 1] == 4,
                  "next packet accepted the next cycle (VC0/VC1 alternate)");

        $display("\n========== T4: handshake with blocking ==========%0t", $time);
        test_num = 4; test_name = " T4: handshake with blocking";
        block_case(P_PE, 2'd3, 2'd1, 1'b0);

        $display("\n========== T5: arbitration ==========%0t", $time);
        test_num = 5; test_name = " T5: arbitration";
        apply_reset;
        arbitration_test(P_N,  5'b11110, 2'd1, 2'd0);   // E, S, W, PE -> N
        arbitration_test(P_E,  5'b11000, 2'd3, 2'd1);   // W, PE       -> E
        arbitration_test(P_S,  5'b11011, 2'd1, 2'd3);   // N, E, W, PE -> S
        arbitration_test(P_W,  5'b10010, 2'd0, 2'd1);   // E, PE       -> W
        arbitration_test(P_PE, 5'b01111, 2'd1, 2'd1);   // N, E, S, W  -> PE

        $display("\n========== T6: exhaustive arbitration ==========%0t", $time);
        test_num = 6; test_name = " T6: exhaustive arbitration";
        apply_reset;
        quiet = 1'b1;
        arbitration_exhaustive;
        quiet = 1'b0;

        $display("\n========== T7: blocking on every output, VC0 and VC1 ==========%0t", $time);
        test_num = 7; test_name = " T7: blocking on every output";
        quiet = 1'b1;
        block_case(P_S,  2'd1, 2'd0, 1'b0);   // N output
        block_case(P_S,  2'd1, 2'd0, 1'b1);
        block_case(P_W,  2'd3, 2'd1, 1'b0);   // E output
        block_case(P_W,  2'd3, 2'd1, 1'b1);
        block_case(P_N,  2'd1, 2'd3, 1'b0);   // S output
        block_case(P_N,  2'd1, 2'd3, 1'b1);
        block_case(P_E,  2'd0, 2'd1, 1'b0);   // W output
        block_case(P_E,  2'd0, 2'd1, 1'b1);
        block_case(P_W,  2'd1, 2'd1, 1'b0);   // PE output
        block_case(P_W,  2'd1, 2'd1, 1'b1);
        quiet = 1'b0;

        $display("\n========== T8: random stress, %0d packets, random ro ==========%0t", STRESS_COUNT, $time);
        test_num = 8; test_name = " T8: random stress";
        random_stress(STRESS_COUNT);

        $display("\n========== T9: VC independence on every output ==========%0t", $time);
        test_num = 9; test_name = " T9: VC independence on every output";
        quiet = 1'b1;
        vc_independence_case(P_S,  P_E,  2'd1, 2'd0, 1'b0);   // N output
        vc_independence_case(P_S,  P_E,  2'd1, 2'd0, 1'b1);
        vc_independence_case(P_W,  P_PE, 2'd3, 2'd1, 1'b0);   // E output
        vc_independence_case(P_W,  P_PE, 2'd3, 2'd1, 1'b1);
        vc_independence_case(P_N,  P_E,  2'd1, 2'd3, 1'b0);   // S output
        vc_independence_case(P_N,  P_E,  2'd1, 2'd3, 1'b1);
        vc_independence_case(P_E,  P_PE, 2'd0, 2'd1, 1'b0);   // W output
        vc_independence_case(P_E,  P_PE, 2'd0, 2'd1, 1'b1);
        vc_independence_case(P_N,  P_W,  2'd1, 2'd1, 1'b0);   // PE output
        vc_independence_case(P_N,  P_W,  2'd1, 2'd1, 1'b1);
        vc_independence_case(P_W,  P_W,  2'd3, 2'd1, 1'b0);   // same input, both VCs
        vc_independence_case(P_W,  P_W,  2'd3, 2'd1, 1'b1);
        quiet = 1'b0;

        $display("\n========== T10: reset during traffic ==========%0t", $time);
        test_num = 10; test_name = " T10: reset during traffic";
        reset_during_traffic;

        repeat (5) @(posedge clk);
        $display("\n==================================================");
        $display("packets injected: %0d   delivered: %0d   in flight: %0d",
                 next_id, delivered, outstanding);
        if (errors == 0 && outstanding == 0)
            $display("tb_gold_router: PASSED  (seed %0d)", initial_seed);
        else
            $display("tb_gold_router: FAILED  (%0d errors, seed %0d)", errors, initial_seed);
        $display("==================================================");
        $finish;
    end

    // stop the run if packets get stuck
    initial begin
        #2000000;
        $display("ERROR: timeout, %0d packets in flight", outstanding);
        $display("tb_gold_router: FAILED");
        $finish;
    end

endmodule
