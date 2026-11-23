/////////////////////////////////////////////////////////////////////////////
// Filename    : tb_cardinal_cmp.v
// Description : Testbench for the Cardinal 16-node chip multiprocessor,
//               Project Phase 4 (RTL, post-synthesis and post-layout
//               simulation)
//
// This is the Phase 3 basic testbench (tb_cmp.v) with four additions for
// the gate-level netlists:
//   1. SDF back-annotation. Compile with SDF_FILE defined, for example
//        ncvlog -DEFINE SDF_FILE=\"./netlist/cardinal_cmp.syn.sdf\"
//      (the makefile does this for make sim_syn / make sim_pnr) and the
//      testbench calls $sdf_annotate on the CMP instance at time 0. The
//      annotation messages go to sdf.log.
//   2. The clock period is a macro, CYCLE_TIME (ns). The makefile passes
//      the period used for synthesis (CLOCK_PERIOD); the default is 15.
//   3. The instruction and data words arrive at the cardinal_cmp inputs
//      IN_DELAY ns after they leave the memory models (default 1.0 ns,
//      the input delay of the synthesis constraints). The data memory is
//      synchronous to the testbench clock; without this delay a gate-level
//      netlist with a clock tree (post-layout) sees its d_in inputs change
//      before the clock reaches its flip-flops (hold violation).
//   4. The module name is a macro, TB_NAME (default tb_cardinal_cmp), so
//      that another testbench can include this file under its own name.
//
// The testbench
//   1. loads the instruction memory of node N (N = 0..15) from
//      "<prefix>.imem.N.fill" and its data memory from
//      "<prefix>.dmem.N.fill" (default prefix cmp_test; words that the
//      files do not set are 0),
//   2. holds reset for 5 cycles, then runs until every node has fetched
//      the end-of-program word 32'h0000_0000 (or until MAX_CYCLES). A node
//      that has fetched it keeps receiving 0,
//   3. waits 5 more cycles, prints the cycle count of every node and dumps
//      data memory locations 0-127 of node N to "<dump>.dmem.N.dump",
//   4. with +EXPECTED=<prefix>, compares each data memory with
//      "<prefix>.N.dump" and prints TEST PASSED or TEST FAILED. An x nibble
//      in an expected value is a don't-care (the hop field of a received
//      packet); with +UNORDERED=<lo>:<hi> the locations lo..hi are compared
//      as a set (packets arrive in a design-dependent order).
//
// Plusargs: +PREFIX=<prefix> +DUMP=<path> +EXPECTED=<prefix>
//           +UNORDERED=<lo>:<hi>
//
// The memories are simulation models and stay in the testbench; they are
// not part of the synthesized design. DO NOT change the cardinal_cmp
// instance: the ports are those of Figure 1 of the Phase 4 handout.
/////////////////////////////////////////////////////////////////////////////
`timescale 1ns/10ps

// Clock period in ns (the makefile passes the synthesis period)
`ifndef CYCLE_TIME
`define CYCLE_TIME 15
`endif
// Delay from the memory models to the cardinal_cmp inputs, in ns
`ifndef IN_DELAY
`define IN_DELAY 1.0
`endif
// Module name (tb_cardinal_cmp_pnr.v sets tb_cardinal_cmp_pnr)
`ifndef TB_NAME
`define TB_NAME tb_cardinal_cmp
`endif
// Upper bound on the program length in clock cycles
`define MAX_CYCLES 20000
// Number of nodes
`define NODES 16

// Memory models (provided, do not modify)
`include "./include/dmem.v"
`include "./include/imem.v"

module `TB_NAME;

reg CLK, RESET;

// One entry per node (node N = mesh coordinate (x = N % 4, y = N / 4))
wire [0:31] pc_out   [0:15];
wire [0:31] imem_out [0:15];
wire [0:31] inst_in  [0:15];   // at the cardinal_cmp inputs (IN_DELAY later)
wire [0:31] inst_mem [0:15];   // instruction word selected by the testbench
wire [0:31] addr_out [0:15];
wire [0:63] d_out    [0:15];
wire [0:63] d_in     [0:15];   // at the cardinal_cmp inputs (IN_DELAY later)
wire [0:63] dmem_out [0:15];   // at the data memory outputs
wire        memEn    [0:15];
wire        memWrEn  [0:15];

// A node that has fetched the end-of-program word keeps receiving 0.
reg [0:15] done;

integer cycle_number;

//// ******************** Module Instantiations ******************** \\\\

// Multiprocessor under test (top-level module name and port names are fixed)
cardinal_cmp CMP (
	.clk            (CLK),
	.reset          (RESET),
	.node0_inst_in   (inst_in[0]),
	.node0_d_in      (d_in[0]),
	.node0_pc_out    (pc_out[0]),
	.node0_d_out     (d_out[0]),
	.node0_addr_out  (addr_out[0]),
	.node0_memWrEn   (memWrEn[0]),
	.node0_memEn     (memEn[0]),
	.node1_inst_in   (inst_in[1]),
	.node1_d_in      (d_in[1]),
	.node1_pc_out    (pc_out[1]),
	.node1_d_out     (d_out[1]),
	.node1_addr_out  (addr_out[1]),
	.node1_memWrEn   (memWrEn[1]),
	.node1_memEn     (memEn[1]),
	.node2_inst_in   (inst_in[2]),
	.node2_d_in      (d_in[2]),
	.node2_pc_out    (pc_out[2]),
	.node2_d_out     (d_out[2]),
	.node2_addr_out  (addr_out[2]),
	.node2_memWrEn   (memWrEn[2]),
	.node2_memEn     (memEn[2]),
	.node3_inst_in   (inst_in[3]),
	.node3_d_in      (d_in[3]),
	.node3_pc_out    (pc_out[3]),
	.node3_d_out     (d_out[3]),
	.node3_addr_out  (addr_out[3]),
	.node3_memWrEn   (memWrEn[3]),
	.node3_memEn     (memEn[3]),
	.node4_inst_in   (inst_in[4]),
	.node4_d_in      (d_in[4]),
	.node4_pc_out    (pc_out[4]),
	.node4_d_out     (d_out[4]),
	.node4_addr_out  (addr_out[4]),
	.node4_memWrEn   (memWrEn[4]),
	.node4_memEn     (memEn[4]),
	.node5_inst_in   (inst_in[5]),
	.node5_d_in      (d_in[5]),
	.node5_pc_out    (pc_out[5]),
	.node5_d_out     (d_out[5]),
	.node5_addr_out  (addr_out[5]),
	.node5_memWrEn   (memWrEn[5]),
	.node5_memEn     (memEn[5]),
	.node6_inst_in   (inst_in[6]),
	.node6_d_in      (d_in[6]),
	.node6_pc_out    (pc_out[6]),
	.node6_d_out     (d_out[6]),
	.node6_addr_out  (addr_out[6]),
	.node6_memWrEn   (memWrEn[6]),
	.node6_memEn     (memEn[6]),
	.node7_inst_in   (inst_in[7]),
	.node7_d_in      (d_in[7]),
	.node7_pc_out    (pc_out[7]),
	.node7_d_out     (d_out[7]),
	.node7_addr_out  (addr_out[7]),
	.node7_memWrEn   (memWrEn[7]),
	.node7_memEn     (memEn[7]),
	.node8_inst_in   (inst_in[8]),
	.node8_d_in      (d_in[8]),
	.node8_pc_out    (pc_out[8]),
	.node8_d_out     (d_out[8]),
	.node8_addr_out  (addr_out[8]),
	.node8_memWrEn   (memWrEn[8]),
	.node8_memEn     (memEn[8]),
	.node9_inst_in   (inst_in[9]),
	.node9_d_in      (d_in[9]),
	.node9_pc_out    (pc_out[9]),
	.node9_d_out     (d_out[9]),
	.node9_addr_out  (addr_out[9]),
	.node9_memWrEn   (memWrEn[9]),
	.node9_memEn     (memEn[9]),
	.node10_inst_in  (inst_in[10]),
	.node10_d_in     (d_in[10]),
	.node10_pc_out   (pc_out[10]),
	.node10_d_out    (d_out[10]),
	.node10_addr_out (addr_out[10]),
	.node10_memWrEn  (memWrEn[10]),
	.node10_memEn    (memEn[10]),
	.node11_inst_in  (inst_in[11]),
	.node11_d_in     (d_in[11]),
	.node11_pc_out   (pc_out[11]),
	.node11_d_out    (d_out[11]),
	.node11_addr_out (addr_out[11]),
	.node11_memWrEn  (memWrEn[11]),
	.node11_memEn    (memEn[11]),
	.node12_inst_in  (inst_in[12]),
	.node12_d_in     (d_in[12]),
	.node12_pc_out   (pc_out[12]),
	.node12_d_out    (d_out[12]),
	.node12_addr_out (addr_out[12]),
	.node12_memWrEn  (memWrEn[12]),
	.node12_memEn    (memEn[12]),
	.node13_inst_in  (inst_in[13]),
	.node13_d_in     (d_in[13]),
	.node13_pc_out   (pc_out[13]),
	.node13_d_out    (d_out[13]),
	.node13_addr_out (addr_out[13]),
	.node13_memWrEn  (memWrEn[13]),
	.node13_memEn    (memEn[13]),
	.node14_inst_in  (inst_in[14]),
	.node14_d_in     (d_in[14]),
	.node14_pc_out   (pc_out[14]),
	.node14_d_out    (d_out[14]),
	.node14_addr_out (addr_out[14]),
	.node14_memWrEn  (memWrEn[14]),
	.node14_memEn    (memEn[14]),
	.node15_inst_in  (inst_in[15]),
	.node15_d_in     (d_in[15]),
	.node15_pc_out   (pc_out[15]),
	.node15_d_out    (d_out[15]),
	.node15_addr_out (addr_out[15]),
	.node15_memWrEn  (memWrEn[15]),
	.node15_memEn    (memEn[15])
	);

// Instruction memories (256 x 32, asynchronous read, word address = PC / 4)
// and data memories (256 x 64, synchronous), one pair per node
genvar g;
generate
	for (g = 0; g < `NODES; g = g + 1) begin : mem
		imem IM (.memAddr(pc_out[g][22:29]), .dataOut(imem_out[g]));
		dmem DM (.clk(CLK), .memEn(memEn[g]), .memWrEn(memWrEn[g]),
			.memAddr(addr_out[g][24:31]), .dataIn(d_out[g]), .dataOut(dmem_out[g]));
		assign inst_mem[g] = done[g] ? 32'd0 : imem_out[g];
		// Board/pad delay from the memories to the chip inputs
		assign #(`IN_DELAY) inst_in[g] = inst_mem[g];
		assign #(`IN_DELAY) d_in[g]    = dmem_out[g];
	end
endgenerate

//// ******************** Clock ******************** \\\\

always #(`CYCLE_TIME / 2.0) CLK = ~CLK;

//// ******************** Cycle Counter ******************** \\\\

always @(posedge CLK)
begin
	if (RESET)
		cycle_number <= 0;
	else
		cycle_number <= cycle_number + 1;
end

reg [8*256:1] prefix, dump_prefix, expected_prefix, file_name, imem_name, dmem_name, range_arg;
reg [8*256:1] line, word1, word2, word3, word4;
reg [0:63]    expected;
reg [0:63]    expected_set [0:255];   // expected values of the unordered range
reg [0:63]    actual_set   [0:255];
integer dump_fd, expected_fd;
integer i, j, k, node, address, checked, errors, n_fields;
integer lo, hi, count_expected, count_actual;
integer node_cycles [0:`NODES-1];
reg     finished, unordered;

//// ******************** Helpers ******************** \\\\

// Data memory word of one node
function [0:63] dmem_word;
	input integer node, address;
	begin
		case (node)
			 0: dmem_word = mem[0].DM.MEM[address];
			 1: dmem_word = mem[1].DM.MEM[address];
			 2: dmem_word = mem[2].DM.MEM[address];
			 3: dmem_word = mem[3].DM.MEM[address];
			 4: dmem_word = mem[4].DM.MEM[address];
			 5: dmem_word = mem[5].DM.MEM[address];
			 6: dmem_word = mem[6].DM.MEM[address];
			 7: dmem_word = mem[7].DM.MEM[address];
			 8: dmem_word = mem[8].DM.MEM[address];
			 9: dmem_word = mem[9].DM.MEM[address];
			10: dmem_word = mem[10].DM.MEM[address];
			11: dmem_word = mem[11].DM.MEM[address];
			12: dmem_word = mem[12].DM.MEM[address];
			13: dmem_word = mem[13].DM.MEM[address];
			14: dmem_word = mem[14].DM.MEM[address];
			default: dmem_word = mem[15].DM.MEM[address];
		endcase
	end
endfunction

// Instruction and data memory of one node set to 0
task clear_node;
	input integer node;
	integer k;
	begin
		for (k = 0; k < 256; k = k + 1)
			case (node)
				 0: begin mem[0].IM.MEM[k] = 32'd0; mem[0].DM.MEM[k] = 64'd0; end
				 1: begin mem[1].IM.MEM[k] = 32'd0; mem[1].DM.MEM[k] = 64'd0; end
				 2: begin mem[2].IM.MEM[k] = 32'd0; mem[2].DM.MEM[k] = 64'd0; end
				 3: begin mem[3].IM.MEM[k] = 32'd0; mem[3].DM.MEM[k] = 64'd0; end
				 4: begin mem[4].IM.MEM[k] = 32'd0; mem[4].DM.MEM[k] = 64'd0; end
				 5: begin mem[5].IM.MEM[k] = 32'd0; mem[5].DM.MEM[k] = 64'd0; end
				 6: begin mem[6].IM.MEM[k] = 32'd0; mem[6].DM.MEM[k] = 64'd0; end
				 7: begin mem[7].IM.MEM[k] = 32'd0; mem[7].DM.MEM[k] = 64'd0; end
				 8: begin mem[8].IM.MEM[k] = 32'd0; mem[8].DM.MEM[k] = 64'd0; end
				 9: begin mem[9].IM.MEM[k] = 32'd0; mem[9].DM.MEM[k] = 64'd0; end
				10: begin mem[10].IM.MEM[k] = 32'd0; mem[10].DM.MEM[k] = 64'd0; end
				11: begin mem[11].IM.MEM[k] = 32'd0; mem[11].DM.MEM[k] = 64'd0; end
				12: begin mem[12].IM.MEM[k] = 32'd0; mem[12].DM.MEM[k] = 64'd0; end
				13: begin mem[13].IM.MEM[k] = 32'd0; mem[13].DM.MEM[k] = 64'd0; end
				14: begin mem[14].IM.MEM[k] = 32'd0; mem[14].DM.MEM[k] = 64'd0; end
				default: begin mem[15].IM.MEM[k] = 32'd0; mem[15].DM.MEM[k] = 64'd0; end
			endcase
	end
endtask

// $readmemh into the memories of one node
task load_node;
	input integer       node;
	input [8*128-1:0]   imem_name, dmem_name;
	begin
		case (node)
			 0: begin $readmemh(imem_name, mem[0].IM.MEM); $readmemh(dmem_name, mem[0].DM.MEM); end
			 1: begin $readmemh(imem_name, mem[1].IM.MEM); $readmemh(dmem_name, mem[1].DM.MEM); end
			 2: begin $readmemh(imem_name, mem[2].IM.MEM); $readmemh(dmem_name, mem[2].DM.MEM); end
			 3: begin $readmemh(imem_name, mem[3].IM.MEM); $readmemh(dmem_name, mem[3].DM.MEM); end
			 4: begin $readmemh(imem_name, mem[4].IM.MEM); $readmemh(dmem_name, mem[4].DM.MEM); end
			 5: begin $readmemh(imem_name, mem[5].IM.MEM); $readmemh(dmem_name, mem[5].DM.MEM); end
			 6: begin $readmemh(imem_name, mem[6].IM.MEM); $readmemh(dmem_name, mem[6].DM.MEM); end
			 7: begin $readmemh(imem_name, mem[7].IM.MEM); $readmemh(dmem_name, mem[7].DM.MEM); end
			 8: begin $readmemh(imem_name, mem[8].IM.MEM); $readmemh(dmem_name, mem[8].DM.MEM); end
			 9: begin $readmemh(imem_name, mem[9].IM.MEM); $readmemh(dmem_name, mem[9].DM.MEM); end
			10: begin $readmemh(imem_name, mem[10].IM.MEM); $readmemh(dmem_name, mem[10].DM.MEM); end
			11: begin $readmemh(imem_name, mem[11].IM.MEM); $readmemh(dmem_name, mem[11].DM.MEM); end
			12: begin $readmemh(imem_name, mem[12].IM.MEM); $readmemh(dmem_name, mem[12].DM.MEM); end
			13: begin $readmemh(imem_name, mem[13].IM.MEM); $readmemh(dmem_name, mem[13].DM.MEM); end
			14: begin $readmemh(imem_name, mem[14].IM.MEM); $readmemh(dmem_name, mem[14].DM.MEM); end
			default: begin $readmemh(imem_name, mem[15].IM.MEM); $readmemh(dmem_name, mem[15].DM.MEM); end
		endcase
	end
endtask

// 1 if got equals expected on every bit where expected is not x
// (x nibbles in an expected value are don't-care bits)
function matches;
	input [0:63] got, expected;
	integer b;
	begin
		matches = 1;
		for (b = 0; b < 64; b = b + 1)
			if (expected[b] !== 1'bx && got[b] !== expected[b])
				matches = 0;
	end
endfunction

//// ******************** SDF back-annotation ******************** \\\\

`ifdef SDF_FILE
initial begin
	$display("Annotating %0s on %m.CMP", `SDF_FILE);
	$sdf_annotate(`SDF_FILE, CMP, , "sdf.log", "MAXIMUM");
end
`endif

//// ******************** Stimulus ******************** \\\\

initial
begin
	if (!$value$plusargs("PREFIX=%s", prefix)) prefix = "cmp_test";
	if (!$value$plusargs("DUMP=%s", dump_prefix)) dump_prefix = prefix;
	unordered = $value$plusargs("UNORDERED=%s", range_arg);
	lo = 0; hi = -1;
	if (unordered && $sscanf(range_arg, "%d:%d", lo, hi) != 2) begin
		$display("ERROR: +UNORDERED expects <lo>:<hi>");
		$finish;
	end

	// Unset memory words are 0; then load the programs and the data
	for (node = 0; node < `NODES; node = node + 1) begin
		clear_node(node);
		$sformat(imem_name, "%0s.imem.%0d.fill", prefix, node);
		$sformat(dmem_name, "%0s.dmem.%0d.fill", prefix, node);
		load_node(node, imem_name, dmem_name);
	end

	$display("Clock period %0.3f ns, input delay %0.3f ns", `CYCLE_TIME * 1.0, `IN_DELAY * 1.0);
	CLK      = 0;
	RESET    = 1;				// reset the multiprocessor
	finished = 0;
	done     = 0;
	for (k = 0; k < `NODES; k = k + 1) node_cycles[k] = -1;
	repeat (5) @(negedge CLK);		// hold reset for 5 cycles
	RESET = 0;

	// The last instruction of every program is 32'h0000_0000.
	while (!finished) begin
		@(negedge CLK);
		for (node = 0; node < `NODES; node = node + 1)
			if (!done[node] && imem_out[node] === 32'h00000000 && !RESET) begin
				done[node]        = 1;
				node_cycles[node] = cycle_number;
			end
		if (&done) begin
			finished = 1;
			$write("All nodes completed; node cycle counts:");
			for (node = 0; node < `NODES; node = node + 1) $write(" %0d", node_cycles[node]);
			$write("\n");
		end else if (cycle_number >= `MAX_CYCLES) begin
			finished = 1;
			$display("WARNING: not every node fetched the end-of-program word after %0d cycles (done, node 0..15: %b)",
				cycle_number, done);
		end
	end

	// Let the pipelines drain
	repeat (5) @(negedge CLK);

	// Dump data memory locations 0-127 of every node
	for (node = 0; node < `NODES; node = node + 1) begin
		$sformat(file_name, "%0s.dmem.%0d.dump", dump_prefix, node);
		dump_fd = $fopen(file_name);
		if (dump_fd == 0)
			$display("ERROR: cannot write %0s (does the directory exist?)", file_name);
		for (i = 0; i < 128; i = i + 1)
			$fdisplay(dump_fd, "Memory location #%d : %h ", i, dmem_word(node, i));
		$fclose(dump_fd);
	end
	$sformat(file_name, "%0s.dmem.N.dump", dump_prefix);
	$display("Data memories of the %0d nodes dumped to %0s", `NODES, file_name);

	// Compare with expected dumps ("Memory location # <n> : <hex>" lines)
	if ($value$plusargs("EXPECTED=%s", expected_prefix)) begin
		checked = 0;
		errors  = 0;
		for (node = 0; node < `NODES; node = node + 1) begin
			$sformat(file_name, "%0s.%0d.dump", expected_prefix, node);
			expected_fd = $fopen(file_name, "r");
			if (expected_fd == 0) begin
				$display("TEST FAILED: cannot open %0s", file_name);
				errors = errors + 1;
			end else begin
				for (k = 0; k < 256; k = k + 1) begin expected_set[k] = 64'bx; actual_set[k] = 64'bx; end
				line = 0;
				while ($fgets(line, expected_fd)) begin
					if ($sscanf(line, "%s %s %s %d %s %h", word1, word2, word3, address,
					            word4, expected) == 6 && expected !== 64'bx) begin
						checked = checked + 1;
						if (unordered && address >= lo && address <= hi) begin
							expected_set[address] = expected;
							actual_set[address]   = dmem_word(node, address);
						end else if (!matches(dmem_word(node, address), expected)) begin
							errors = errors + 1;
							$display("MISMATCH node %0d memory location %0d: expected %h, got %h",
								node, address, expected, dmem_word(node, address));
						end
					end
					line = 0;
				end
				$fclose(expected_fd);
				// The unordered range: every expected value must be found as
				// often as it is expected, and every found value must be one
				// of the expected values.
				if (unordered)
					for (i = lo; i <= hi; i = i + 1)
						if (expected_set[i] !== 64'bx) begin
							count_expected = 0; count_actual = 0;
							for (j = lo; j <= hi; j = j + 1) begin
								if (matches(expected_set[j], expected_set[i])) count_expected = count_expected + 1;
								if (matches(actual_set[j], expected_set[i]))   count_actual   = count_actual + 1;
							end
							if (count_expected != count_actual) begin
								errors = errors + 1;
								$display("MISMATCH node %0d locations %0d-%0d (any order): expected value %h found %0d time(s), expected %0d",
									node, lo, hi, expected_set[i], count_actual, count_expected);
							end
							count_actual = 0;
							for (j = lo; j <= hi; j = j + 1)
								if (expected_set[j] !== 64'bx && matches(actual_set[i], expected_set[j]))
									count_actual = count_actual + 1;
							if (count_actual == 0) begin
								errors = errors + 1;
								$display("MISMATCH node %0d memory location %0d: value %h is not among the expected values",
									node, i, actual_set[i]);
							end
						end
			end
		end
		if (checked == 0)
			$display("TEST FAILED: no memory locations found in %0s.N.dump", expected_prefix);
		else if (errors == 0)
			$display("TEST PASSED: all %0d memory locations match %0s.N.dump", checked, expected_prefix);
		else
			$display("TEST FAILED: %0d mismatches against %0s.N.dump", errors, expected_prefix);
	end
	$finish;
end

endmodule
