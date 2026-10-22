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

	always @(posedge clk) begin
		if (!reset && net_so && (net_do[63] == net_polarity)) begin   // assuming polarity bits should be opposite
			$display("FAIL %0t: net_so asserted on wrong polarity (vc=%b pol=%b)",
					$time, net_do[63], net_polarity); 
			errors = errors + 1;
		end
	end

	initial begin
		$dumpfile("tb_cardinal_nic.vcd");
        $dumpvars(0, tb_cardinal_nic);

		repeat (3) idle;
		reset = 1'b0;

		$display("--- Test 1: Reset, NIC ready to handshake ---");
		check(net_ri, 1'b1, "net_ri high after reset");
		check(net_so, 1'b0, "net_so low after reset");

		$display("--- Test 2: PE writes a packet, network takes it ---");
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
		wait (net_so);                      // add a timeout fork if this might hang
		check(net_do, 64'h1000_0000_DEAD_BEEF, "net_do matches written packet");
		@(negedge clk);
		net_off(2);
		pe_read(2'b11);
		@(posedge clk); #1;
		check(d_out, 64'd0, "out status empty after read");
		pe_off;

		$display("--- Test 3: PE writes multiple packets, test fullness ---");
		pe_write(2'b10, 64'h0000_0000_AAAA_AAAA);
		pe_write(2'b10, 64'h0000_0000_DEAD_BEEF);
		pe_off;
		net_read;                           // net_ro = 1
		wait (net_so);                      // add a timeout fork if this might hang
		check(net_do, 64'h0000_0000_AAAA_AAAA, "buffer never empties, Net read first data");
		@(negedge clk);
		net_off(2);

		
		$display("--- Test 4: Network to PE ---");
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

		$display("--- Test 5: Network writes multiple, test fullness ---");
		net_write(64'hAAAA_AAAA_AAAA_AAAA);
		net_write(64'h0000_0000_BEEF_DEAD);
		net_off(1);
		pe_read(2'b00);
		@(posedge clk); #1;
		check(d_out, 64'hAAAA_AAAA_AAAA_AAAA, "Buffer never empties: PE reads first data");
		pe_off;

		$display("--- Test 6: Simultaneous buffer behavior ---");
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
				wait (net_so);                      // add a timeout fork if this might hang
				check(net_do, 64'h0000_0000_AAAA_AAAA, "Net reads output buffer");
				@(negedge clk);
				net_off(2);
			end
			begin
				pe_read(2'b01);
				@(posedge clk); #1;
				check(d_out, 64'd1, "buffer empty: PE reads full");
				pe_read(2'b00);
				@(posedge clk); #1;
				check(d_out, 64'h0000_0000_DEAD_BEEF, "PE reads input buffer");
				pe_off;
			end
		join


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
