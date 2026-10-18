`include "./include/gscl45nm.v"

module tb_mesh;

	initial
		
	always
		
	initial begin
		$monitor($time,"",);
		#20 $finish;
	end
	initial begin
		$sdf_annotate("./netlist/frequency_divider_by3_syn.sdf", freq1,,"sdf.log","MAXIMUM","1.0:1.0:1.0", "FROM_MAXIMUM");	//http://www.pldworld.com/_hdl/2/_ref/se_html/manual_html/c_sdf10.html
		$enable_warnings;
		$log("ncsim.log");
	end
	
	gold_mesh_4x4 #(parameter PACKET_SIZE = 64) dut(
   //insert ports
	);
endmodule

