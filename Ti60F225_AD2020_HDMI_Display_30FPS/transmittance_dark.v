//////////////////////////////////////////
//求暗通道最大值和折射率
//////////////////////////////////////////
`timescale 1ns / 1ps
module transmittance_dark(
	input         pixelclk       ,
	input         reset_n        ,
    input  [ 7:0] i_dark         ,
	input         i_vsync        ,
	input         i_valid        ,
//	input         i_de           ,
	input  [ 7:0] i_thre         ,
	output [ 7:0] o_dark_max     ,
    output [ 7:0] o_transmittance,  //大气光
	output        o_vsync        ,
	output        o_valid                                                                                                          
//	output        o_de                                                                                                       
     );
//parameter X0 = 8'd80;
//parameter W0 = 8'd166;//0.65 The multiplication factor is used to retain some fog, and at 1 o'clock, the fog is completely removed.
//parameter T0 = 8'd26;//0.1 
reg        vsync_r,vsync_r0,vsync_r1;
reg        valid_r,valid_r0,valid_r1;
//reg        de_r,de_r0,de_r1         ;
wire [7:0] dark_gray                ;
reg  [7:0] r_i_dark                 ;
reg  [7:0] max_dark                 ;
reg  [7:0] max_dark_data            ;
//wire       valid_pos                ;//negedge of vsync
//wire       valid_neg                ;//negedge of vsync
//wire       hsync_pos                ; 
reg [7:0]  transmittance_img        ;
reg [7:0]  transmittance            ;
reg [7:0]  transmittance_result     ;
       
always @(posedge pixelclk) begin
	valid_r <= i_valid;
	vsync_r <= i_vsync;
//	de_r    <= i_de;
	r_i_dark<= i_dark;
	
	valid_r0 <= valid_r;
	vsync_r0 <= vsync_r;
//	de_r0    <= de_r;
	
	valid_r1 <= valid_r0;
	vsync_r1 <= vsync_r0;
//	de_r1    <= de_r0;
end

assign dark_gray        = r_i_dark;//gray               
assign o_valid          = valid_r1            ;
assign o_vsync          = vsync_r1            ;
//assign o_de             = de_r1               ;
assign o_transmittance  = transmittance_result;  
assign o_dark_max       = max_dark_data       ;
wire    s_tvalid_r_end   =   (valid_r & ~i_valid) ? 1'b1 : 1'b0;   //EOL
reg [31:0] line_cnt;
always @(posedge pixelclk or negedge reset_n) begin
    if(!reset_n) begin line_cnt<=0; max_dark<= 8'b0; max_dark_data<= 8'b0;end
    else if(i_vsync==1'b1) begin
      if(i_valid) begin
        if(dark_gray > max_dark) max_dark<= dark_gray;
		else max_dark <= max_dark;
		max_dark_data <= 8'd255;
      end
      else if(s_tvalid_r_end == 1'b1) begin 
			line_cnt<=line_cnt+1'b1;
			if(line_cnt==10'd719)begin
				max_dark <= dark_gray;
				line_cnt<=0;
			end
			else max_dark <= max_dark;
	  end
	end
end
//-------------------------------------------------------------
// max dark
// max_dark_data
//-------------------------------------------------------------
//always @(posedge pixelclk) begin
//	if(!reset_n) begin
//		max_dark<= 8'b0;
//		max_dark_data<= 8'b0;
//	end
//	else if(vsync_pos==1'b1) max_dark <= dark_gray;
//	else if(de_r == 1'b1) begin
//		if(dark_gray > max_dark) max_dark<= dark_gray;
//		else max_dark <= max_dark;
//		max_dark_data <= max_dark;
//	end
//end
//-------------------------------------------------------------
// t1 img
// max_dark_data越大，越有可能是雾
// t(x)=1-wmin(minI(y)/A)
//-------------------------------------------------------------

always @(posedge pixelclk) begin
	if(!reset_n) begin
		transmittance_img<=0;
		transmittance <=0;  //透射比
	end
	else if(max_dark_data>8'd160 && max_dark_data<8'd170) begin
		transmittance<=dark_gray;                     //1
		transmittance_img <= 8'd255 - transmittance;
//		transmittance_img <= 1
	end
	else if(max_dark_data>8'd170 && max_dark_data<8'd180) begin
		transmittance<=(dark_gray[7:1]+dark_gray[7:2]+dark_gray[7:3]+dark_gray[7:4]);//0.9375
		transmittance_img <= 8'd255 - transmittance;
	end
	else if(max_dark_data>8'd180 && max_dark_data<8'd190) begin
		transmittance<=(dark_gray[7:1]+dark_gray[7:2]+dark_gray[7:3]);//0.875
		transmittance_img <= 8'd255 - transmittance;
	end
	else if(max_dark_data>8'd190 && max_dark_data<8'd200) begin
		transmittance<=(dark_gray[7:1]+dark_gray[7:2]+dark_gray[7:4]);//0.8125
		transmittance_img <= 8'd255 - transmittance;
	end
	else if(max_dark_data>8'd200 && max_dark_data<8'd210) begin
		transmittance<=(dark_gray[7:1]+dark_gray[7:2]+dark_gray[7:5]);//0.78125
		transmittance_img <= 8'd255 - transmittance;
	end
	else if(max_dark_data>8'd210 && max_dark_data<8'd220) begin
		transmittance<=(dark_gray[7:1]+dark_gray[7:2]);//0.75
		transmittance_img <= 8'd255 - transmittance;
	end
	else if(max_dark_data>8'd220 && max_dark_data<8'd230) begin
		transmittance<=(dark_gray[7:1]+dark_gray[7:3]+dark_gray[7:4]+dark_gray[7:5]);//0.725
		transmittance_img <= 8'd255 - transmittance;
	end
	else if(max_dark_data>8'd230 && max_dark_data<8'd240) begin
		transmittance<=(dark_gray[7:1]+dark_gray[7:3]+dark_gray[7:4]);//0.6875
		transmittance_img <= 8'd255 - transmittance;
	end
	else if(max_dark_data>8'd240) begin
		transmittance<=(dark_gray[7:1]+dark_gray[7:3]+dark_gray[7:6]);//0.65
		//transmittance<=(dark_gray[7:1]+dark_gray[7:5]+dark_gray[7:6]);//0.65
		//transmittance<=(dark_gray[7:1]);//0.65
		//transmittance<=(dark_gray[7:2]+dark_gray[7:3]);//0.65
		transmittance_img <= 8'd255 - transmittance;
	end
	else begin
		transmittance_img<=0;
		transmittance <=0;
	end
end
//-------------------------------------------------------------
// t2 img
//-------------------------------------------------------------
always @(posedge pixelclk) begin
	if(!reset_n) transmittance_result <=8'b0;
	else if(transmittance_img > i_thre) transmittance_result <=transmittance_img;  
	else transmittance_result <=i_thre;   
end

endmodule