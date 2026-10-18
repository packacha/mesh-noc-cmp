module tb_mesh;

	initial
		
	always
		
	initial begin
		$monitor($time,"",);
		#20 $finish;
	end

	gold_mesh_4x4 #(parameter PACKET_SIZE = 64) dut(
   //insert ports
	);
endmodule
