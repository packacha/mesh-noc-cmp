/////////////////////////////////////////////////////////////////////////////
// Filename    : tb_regress.v
// Description : Regression testbench for the Cardinal processor (Phase 2)
//
// Runs every program listed in a list file back to back in ONE simulation,
// the way the grading testbench does:
//   for each line "<imem.fill> <dmem.fill> <expected.dump>":
//     1. clears and loads both memories,
//     2. holds reset for 5 cycles (processor state left over from the
//        previous program must be cleared by reset),
//     3. runs until the end-of-program word 32'h0000_0000 is fetched (or
//        MAX_CYCLES), then 5 drain cycles,
//     4. compares data memory with the expected dump.
// Prints one PASS/FAIL line per program, the cycle counts and a summary.
//
// Same processor instance, memories, clock and end-of-program rule as
// tb/tb_cardinal_cpu.v.   Plusargs: +LIST=<file> (default tests/regress.list)
//
// Monitors (checked every cycle):
//   * memEn / memWrEn never X after reset; memWrEn only together with memEn
//   * pc_out stays word aligned
/////////////////////////////////////////////////////////////////////////////
`timescale 1ns/10ps

`define CYCLE_TIME 4
`define MAX_CYCLES 5000

`include "./include/dmem.v"
`include "./include/imem.v"

module tb_regress;

reg CLK, RESET;

wire [0:31] pc_out;
wire [0:31] inst_in;
wire [0:31] addr_out;
wire [0:63] d_out;
wire [0:63] d_in;
wire        memEn;
wire        memWrEn;

reg [8*256:1] list_file, imem_file, dmem_file, expected_file;
reg [8*256:1] line, word1, word2, word3, word4;
reg [0:63]    expected;
integer list_fd, expected_fd, n;
integer i, address, checked, errors;
integer cycle_number, total_cycles;
integer programs, failed, monitor_errors;
reg     finished;

cardinal_cpu CPU (
	.clk      (CLK),
	.reset    (RESET),
	.inst_in  (inst_in),
	.d_in     (d_in),
	.pc_out   (pc_out),
	.addr_out (addr_out),
	.memEn    (memEn),
	.memWrEn  (memWrEn),
	.d_out    (d_out)
	);

imem IM (
	.memAddr	(pc_out[22:29]),
	.dataOut	(inst_in)
	);

dmem DM (
	.clk		(CLK),
	.memEn		(memEn),
	.memWrEn	(memWrEn),
	.memAddr	(addr_out[24:31]),
	.dataIn		(d_out),
	.dataOut	(d_in)
	);

always #(`CYCLE_TIME / 2.0) CLK = ~CLK;

always @(posedge CLK)
begin
	if (RESET)
		cycle_number <= 0;
	else
		cycle_number <= cycle_number + 1;
end

// Interface monitors
always @(negedge CLK)
begin
	if (!RESET) begin
		if ((^{memEn, memWrEn}) === 1'bx) begin
			monitor_errors = monitor_errors + 1;
			$display("MONITOR: memEn/memWrEn unknown at %0t", $time);
		end
		if (memWrEn === 1'b1 && memEn !== 1'b1) begin
			monitor_errors = monitor_errors + 1;
			$display("MONITOR: memWrEn without memEn at %0t", $time);
		end
		if (pc_out[30:31] !== 2'b00) begin
			monitor_errors = monitor_errors + 1;
			$display("MONITOR: pc_out %h not word aligned at %0t", pc_out, $time);
		end
	end
end

initial
begin
	if (!$value$plusargs("LIST=%s", list_file)) list_file = "tests/regress.list";
	list_fd = $fopen(list_file, "r");
	if (list_fd == 0) begin
		$display("REGRESSION FAILED: cannot open %0s", list_file);
		$finish;
	end

	CLK            = 0;
	RESET          = 1;
	programs       = 0;
	failed         = 0;
	total_cycles   = 0;
	monitor_errors = 0;

	n = $fscanf(list_fd, "%s %s %s", imem_file, dmem_file, expected_file);
	while (n == 3) begin
		// Load the program; memory outside the files is cleared
		for (i = 0; i < 256; i = i + 1) begin
			IM.MEM[i] = 32'd0;
			DM.MEM[i] = 64'd0;
		end
		$readmemh(imem_file, IM.MEM);
		$readmemh(dmem_file, DM.MEM);

		RESET    = 1;
		finished = 0;
		repeat (5) @(negedge CLK);
		RESET = 0;

		while (!finished) begin
			@(negedge CLK);
			if (inst_in === 32'h00000000)
				finished = 1;
			else if (cycle_number >= `MAX_CYCLES) begin
				finished = 1;
				$display("WARNING: no end-of-program word fetched after %0d cycles", cycle_number);
			end
		end
		repeat (5) @(negedge CLK);

		// Compare with the expected dump
		checked = 0;
		errors  = 0;
		expected_fd = $fopen(expected_file, "r");
		if (expected_fd == 0)
			$display("cannot open %0s", expected_file);
		else begin
			line = 0;
			while ($fgets(line, expected_fd)) begin
				if ($sscanf(line, "%s %s %s %d %s %h", word1, word2, word3, address,
				            word4, expected) == 6) begin
					checked = checked + 1;
					if (DM.MEM[address] !== expected) begin
						errors = errors + 1;
						$display("  MISMATCH at memory location %0d: expected %h, got %h",
							address, expected, DM.MEM[address]);
					end
				end
				line = 0;
			end
			$fclose(expected_fd);
		end

		programs     = programs + 1;
		total_cycles = total_cycles + cycle_number - 5;
		if (checked == 0 || errors != 0) begin
			failed = failed + 1;
			$display("FAIL  %0s  (%0d of %0d locations differ, %0d cycles)",
				imem_file, errors, checked, cycle_number - 5);
		end else
			$display("PASS  %0s  (%0d cycles)", imem_file, cycle_number - 5);

		n = $fscanf(list_fd, "%s %s %s", imem_file, dmem_file, expected_file);
	end
	$fclose(list_fd);

	if (failed == 0 && monitor_errors == 0 && programs > 0)
		$display("REGRESSION PASSED: %0d programs, %0d cycles in total", programs, total_cycles);
	else
		$display("REGRESSION FAILED: %0d of %0d programs failed, %0d monitor errors",
			failed, programs, monitor_errors);
	$finish;
end

endmodule
