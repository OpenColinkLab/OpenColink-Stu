`timescale  1ns/1ns
module tb_switch_2to1;

reg   Sel_a;
reg	  Sel_b  ;
reg   Data_a ;
reg   Data_b  ;
wire  Data_c  ;

initial begin
		Sel_a = 0;
		Sel_b = 0 ;
		Data_a = 0 ;
		Data_b = 1 ;
		#5
		Sel_a = 1;
		Sel_b = 0 ;
		Data_a = 0 ;
		Data_b = 1 ;
		#5
		Sel_a = 0;
		Sel_b = 1 ;
		Data_a = 1 ;
		Data_b = 0 ;
		#5
		Sel_a = 1;
		Sel_b = 1 ;
		Data_a = 1 ;
		Data_b = 0 ;
end
 switch_2to1  switch_2to1_inst(
	 .Sel_a        (Sel_a ),
	 .Sel_b        (Sel_b ),
	 .Data_a       (Data_a),
	 .Data_b       (Data_b),
	 .Data_c       (Data_c)
	 );
endmodule