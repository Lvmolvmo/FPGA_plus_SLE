//////////////////////////////////////////
//去雾,判断为雾点则被算法取代像素值
//判断为非雾点则填充原始的像素值
//////////////////////////////////////////
`timescale 1ns / 1ps
module defogging(
    input         pixelclk       ,
	input         reset_n        ,
//    input  [23:0] i_rgb          ,
    input  [7:0]  in_r,
    input  [7:0]  in_g,
    input  [7:0]  in_b,
	input  [ 7:0] i_transmittance,
	input  [ 7:0] dark_max       ,
	input         i_valid        ,
	input         i_vsync        ,
//	input         i_de           ,     
//	output [23:0] o_defogging    ,
    output [7:0]  out_r,
    output [7:0]  out_g,
    output [7:0]  out_b,
	output        o_valid        ,
	output        o_vsync                                                                                                          
//	output        o_de                                                                                                       
);
     
parameter DEVIDER = 255*16;
     
reg         valid_r,valid_r0           ;
reg         vsync_r,vsync_r0           ;
//reg         de_r,de_r0                 ;
reg  [23:0] rgb_r0,rgb_r1,rgb_r2,rgb_r3;//delay 4 clock
reg  [7:0]  in_r_r0,in_r_r1,in_r_r2,in_r_r3;
reg  [7:0]  in_g_r0,in_g_r1,in_g_r2,in_g_r3;
reg  [7:0]  in_b_r0,in_b_r1,in_b_r2,in_b_r3;
wire [7: 0] r                          ;
wire [7: 0] g                          ;
wire [7: 0] b                          ;
wire [7: 0] transmittance_gray         ;
reg  [19:0] r_r                        ;
reg  [19:0] r_g                        ;
reg  [19:0] r_b                        ;
							           
wire        r_flag                     ;
wire        g_flag                     ;
wire        b_flag                     ;
				                       
reg [11:0]  mult1                      ;
reg [15:0]  mult2                      ;
reg [15:0]  mult_r                     ;
reg [15:0]  mult_g                     ;
reg [15:0]  mult_b                     ;

assign r_flag = (i_valid == 1'b1 && mult2>mult_r)?1'b1:1'b0;
assign g_flag = (i_valid == 1'b1 && mult2>mult_g)?1'b1:1'b0;
assign b_flag = (i_valid == 1'b1 && mult2>mult_b)?1'b1:1'b0;
      
always @(posedge pixelclk) begin
	valid_r <= i_valid;
	vsync_r <= i_vsync;
//	de_r    <= i_de;
	
	valid_r0 <= valid_r;
	vsync_r0 <= vsync_r;
//	de_r0    <= de_r; 
	
//	rgb_r0 <=i_rgb;
//	rgb_r1 <=rgb_r0;
//	rgb_r2 <=rgb_r1;
//	rgb_r3 <=rgb_r2; 

    in_r_r0 <= in_r;
    in_r_r1 <= in_r_r0;
    in_r_r2 <= in_r_r1;
    in_r_r3 <= in_r_r2; 
    
    in_g_r0 <= in_g;
    in_g_r1 <= in_g_r0;
    in_g_r2 <= in_g_r1;
    in_g_r3 <= in_g_r2;
    
    in_b_r0 <= in_b;
    in_b_r1 <= in_b_r0;
    in_b_r2 <= in_b_r1;
    in_b_r3 <= in_b_r2;
end

assign r = in_r_r3;
assign g = in_g_r3;
assign b = in_b_r3;

assign transmittance_gray = i_transmittance;//transmittance gray
              
assign o_valid  = valid_r;
assign o_vsync  = vsync_r;
//assign o_de     = de_r0;

//assign o_defogging = {r_r[19:12],r_g[19:12],r_b[19:12]};  
assign out_r = r_r[19:12];
assign out_g = r_g[19:12];
assign out_b = r_b[19:12];

always @(posedge pixelclk or negedge reset_n) begin
	if(!reset_n) begin
		r_r <= 'b0;
		r_g <= 'b0;
		r_b <= 'b0;
		mult1 <= 12'b0;
		mult2 <= 16'b0;
		mult_r <= 16'b0;
		mult_g <= 16'b0;
		mult_b <= 16'b0;
	end
	else begin
		mult1 <= DEVIDER/transmittance_gray;
		mult2 <= (255-transmittance_gray)*dark_max;
		mult_r <= r*255;
		mult_g <= g*255;
		mult_b <= b*255;
		
		r_r <= (r_flag == 1'b1)?{r,12'b0}:(mult_r-mult2)*mult1;
		r_g <= (g_flag == 1'b1)?{g,12'b0}:(mult_g-mult2)*mult1;
		r_b <= (b_flag == 1'b1)?{b,12'b0}:(mult_b-mult2)*mult1;
	end
end

endmodule