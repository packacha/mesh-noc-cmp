/////////////////////////////////////////////////////////////////////////////
// Filename    : tb_cardinal_nic.v
// Description : NIC testbench (Phase 3, report item R1)
//
// One cardinal_nic. The testbench plays the processor (addr, d_in, nicEn,
// nicWrEn, d_out) and the router (net_si/net_ri/net_di, net_so/net_ro/
// net_do, net_polarity).
//
// How it works
//   * clock 4 ns. net_polarity is made like the mesh router does it: 0 in
//     reset, toggles at every rising edge after reset.
//   * all inputs of the NIC change at falling edges, so they are stable at
//     the rising edge where the NIC samples them.
//   * monitor (always block below), runs at every rising edge:
//       - if net_so = 1 at an edge, then net_ro must be 1 and net_polarity
//         must be ~vc of the packet on net_do (VC1 goes at polarity 0,
//         VC0 at polarity 1). The packet must be the one the testbench
//         expects next (sb_pkt), and it must be taken only one time.
//       - net_so and net_ri must never be X after reset.
//     every packet taken is counted in sends.
//   * checks are self-checking: check() compares and counts errors, the
//     log line starts with the report case, for example [c].
//   * at the end it prints NIC TEST PASSED or NIC TEST FAILED.
//
// Cases (submission guide R1)
//   (a) reset: values during reset, status registers after reset, and a
//       reset in the middle with both buffers full
//   (b) send to the router with no blocking
//   (c) blocking: net_ro = 0 for some cycles, also net_ro toggling every
//       cycle and a random net_ro pattern. packet is kept and sent once
//   (d) processor store with the output buffer free
//   (e) processor store with the output buffer occupied (ignored)
//   (f) processor load with the input buffer full (load empties it)
//   (g) processor load with the input buffer empty (status 0, net_ri 1)
//   (h) send and receive in the same clock cycle (processor store + router
//       packet in at one edge, and NIC send + router packet in at one edge)
//   (i) both vc values with the polarity toggling: each packet leaves only
//       at the right phase, for every start phase
//   extra: stores to the read only registers (00, 01, 11) change nothing,
//       d_out timing (registered, 0 after nicEn = 0), status on d_out[63]
//
// run: make nic      waveform: make nicwave, then simvision waves/nic.shm
/////////////////////////////////////////////////////////////////////////////
`timescale 1ns/10ps

`define CYCLE_TIME 4

module tb_cardinal_nic;

reg         clk, reset;
reg  [0:1]  addr;
reg  [0:63] d_in;
wire [0:63] d_out;
reg         nicEn, nicWrEn;
reg         net_si, net_ro, net_polarity;
reg  [0:63] net_di;
wire        net_ri, net_so;
wire [0:63] net_do;

integer     errors, sends, cycle, k, t0, wait_cycles;
reg  [0:63] value;

// scoreboard for the output side: the packet we expect the NIC to send next
reg         sb_valid;
reg  [0:63] sb_pkt;
integer     sb_edge;            // cycle number of the edge where it was taken

// text of the case that runs now, printed in the monitor messages
reg  [8*8-1:0] tag;

cardinal_nic NIC (
	.clk(clk), .reset(reset),
	.addr(addr), .d_in(d_in), .d_out(d_out), .nicEn(nicEn), .nicWrEn(nicWrEn),
	.net_si(net_si), .net_ri(net_ri), .net_di(net_di),
	.net_so(net_so), .net_ro(net_ro), .net_do(net_do), .net_polarity(net_polarity)
	);

always #(`CYCLE_TIME / 2.0) clk = ~clk;

// polarity of the connected router
always @(posedge clk)
	if (reset) net_polarity <= 1'b0;
	else       net_polarity <= ~net_polarity;

// cycle counter, only used in the log
always @(posedge clk)
	if (reset) cycle <= 0;
	else       cycle <= cycle + 1;

//------------------------------------------------------------------------
// monitor: what a router sees at every rising edge
//------------------------------------------------------------------------
always @(posedge clk) begin
	if (!reset) begin
		if (net_so === 1'bx || net_ri === 1'bx) begin
			$display("%0t: %0s ERROR: net_so or net_ri is X", $time, tag);
			errors = errors + 1;
		end
		if (net_so === 1'b1) begin
			sends = sends + 1;
			$display("%0t: %0s net_so = 1, cycle %0d, polarity %0d, net_ro %0d, net_do %h",
				$time, tag, cycle, net_polarity, net_ro, net_do);
			if (net_ro !== 1'b1) begin
				$display("  ERROR: net_so = 1 at an edge where net_ro = 0");
				errors = errors + 1;
			end
			if (net_polarity !== ~net_do[0]) begin
				$display("  ERROR: wrong phase, vc = %0d needs polarity %0d", net_do[0], ~net_do[0]);
				errors = errors + 1;
			end
			if (!sb_valid) begin
				$display("  ERROR: no packet expected (sent twice or never stored)");
				errors = errors + 1;
			end else if (net_do !== sb_pkt) begin
				$display("  ERROR: net_do should be %h", sb_pkt);
				errors = errors + 1;
			end
			sb_valid = 0;
			sb_edge  = cycle;
		end
	end
end

//------------------------------------------------------------------------
// tasks
//------------------------------------------------------------------------
task check;
	input [8*48-1:0] what;
	input [0:63]     got, want;
	begin
		if (got !== want) begin
			$display("%0t: %0s ERROR: %0s is %h, expected %h", $time, tag, what, got, want);
			errors = errors + 1;
		end else
			$display("%0t: %0s ok: %0s = %h", $time, tag, what, got);
	end
endtask

// processor load: address at a falling edge, register on d_out after the
// next rising edge (registered, like the data memory)
task cpu_load;
	input  [0:1]  a;
	output [0:63] v;
	begin
		@(negedge clk);
		nicEn = 1; nicWrEn = 0; addr = a;
		@(posedge clk); #1;
		v = d_out;
		@(negedge clk);
		nicEn = 0;
	end
endtask

// processor store, one cycle
task cpu_store;
	input [0:1]  a;
	input [0:63] v;
	begin
		@(negedge clk);
		nicEn = 1; nicWrEn = 1; addr = a; d_in = v;
		@(negedge clk);
		nicEn = 0; nicWrEn = 0; d_in = 0;
	end
endtask

// router puts one packet into the NIC (only allowed while net_ri = 1)
task router_send;
	input [0:63] p;
	begin
		@(negedge clk);
		if (net_ri !== 1'b1) begin
			$display("%0t: %0s ERROR: net_ri = 0, router may not send", $time, tag);
			errors = errors + 1;
		end
		net_si = 1; net_di = p;
		@(negedge clk);
		net_si = 0; net_di = 0;
	end
endtask

// wait until the value of net_polarity that the NEXT rising edge samples
// is p (polarity toggles at the edge, so at a falling edge it already
// shows the value of the next edge)
task wait_phase;
	input p;
	begin
		@(negedge clk);
		while (net_polarity !== p) @(negedge clk);
	end
endtask

// wait until the expected packet was taken, at most n cycles
task wait_sent;
	input integer n;
	integer i;
	begin
		i = 0;
		while (sb_valid && i < n) begin
			@(negedge clk);
			i = i + 1;
		end
		if (sb_valid) begin
			$display("%0t: %0s ERROR: packet %h not sent after %0d cycles", $time, tag, sb_pkt, n);
			errors = errors + 1;
			sb_valid = 0;
		end
	end
endtask

// packet in mesh format: vc, dest x, dest y, hop, source, payload
function [0:63] mkpkt;
	input       vc;
	input [1:0] dx, dy;
	input [7:0] hop;
	input [15:0] src;
	input [31:0] pay;
	begin
		mkpkt = {vc, 1'b0, dx, dy, 2'b00, hop, src, pay};
	end
endfunction

//------------------------------------------------------------------------
// test sequence
//------------------------------------------------------------------------
reg [0:63] p0, p1, p2;
integer    ph, v;

initial begin
	clk = 0; reset = 1; errors = 0; sends = 0; cycle = 0;
	addr = 0; d_in = 0; nicEn = 0; nicWrEn = 0;
	net_si = 0; net_ro = 0; net_di = 0;
	sb_valid = 0; sb_pkt = 0; sb_edge = 0;

	//-------------------------------------------------- (a) reset
	tag = "[a]";
	repeat (3) @(negedge clk);
	check("net_so during reset", net_so, 0);
	check("net_ri during reset", net_ri, 1);
	check("d_out during reset", d_out, 0);
	reset = 0;
	cpu_load(2'b01, value); check("input status after reset", value, 0);
	cpu_load(2'b11, value); check("output status after reset", value, 0);

	//-------------------------------------------------- (b) + (d)
	// store with the output buffer free, router ready all the time
	tag = "[b,d]";
	net_ro = 1;
	p0 = mkpkt(1, 2'd1, 2'd0, 8'h01, 16'd0, 32'h0000_00b1);   // vc 1
	sb_valid = 1; sb_pkt = p0;
	cpu_store(2'b10, p0);
	t0 = cycle;
	wait_sent(4);
	check("vc1 packet taken within 2 cycles", (sb_edge - t0) <= 2, 1);
	cpu_load(2'b11, value); check("output status after the send", value, 0);
	check("one edge with net_so = 1", sends, 1);
	net_ro = 0;

	//-------------------------------------------------- (c) blocking
	// router not ready for 7 cycles: nothing may go out, status stays 1
	tag = "[c]";
	p1 = mkpkt(0, 2'd3, 2'd2, 8'h1f, 16'd5, 32'h0000_00c1);   // vc 0
	sb_valid = 1; sb_pkt = p1;
	cpu_store(2'b10, p1);
	repeat (7) @(negedge clk);
	check("still waiting while net_ro = 0", sb_valid, 1);
	cpu_load(2'b11, value); check("output status while blocked", value, 1);
	net_ro = 1;
	wait_sent(4);
	net_ro = 0;
	check("sent exactly once after unblock", sends, 2);

	// net_ro high only in the wrong phase for a while (router buffer of
	// the other VC free): still no send. then right phase -> send
	p1 = mkpkt(1, 2'd0, 2'd3, 8'h07, 16'd6, 32'h0000_00c2);   // vc 1, needs polarity 0
	sb_valid = 1; sb_pkt = p1;
	cpu_store(2'b10, p1);
	for (k = 0; k < 6; k = k + 1) begin
		@(negedge clk);
		net_ro = (net_polarity == 1'b1);     // ready only at polarity 1 edges
	end
	check("not sent while ready only in the wrong phase", sb_valid, 1);
	@(negedge clk); net_ro = 1;
	wait_sent(4);
	net_ro = 0;

	// random net_ro, 5 packets one after the other, each must go once
	for (k = 0; k < 5; k = k + 1) begin
		p2 = mkpkt(k[0], k[1:0], 2'd1, 8'h03, 16'd7, 32'hc000_0000 + k);
		sb_valid = 1; sb_pkt = p2;
		cpu_store(2'b10, p2);
		wait_cycles = 0;
		while (sb_valid && wait_cycles < 60) begin
			@(negedge clk);
			net_ro = $random;
			wait_cycles = wait_cycles + 1;
		end
		if (sb_valid) begin
			$display("%0t: [c] ERROR: random net_ro, packet %0d lost", $time, k);
			errors = errors + 1; sb_valid = 0;
		end
		net_ro = 0;
	end
	check("sends after the blocking tests", sends, 8);

	//-------------------------------------------------- (e)
	// store to an occupied output buffer is ignored
	tag = "[e]";
	p0 = mkpkt(1, 2'd2, 2'd2, 8'h0f, 16'd1, 32'h0000_00e1);
	p1 = mkpkt(1, 2'd1, 2'd1, 8'h03, 16'd1, 32'h0000_00e2);
	sb_valid = 1; sb_pkt = p0;
	cpu_store(2'b10, p0);             // buffer was free -> taken
	cpu_store(2'b10, p1);             // buffer full -> must be ignored
	cpu_load(2'b11, value); check("output status, still the first packet", value, 1);
	check("buffer still holds the first packet", NIC.net_do, p0);
	net_ro = 1;
	wait_sent(4);                     // monitor checks it is p0, not p1
	repeat (4) @(negedge clk);        // p1 must never come out
	net_ro = 0;
	check("only the first packet was sent", sends, 9);

	//-------------------------------------------------- (f) and (g)
	// (g) load with the input buffer empty
	tag = "[g]";
	cpu_load(2'b01, value); check("input status, empty", value, 0);
	check("net_ri, empty", net_ri, 1);
	// (f) load with the input buffer full
	tag = "[f]";
	p0 = mkpkt(0, 2'd0, 2'd0, 8'h00, 16'd9, 32'h0000_00f1);
	router_send(p0);
	check("net_ri with a full input buffer", net_ri, 0);
	cpu_load(2'b01, value); check("input status, full", value, 1);
	cpu_load(2'b01, value); check("status read does not empty it", value, 1);
	cpu_load(2'b00, value); check("input buffer", value, p0);
	check("net_ri after the load", net_ri, 1);
	cpu_load(2'b01, value); check("input status after the load", value, 0);

	//-------------------------------------------------- extra
	// stores to read only registers change nothing
	tag = "[ro]";
	p0 = mkpkt(1, 2'd3, 2'd3, 8'h3f, 16'd2, 32'h0000_0a01);
	router_send(p0);
	cpu_store(2'b00, 64'hdead_beef_dead_beef);
	cpu_store(2'b01, 64'hffff_ffff_ffff_ffff);
	cpu_store(2'b11, 64'hffff_ffff_ffff_ffff);
	cpu_load(2'b11, value); check("output status after stores to 00/01/11", value, 0);
	cpu_load(2'b01, value); check("input status after stores to 00/01/11", value, 1);
	cpu_load(2'b00, value); check("input buffer not changed by store to 00", value, p0);
	// d_out timing: registered, 0 in the cycle after an edge with nicEn = 0
	router_send(p0);
	@(negedge clk); nicEn = 1; nicWrEn = 0; addr = 2'b01;
	#1 check("d_out not yet changed before the edge", d_out, 0);
	@(posedge clk); #1 check("status on d_out[63] after the edge", d_out, 1);
	@(negedge clk); nicEn = 0;
	@(posedge clk); #1 check("d_out = 0 after an edge with nicEn = 0", d_out, 0);
	cpu_load(2'b00, value);           // empty it again

	//-------------------------------------------------- (h)
	// processor store and router packet at the same edge
	tag = "[h]";
	p0 = mkpkt(0, 2'd1, 2'd2, 8'h07, 16'd3, 32'h0000_0d01);
	p1 = mkpkt(1, 2'd0, 2'd0, 8'h00, 16'd12, 32'h0000_0d02);
	@(negedge clk);
	nicEn = 1; nicWrEn = 1; addr = 2'b10; d_in = p0;      // processor -> NIC
	net_si = 1; net_di = p1;                              // router -> NIC
	sb_valid = 1; sb_pkt = p0;
	@(negedge clk);
	nicEn = 0; nicWrEn = 0; d_in = 0; net_si = 0; net_di = 0;
	cpu_load(2'b11, value); check("output status after same-edge store", value, 1);
	cpu_load(2'b01, value); check("input status after same-edge receive", value, 1);
	// now the NIC sends p0 and the router sends a new packet at the same edge
	// the input buffer must be free for the router, so read p1 first
	cpu_load(2'b00, value); check("received packet", value, p1);
	p2 = mkpkt(0, 2'd2, 2'd1, 8'h0f, 16'd14, 32'h0000_0b03);
	wait_phase(~p0[0]);               // next edge is the right phase for p0
	net_ro = 1;
	net_si = 1; net_di = p2;
	@(negedge clk);
	net_si = 0; net_di = 0; net_ro = 0;
	check("p0 sent at the same edge", sb_valid, 0);
	check("p2 received at the same edge", net_ri, 0);
	cpu_load(2'b00, value); check("received packet p2", value, p2);

	//-------------------------------------------------- (i)
	// both vc values, every start phase: packet goes at the first edge
	// with polarity = ~vc (router always ready)
	tag = "[i]";
	for (v = 0; v < 2; v = v + 1)
		for (ph = 0; ph < 2; ph = ph + 1) begin
			p0 = mkpkt(v, 2'd2, 2'd3, 8'h1f, 16'd4, 32'h0000_0100 + 2*v + ph);
			net_ro = 1;
			wait_phase(ph);           // the store is sampled at a polarity-ph edge
			nicEn = 1; nicWrEn = 1; addr = 2'b10; d_in = p0;
			sb_valid = 1; sb_pkt = p0;
			t0 = cycle;
			@(negedge clk);
			nicEn = 0; nicWrEn = 0; d_in = 0;
			wait_sent(4);
			// the store is taken at edge t0 (polarity ph). the next edge has
			// polarity ~ph, that is the right phase if vc = ph (1 cycle),
			// else the packet waits one more edge (2 cycles)
			$display("%0t: [i] vc %0d, store at polarity %0d edge -> taken %0d cycle(s) later",
				$time, v, ph, sb_edge - t0);
			check("taken at the first right-phase edge", sb_edge - t0, (v == ph) ? 1 : 2);
			net_ro = 0;
		end

	//-------------------------------------------------- (a) again
	// reset with both buffers full
	tag = "[a2]";
	p0 = mkpkt(1, 2'd1, 2'd1, 8'h03, 16'd8, 32'h0000_0a21);
	cpu_store(2'b10, p0);
	router_send(mkpkt(0, 2'd0, 2'd0, 8'h00, 16'd8, 32'h0000_0a22));
	cpu_load(2'b11, value); check("output full before reset", value, 1);
	check("input full before reset", net_ri, 0);
	@(negedge clk); reset = 1;
	@(negedge clk); check("net_ri in reset", net_ri, 1);
	check("net_so in reset", net_so, 0);
	reset = 0; net_ro = 1;
	repeat (4) @(negedge clk);        // nothing may be sent (monitor checks)
	net_ro = 0;
	cpu_load(2'b11, value); check("output status after reset", value, 0);
	cpu_load(2'b01, value); check("input status after reset", value, 0);

	repeat (2) @(negedge clk);
	$display("total edges with net_so = 1: %0d (expected 14)", sends);
	if (sends != 14) errors = errors + 1;
	if (errors == 0)
		$display("NIC TEST PASSED");
	else
		$display("NIC TEST FAILED: %0d error(s)", errors);
	$finish;
end

endmodule
