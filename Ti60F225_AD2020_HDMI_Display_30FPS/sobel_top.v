module sobel_top(
	input wire clk,
	input wire reset_n,
	input wire [7:0] in_r,in_g,in_b,
	input wire in_tvalid,in_tuser,
	input wire sobel_en,
	input wire [7:0] thre, 
	output wire [7:0] out_r,out_g,out_b,
	output wire out_tvalid,out_tuser
);

wire [15:0] y = (in_r*8'd77 + in_g*8'd150 + in_b*8'd29) >> 8;
wire [7:0] y_out;

sobel u_sobel(
	.clk(clk), .reset_n(reset_n),
	.data_in(y), .data_in_valid(in_tvalid), .data_in_vs(in_tuser),
	.data_out(y_out), .data_out_valid(out_tvalid), .data_out_vs(out_tuser), .thre(thre)
);

assign out_r=(sobel_en) ? y_out : in_r;
assign out_g=(sobel_en) ? y_out : in_g;
assign out_b=(sobel_en) ? y_out : in_b;

endmodule