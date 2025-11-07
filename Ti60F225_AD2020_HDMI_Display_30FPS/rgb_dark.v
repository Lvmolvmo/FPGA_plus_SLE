//////////////////////////////////////////
//求RGB分量的最小值
//即求出暗通道
//////////////////////////////////////////
`timescale 1ns / 1ps
module rgb_dark(
    input         pixelclk,
	input         reset_n ,
//    input  [23:0] i_rgb   ,
    input  [7:0]  in_r,
    input  [7:0]  in_g,
    input  [7:0]  in_b,
	input		  i_vsync ,
	input		  i_valid ,
//	input		  i_de    ,    
    output [ 7:0] o_dark  ,
	output        o_vsync ,
	output        o_valid                                                                                                   
//	output        o_de                                                                                                
);
  
reg        vsync_r,vsync_r0;
reg        valid_r,valid_r0;
//reg        de_r,de_r0      ;
wire [7:0] r               ;
wire [7:0] g               ;
wire [7:0] b               ;
reg  [7:0] b_r             ;
reg  [7:0] dark_r          ;
reg  [7:0] dark_r1         ;
       
always @(posedge pixelclk) begin
	vsync_r <= i_vsync;
	valid_r <= i_valid;
//	de_r    <= i_de; 
	vsync_r0 <= vsync_r;
	valid_r0 <= valid_r;
//	de_r0    <= de_r;
	b_r     <= b;
end

assign r        = in_r[7:0];
assign g        = in_g[7:0];
assign b        = in_b[7:0];
                
assign o_vsync  = vsync_r0;
assign o_valid  = valid_r0;
//assign o_de     = de_r0;
assign o_dark   = dark_r1;  
//-------------------------------------------------------------
// r g b dark
//-------------------------------------------------------------
always @(posedge pixelclk) begin
	if(!reset_n) dark_r<= 8'b0;
	else if(i_valid==1'b1) begin
		if(r>g) dark_r<= g; 
		else dark_r<= r;  
	end
	else dark_r<= 8'b0;
end

always @(posedge pixelclk) begin
	if(!reset_n) dark_r1<= 8'b0;
	else if(valid_r==1'b1) begin
		if(b_r>dark_r) dark_r1<= dark_r; 
		else dark_r1<= b_r;   
	end
	else dark_r1<= 8'b0;
end  

endmodule