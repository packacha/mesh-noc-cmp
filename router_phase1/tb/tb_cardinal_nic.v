/////////////////////////////////////////////////////////////////
//       testbench: tb_cardinal_nic.v
/////////////////////////////////////////////////////////////////
`timescale 1ns/1ps
module tb_cardinal_nic ;

	reg 	   clk;
	reg 	   reset;
	reg [1:0] addr;
	reg [63:0] d_in;
	wire [63:0] d_out;
	reg 	   nicEn;
	reg 	   nicEnWr;
	reg 	   net_si; //handshake signal from network: take packet
	wire 	   net_ri; //handshake signal to network: ready to recieve packet
	reg [63:0] net_di;
	wire 	   net_so; //handshake signal to network: sending packet out
	reg 	   net_ro; //handshake signal from network: ready for packet out
	wire [63:0] net_do;
	reg 	   net_polarity;

	initial begin
		clk = 1'b0;
		reset = 1'b1;
	end

	always begin
		#5 clk = ~clk;
	end

	always @(posedge clk) begin
		if (reset) net_polarity <=0;
		else net_polarity <= ~net_polarity;
	end

	task pe_read; 	//	pe_read(2'b00);
		input [1:0] ADDR;
	begin
		@(negedge clk);
		nicEn = 1'b1;
		nicEnWr = 1'b0;
		addr = ADDR;
	end
	endtask

	task pe_write; 	//	pe_write(2'b00, 64'd0);
		input [1:0] ADDR;
		input [63:0] D_IN;
	begin
		@(negedge clk);
		nicEn = 1'b1;
		nicEnWr = 1'b1;
		addr = ADDR;
		d_in = D_IN;
	end
	endtask

	task pe_off;//	pe_off();
	begin
		@(negedge clk);
		nicEn = 1'b0;
	end
	endtask

	task net_read; //	net_read();
	begin
		@(negedge clk);
		net_ro = 1'b1;
	end
	endtask

	task net_write; //	net_write(64'd0);
		input [63:0] NET_DI;
	begin
		@(negedge clk);
		net_si = 1'b1;
		net_di = NET_DI;
	end
	endtask

	task net_off; //	net_off(mode); 1 is no write, 2 is no read, default is both off
		input integer mode;
	begin
		@(negedge clk);
		if (mode == 1) net_si = 1'b0;
		else if (mode == 2) net_ro = 1'b0;
		else begin
			net_si = 1'b0;
			net_ro = 1'b0;
		end
	end
	endtask

	task idle;
	begin
		@(negedge clk);
		nicEn = 1'b0;
		nicEnWr = 1'b0;
		addr = 2'b0;
		d_in = 64'bxxxx_xxxx_xxxx_xxxx;
		net_ro = 1'b0;
		net_di = 64'bxxxx_xxxx_xxxx_xxxx;
		net_si = 1'b0;
	end
	endtask

	integer errors = 0;

	task check; // check(signal, 64'd0, "message");
		input [63:0]    actual, expected;
		input [8*40:1]  msg;              // Verilog string: 40 chars
	begin
	if (actual !== expected) begin
		errors = errors + 1;
		$display("FAIL %0t: %0s  got %h, expected %h", $time, msg, actual, expected);
	end else
		$display("pass %0t: %0s", $time, msg);
	end
	endtask

	task wait_net_so; // wait_net_so(max_cycles);
		input integer max_cycles;
		integer n;
	begin
		#1;
		n = 0;
		while (!net_so && n < max_cycles) begin
			@(posedge clk); #1;
			n = n + 1;
		end
		if (!net_so) begin
			errors = errors + 1;
			$display("FAIL %0t: timeout waiting for net_so", $time);
		end
	end
	endtask

	

	always @(posedge clk) begin
		if (!reset && net_so && (net_do[63] == net_polarity)) begin   // assuming polarity bits should be opposite
			$display("FAIL %0t: net_so asserted on wrong polarity (vc=%b pol=%b)",
					$time, net_do[63], net_polarity); 
			errors = errors + 1;
		end
	end

	initial begin
		#20000;
		$display("FAIL: global timeout");
		$finish;
	end

	integer test_num = 0;
	initial begin
		$dumpfile("tb_cardinal_nic.vcd");
        $dumpvars(0, tb_cardinal_nic);
		$shm_open("waves.shm");
		$shm_probe("AS");      // all signals, all levels below tb
		$timeformat(-9, 0, " ns", 0);

		repeat (3) idle;
		reset = 1'b0;

		$display("--- Test 1: Reset, NIC ready to handshake ---");
		test_num = 1;
		check(net_ri, 1'b1, "net_ri high after reset");
		check(net_so, 1'b0, "net_so low after reset");

		$display("--- Test 2: PE writes a packet, network takes it ---");
		test_num = 2;
		pe_read(2'b11);
		@(posedge clk); #1;                 
		check(d_out, 64'd0, "out status empty");

		pe_write(2'b10, 64'h1000_0000_DEAD_BEEF);
		pe_off;
		pe_read(2'b11);
		@(posedge clk); #1;
		check(d_out, 64'd1, "out status full after write");
		pe_off;

		net_read;                           // net_ro = 1
		wait_net_so(10);
		check(net_do, 64'h1000_0000_DEAD_BEEF, "net_do matches written packet");
		@(negedge clk);
		net_off(2);
		pe_read(2'b11);
		@(posedge clk); #1;
		check(d_out, 64'd0, "out status empty after read");
		pe_off;

		$display("--- Test 3: PE writes multiple packets, test fullness ---");
		test_num = 3;
		pe_write(2'b10, 64'h0000_0000_AAAA_AAAA);
		pe_write(2'b10, 64'h0000_0000_DEAD_BEEF);
		pe_off;
		pe_read(2'b11);
		@(posedge clk); #1;
		check(d_out, 64'd1, "out status still full after 2nd write");
		check(net_do, 64'h0000_0000_AAAA_AAAA, "net_do still holds first packet");
		pe_off;
		net_read;                           // net_ro = 1
		wait_net_so(10);
		check(net_do, 64'h0000_0000_AAAA_AAAA, "buffer never empties, Net read first data");
		@(negedge clk);
		net_off(2);
		pe_read(2'b11);
		@(posedge clk); #1;
		check(d_out, 64'd0, "out status empty after send");
		pe_off;
		net_read;                           // give 2nd packet every chance to leak out
		repeat (4) begin
			@(posedge clk); #1;
			check(net_so, 1'b0, "second packet never sent");
		end
		net_off(2);

		$display("--- Test 3b: Output blocked while net_ro = 0 ---");
		pe_write(2'b10, 64'h0000_0000_3333_3333);
		pe_off;
		repeat (4) begin                    // covers both polarities
			@(posedge clk); #1;
			check(net_so, 1'b0, "net_ro=0: net_so held low");
		end
		net_read;
		wait_net_so(10);
		check(net_do, 64'h0000_0000_3333_3333, "net_ro=1: packet goes out");
		@(negedge clk);
		net_off(2);

		$display("--- Test 3c: VC1 packet leaves only on polarity 0 ---");
		pe_write(2'b10, 64'h8000_0000_4444_4444);
		pe_off;
		net_read;
		wait_net_so(10);
		check(net_polarity, 1'b0, "VC1 sent on polarity 0");
		check(net_do, 64'h8000_0000_4444_4444, "VC1 packet data");
		@(negedge clk);
		net_off(2);

		
		$display("--- Test 4: Network to PE ---");
		test_num = 4;
		net_write(64'h0000_0000_BEEF_DEAD);
		net_off(1);
		@(posedge clk); #1;
		check(net_ri, 1'd0, "buffer full: handshake off");
		pe_read(2'b01);
		@(posedge clk); #1;
		check(d_out, 64'd1, "buffer full: PE reads full");
		pe_read(2'b00);
		@(posedge clk); #1;
		check(d_out, 64'h0000_0000_BEEF_DEAD, "PE reads input buffer");
		pe_read(2'b01);
		@(posedge clk); #1;
		check(d_out, 64'd0, "buffer empty: PE reads empty");
		pe_off;

		$display("--- Test 4b: Read empty input buffer ---");
		pe_read(2'b00);
		@(posedge clk); #1;
		check(d_out, 64'd0, "read of empty in buffer returns 0");
		pe_read(2'b01);
		@(posedge clk); #1;
		check(d_out, 64'd0, "in status stays empty");
		pe_off;

		$display("--- Test 5 (robustness): net_si asserted while net_ri = 0 ---");
		test_num = 5;
		net_write(64'hAAAA_AAAA_AAAA_AAAA);
		net_write(64'h0000_0000_BEEF_DEAD);
		net_off(1);
		pe_read(2'b00);
		@(posedge clk); #1;
		check(d_out, 64'hAAAA_AAAA_AAAA_AAAA, "Buffer never empties: PE reads first data");
		pe_off;

		$display("--- Test 6: Simultaneous buffer behavior ---");
		test_num = 6;
		reset = 1'b1;
		repeat (2) idle;
		reset = 1'b0;
		fork
			begin
				net_write(64'h0000_0000_DEAD_BEEF);
				net_off(1);
			end
			begin
				pe_write(2'b10, 64'h0000_0000_AAAA_AAAA);
				pe_off;
			end
		join
		fork
			begin
				net_read;                           // net_ro = 1
				wait_net_so(10);
				check(net_do, 64'h0000_0000_AAAA_AAAA, "Net reads output buffer");
				@(negedge clk);
				net_off(2);
			end
			begin
				pe_read(2'b01);
				@(posedge clk); #1;
				check(d_out, 64'd1, "buffer full: PE reads full");
				pe_read(2'b00);
				@(posedge clk); #1;
				check(d_out, 64'h0000_0000_DEAD_BEEF, "PE reads input buffer");
				pe_off;
			end
		join


		$display("--- Test 7: Reset clears state ---");
		test_num = 7;
		fork
			begin
				net_write(64'h0000_0000_1111_1111);
				net_off(1);
			end
			begin
				pe_write(2'b10, 64'h0000_0000_2222_2222);
				pe_off;
			end
		join
		@(posedge clk); #1;
		check(net_ri, 1'b0, "pre-reset: in buffer full");
		pe_read(2'b11);
		@(posedge clk); #1;
		check(d_out, 64'd1, "pre-reset: out buffer full");
		pe_off;

		reset = 1'b1;
		repeat (2) idle;
		reset = 1'b0;

		check(net_ri, 1'b1, "after reset: net_ri is high");
		pe_read(2'b01);
		@(posedge clk); #1;
		check(d_out, 64'd0, "after reset: in status empty");
		pe_read(2'b11);
		@(posedge clk); #1;
		check(d_out, 64'd0, "after reset: out status empty");
		pe_off;
		net_read;                           // net_ro high: nothing should go out
		repeat (2) begin
			@(posedge clk); #1;
			check(net_so, 1'b0, "after reset: net_so is low");
		end
		net_off(2);


		if (errors) $display("Encountered %d errors", errors);
		else $display("All tests passed!");
		$finish;
	end

	cardinal_nic  DUT (
		.clk(clk),
		.reset(reset),
		.addr(addr),
		.d_in(d_in),
		.d_out(d_out),
		.nicEn(nicEn),
		.nicEnWr(nicEnWr),
		.net_si(net_si),
		.net_ri(net_ri),
		.net_di(net_di),
		.net_so(net_so),
		.net_ro(net_ro),
		.net_do(net_do),
		.net_polarity(net_polarity)
	);
endmodule
