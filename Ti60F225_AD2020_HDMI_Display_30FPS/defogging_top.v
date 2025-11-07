`timescale 1ns / 1ps

module defogging_top (
	input		  pixelclk     ,	//像素时钟                 vga_sync_clk
	input         reset_n      ,	//低电平复位               rstn
//	input  [23:0] i_rgb        ,	//原始图像像素数据          ram_data
    input  [7:0]  in_r,
    input  [7:0]  in_g,
    input  [7:0]  in_b,
	input		  i_valid      ,	//原始图像行同步        
	input		  i_vsync      ,	//原始图像场同步            vsync
//	input		  i_de         ,	//原始图像数据有效          image_valid
	input  [7:0]  i_thre       ,	//大气光阈值,初始值为8'd26  
//	output [23:0] o_defog_rgb  ,	//去雾图像像素数据          sobel_data
    output [7:0]  out_r,
    output [7:0]  out_g,
    output [7:0]  out_b,
	output		  o_defog_valid,	//去雾图像行同步
	output		  o_defog_vsync 	//去雾图像场同步    
//	output		  o_defog_de    	//去雾图像数据有效          sobel_valid        
);

wire [ 7:0] o_dark         ;
wire		o_valid        ;
wire		o_vsync        ;
//wire		o_de           ;
wire [7: 0] dark_max       ;
wire [7:0]  o_transmittance;
wire		o_valid_1      ;
wire		o_vsync_1      ;
//wire		o_de_1         ;
wire        r_defog_hs     ;
wire        r_defog_vs     ;
//wire        r_defog_de     ;
wire [23:0] r_defog_rgb    ;

//////////////////////////////////////////
//求RGB分量的最小值
//即求出暗通道
//////////////////////////////////////////   	
rgb_dark u_rgb_dark(
    .pixelclk(pixelclk),
	.reset_n (reset_n ),
//  	.i_rgb   (i_rgb   ),
    .in_r(in_r),
    .in_g(in_g),
    .in_b(in_b),
	.i_valid (i_valid),
	.i_vsync (i_vsync ),
//	.i_de    (i_de    ),	   
    .o_dark  (o_dark  ),
	.o_valid (o_valid),
	.o_vsync (o_vsync )                                                                                                  
//	.o_de    (o_de    )                                                                                                
);	

//////////////////////////////////////////
//求暗通道最大值和折射率
//////////////////////////////////////////	
transmittance_dark u_transmittance_dark(
    .pixelclk       (pixelclk        ),
	.reset_n        (reset_n         ),
  	.i_dark         (o_dark          ),
	.i_valid        (o_valid         ),
	.i_vsync        (o_vsync         ),
//	.i_de           (o_de            ),
	.i_thre         (i_thre          ),
	.o_dark_max     (dark_max        ),
    .o_transmittance(o_transmittance ),
	.o_valid        (o_valid_1       ),
	.o_vsync        (o_vsync_1       )                                                                                                
//	.o_de           (o_de_1          )                                                                                               
);	

//////////////////////////////////////////
//去雾,判断为雾点则被算法取代像素值
//判断为非雾点则填充原始的像素值
//////////////////////////////////////////
defogging u_defogging(
    .pixelclk       (pixelclk       ),
	.reset_n        (reset_n        ),
//  	.i_rgb          (i_rgb          ),
    .in_r(in_r),
    .in_g(in_g),
    .in_b(in_b),
	.i_transmittance(o_transmittance),
	.dark_max       (dark_max       ),
	.i_valid        (o_valid_1      ),
	.i_vsync        (o_vsync_1      ),
//	.i_de           (o_de_1         ),	   
//    .o_defogging    (o_defog_rgb    ),
    .out_r(out_r),
    .out_g(out_g),
    .out_b(out_b),
	.o_valid        (o_defog_valid  ),
	.o_vsync        (o_defog_vsync  )                                                                                                  
//	.o_de           (o_defog_de     )                                                                                               
);

endmodule
