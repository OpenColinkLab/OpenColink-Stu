module switch_2to1(
	input Sel_a  ,
	input Sel_b  ,
	input Data_a ,
	input Data_b  ,
	output reg Data_c  

);
//assign Data_c=   (Sel==0)?Data_a : Data_b ;
// 当Data_c的类型为wire时 assign Data_c = (Sel_a==0)?((Sel_b==0)?   Data_a : 0) : ((Sel_b==1)?Data_b:0);
//当 Data_c的类型为reg时如下赋值
always @(Sel_a or Sel_b or Data_a or Data_b)begin
		if(Sel_a==0)
			if(Sel_b==0)
				Data_c = Data_a;
			else
				Data_c = 0;
		else if (Sel_a==1)
			if(Sel_b==1)
				Data_c = Data_b;
			else
				Data_c = 0;
		end 
endmodule