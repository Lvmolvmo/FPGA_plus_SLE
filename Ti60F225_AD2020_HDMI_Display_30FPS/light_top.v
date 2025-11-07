module light_q14_lut( 
  input  wire                  clk,
  input  wire [7:0]            idx,
  output reg  [15:0]           inv_q14
);

  reg [15:0] lut[0:255];
  initial $readmemh("C:/Users/86158/Desktop/fpga competition/Ti60F225_AD2020_HDMI_Display_30FPS/recip_q14_256.hex", lut);
  always @(posedge clk) begin
    inv_q14 <= lut[idx];
  end
endmodule

module light_top(
	input  wire clk,
	input  wire reset_n,
	input  wire [7:0] in_r, in_g, in_b,
	input  wire in_tvalid, in_tuser,
	input  wire light_en,
	input  wire curve_sel,
	output reg [7:0] out_r, out_g, out_b,
	output reg out_tvalid, out_tuser
);

wire [15:0] y = (in_r*8'd77 + in_g*8'd150 + in_b*8'd29) >> 8;
wire [7:0] y_out,y_ori;
wire [15:0] invY_q14;
wire proce_tvalid;
wire proce_tuser;
wire [23:0] gy_mul;
wire big_highlight;

light8to8_axis u_light(
	.clk(clk), .rstn(reset_n),
	.s_tvalid(in_tvalid), .s_tuser(in_tuser),
	.s_x(y), .light_en(light_en), .m_tvalid(proce_tvalid), .m_tuser(proce_tuser),
	.m_y(y_out), .y_ori(y_ori), .curve_sel(curve_sel), .big_highlight(big_highlight)
);

light_q14_lut u_light_q14_lut(.clk(clk), .idx(y_ori), .inv_q14(invY_q14));
assign gy_mul = y_out * invY_q14;
wire [31:0] r_mul = in_r * gy_mul;
wire [31:0] g_mul = in_g * gy_mul;
wire [31:0] b_mul = in_b * gy_mul;
wire [7:0]  r8 = (r_mul[31:14] > 8'd255) ? 8'd255 : r_mul[21:14];
wire [7:0]  g8 = (g_mul[31:14] > 8'd255) ? 8'd255 : g_mul[21:14];
wire [7:0]  b8 = (b_mul[31:14] > 8'd255) ? 8'd255 : b_mul[21:14];

always @(posedge clk or negedge reset_n) begin
  if(!reset_n) begin out_tvalid<=0;out_tuser<=0;out_r<=0;out_g<=0;out_b<=0;end
  else begin
    out_tvalid<=proce_tvalid; out_tuser<=proce_tuser;
	if(light_en == 1'b1)begin
	  out_r<=r8; out_g<=g8; out_b<=b8;
	end
	else if(light_en == 1'b0)begin
	  out_r<=in_r; out_g<=in_g; out_b<=in_b;
	end
  end
end


endmodule