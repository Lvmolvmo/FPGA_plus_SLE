// ae_pi_axis.v
module ae_q14_lut( 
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

module ae_pi_axis #(
  parameter W=1280, H=720
)(
  input  wire        clk, rstn,
  // in: RGB888 or 8bit R/G/B
  input  wire        s_tvalid, s_tuser,
  input  wire [7:0]  s_r, s_g, s_b,

  // cfg
  input  wire [7:0]  y_target,       // 建议 100~120
  input  wire [7:0]  y_en,
//  input  wire [15:0] kp_q8_8,        // 例如 0.50 -> 0x0080
//  input  wire [15:0] ki_q8_8,        // 例如 0.05 -> 0x000C
//  input  wire [15:0] gmin_q8_8,      // 0.50 -> 0x0080
//  input  wire [15:0] gmax_q8_8,      // 2.50 -> 0x0280
//  input  wire [15:0] max_step_q8_8,  // 每帧最大变化量，例 0.06 -> 0x000F
  input  wire        enable,         // 1使能
  input  wire [15:0] alpha,

  // out
  output reg         m_tvalid, m_tuser,
  output reg  [7:0]  m_r, m_g, m_b,
//  output reg  [15:0] g_q8_8_dbg,      // 当前数字增益（HUD 可显示）
  output reg  [31:0] sumY,
  output reg  [31:0] pixcnt,
  output reg  [7:0]  y_avg,
  output reg  [31:0] line_cnt=0,
  output wire [15:0] invY_q14,
  output wire [23:0] gy_mul,
  output wire [7:0]  ae_data,
  output reg  [23:0] gain_y
);

  reg     s_tvalid_r;
  always@(posedge clk or negedge rstn)
  begin
      if(!rstn)
          s_tvalid_r <= 0;
      else
          s_tvalid_r <= s_tvalid;
  end
  wire    s_tvalid_r_end   =   (s_tvalid_r & ~s_tvalid) ? 1'b1 : 1'b0;   //EOL
  
  // ---- 亮度统计 ----
  // Y = (77R + 150G + 29B) >> 8
  wire [15:0] y_now = (s_r*8'd77 + s_g*8'd150 + s_b*8'd29) >> 8;
//  reg  [31:0] sumY; reg [21:0] pixcnt;     // 720p 全帧像素 < 2^20
//  reg  [7:0]  y_avg; reg [31:0] line_cnt;
  always @(posedge clk or negedge rstn) begin
    if(!rstn) begin sumY<=0; pixcnt<=0; y_avg<=0; line_cnt<=0; end
    else if(s_tuser==1'b1) begin
      if(s_tvalid) begin
          sumY   <= sumY + y_now;
          pixcnt <= pixcnt + 1'b1;
      end
      else if(s_tvalid_r_end == 1'b1 && (pixcnt!=0)) begin 
			line_cnt<=line_cnt+1'b1;
			//y_avg <= sumY / pixcnt; 
			if(line_cnt==10'd719)begin
				sumY<=0; pixcnt<=0;
				line_cnt<=0;
				y_avg <= sumY / pixcnt;
			end
	  end
	 end
  end
  ae_q14_lut ae_q14_lut_y(.clk(clk), .idx(y_avg), .inv_q14(invY_q14));
  wire [7:0] y_target_r;
  assign y_target_r = (y_en) ? y_target : 8'd100;
  assign gy_mul = y_target * invY_q14;
  //reg [23:0] gain_y;
  //assign gain_y = (gy_mul > gain_y) ? (gain_y + ((gy_mul - gain_y) * 16'd16384) >> 14) : /*(gain_y + ((gain_y - gy_mul) * 16'd16384) >> 14)*/16'd16384;
  function [23:0] ema_q14(input [23:0] g, input [23:0] star, input [15:0] alpha);
    reg [47:0] diff; reg [47:0] delta;
    begin
      //diff  = $signed({{1{1'b0}},star[30:0]}) - $signed({{1{1'b0}},g[30:0]});
	  diff = (star > g) ? (star - g) : ( g - star );
      delta = (diff * alpha) >> 14;
      ema_q14 = (star > g) ? (g + delta) : (g - delta);
    end
  endfunction
  always @(posedge clk or negedge rstn) begin
    if(!rstn) begin gain_y <= 16'd16384; end
    else if(line_cnt==10'd719) begin
	  if(sumY!=0)  gain_y <= ema_q14(gain_y, gy_mul, alpha); 
    end
  end
//  // ---- PI 控制（帧边界更新，下一帧生效） ----
//  reg signed [15:0] g_q8_8   = 16'h0100;  // 初始 1.00
//  reg signed [23:0] integ_q8_8 = 0;       // 积分项，保留更宽位
//  function [15:0] clamp16(input signed [23:0] x, input [15:0] mn, input [15:0] mx);
//    begin
//      if(x < $signed({8'd0,mn})) clamp16 = mn;
//      else if(x > $signed({8'd0,mx})) clamp16 = mx;
//      else clamp16 = x[15:0];
//    end
//  endfunction

//  // 限速
//  function [15:0] limit_step(input signed [15:0] prev, input signed [15:0] next, input [15:0] step);
//    reg signed [15:0] d; begin
//      d = next - prev;
//      if(d > $signed(step))  limit_step = prev + step;
//      else if(d < -$signed(step)) limit_step = prev - step;
//      else limit_step = next;
//    end
//  endfunction

//  wire signed [9:0]  e       = $signed({2'b0,y_target}) - $signed({2'b0,y_avg});
//  wire signed [23:0] p_term  = $signed({6'd0,kp_q8_8}) * e;      // Q8.8 * int -> Q8.8<<?
//  wire signed [23:0] i_term  = $signed({6'd0,ki_q8_8}) * e;

//  always @(posedge clk or negedge rstn) begin
//    if(!rstn) begin g_q8_8<=16'h0100; integ_q8_8<=0; end
//    else if(s_tvalid && s_tuser) begin // 帧起点更新
//      if(enable) begin
//        integ_q8_8 <= integ_q8_8 + i_term; // 简易积分（可加夹限）
//        // p_term/i_term 当前是 Q8.8<<? 这里右移 8 对齐
//        // next = g + (p+i)>>8
//        // 更严谨可做饱和，简化起见：
//        reg signed [23:0] next_q8_8;
//        next_q8_8 = $signed({8'd0,g_q8_8}) + ((p_term + i_term) >>> 8);
//        // 夹限 + 限速
//        g_q8_8    <= limit_step(
//                        g_q8_8,
//                        clamp16(next_q8_8, gmin_q8_8, gmax_q8_8),
//                        max_step_q8_8
//                      );
//      end
//    end
//  end

  // ---- 应用数字增益（对 R/G/B 等比例缩放）----
  wire [31:0] r_mul = s_r * gain_y;
  wire [31:0] g_mul = s_g * gain_y;
  wire [31:0] b_mul = s_b * gain_y;
  
  wire [7:0]  r8 = (r_mul[31:14] > 8'd255) ? 8'd255 : r_mul[21:14];
  wire [7:0]  g8 = (g_mul[31:14] > 8'd255) ? 8'd255 : g_mul[21:14];
  wire [7:0]  b8 = (b_mul[31:14] > 8'd255) ? 8'd255 : b_mul[21:14];

  always @(posedge clk or negedge rstn) begin
    if(!rstn) begin m_tvalid<=0;m_tuser<=0;m_r<=0;m_g<=0;m_b<=0;end
    else begin
      m_tvalid<=s_tvalid; m_tuser<=s_tuser;
	  if(enable == 1'b1)begin
		m_r<=r8; m_g<=g8; m_b<=b8;
	  end
	  else if(enable == 1'b0)begin
		m_r<=s_r; m_g<=s_g; m_b<=s_b;
	  end
    end
  end
endmodule