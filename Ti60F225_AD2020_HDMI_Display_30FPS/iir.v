// local_tonemap_iir_axis.v
module local_tonemap_iir_axis #(
  parameter W=1280
)(
  input  wire        clk, rstn,
  input  wire        s_tvalid, s_tuser,
  input  wire [7:0]  s_r, s_g, s_b,
  input  wire [7:0]  k_gain,      // 放大常数, 例如 128(=0.5)~256(=1.0)~384(=1.5)
  input  wire [7:0]  alpha_q1_7,  // 水平 IIR 系数, 0~127
  input  wire [7:0]  beta_q1_7,   // 垂直 IIR 系数
  input  wire [7:0]  smin_q1_7,   // 缩放因子下限，例如 64(=0.5)
  input  wire [7:0]  smax_q1_7,   // 上限，例如 192(=1.5)
  output reg         m_tvalid, m_tuser,
  output reg  [7:0]  m_r, m_g, m_b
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
  // 计算 Y
  wire [15:0] y_now = (s_r*8'd77 + s_g*8'd150 + s_b*8'd29) >> 8; // 0..255

  // 水平 IIR: Lh = Lh + α*(Y - Lh)
  reg [15:0] Lh;
  wire signed [15:0] dh = $signed({8'd0,y_now}) - $signed({8'd0,Lh[7:0]});
  wire signed [23:0] a_mul = $signed({1'b0,alpha_q1_7}) * dh; // Q1.7 * int
  wire [15:0] Lh_next = Lh + (a_mul >>> 7);

  // 垂直 IIR 需要存上一行 Lv_prev[x]，用 BRAM 实现
  reg [15:0] line_lv [0:W-1];
  reg [10:0] x;
  reg [15:0] Lv_prev, Lv;
  wire signed [15:0] dv = $signed({8'd0,Lh_next[7:0]}) - $signed({8'd0,Lv_prev[7:0]});
  wire signed [23:0] b_mul = $signed({1'b0,beta_q1_7}) * dv;
  wire [15:0] Lv_next = Lv_prev + (b_mul >>> 7);

  // 缩放因子 s = clamp( k/(Lv+eps) )
  // 近似：s ≈ (k_gain << 7) / (Lv+1)  → Q1.7
  wire [15:0] denom = (Lv_next[7:0]==8'd0) ? 16'd1 : {8'd0,Lv_next[7:0]};
  wire [23:0] num   = {k_gain,7'd0};  // k_gain in [0..255], <<7 -> Q1.7
  wire [15:0] s_q1_7 = (num / denom); // 用合成器的除法器；若想无除法可用查表或牛顿迭代
  wire [15:0] s_clamped = (s_q1_7[15:8] < smin_q1_7) ? {8'd0,smin_q1_7} :
                          (s_q1_7[15:8] > smax_q1_7) ? {8'd0,smax_q1_7} : s_q1_7;

  // 应用到 RGB：out = min(255, in * s)
  wire [7:0] r_mul = s_r ;
  wire [7:0] g_mul = s_g ;
  wire [7:0] b_mul = s_b ;
 // wire [7:0]  r8 = (r_mul[23:7] > 17'd255) ? 8'd255 : r_mul[14:7];
 // wire [7:0]  g8 = (g_mul[23:7] > 17'd255) ? 8'd255 : g_mul[14:7];
 // wire [7:0]  b8 = (b_mul[23:7] > 17'd255) ? 8'd255 : b_mul[14:7];
 // wire [7:0]  r8 = ((r_mul>>7) > 8'd255) ? 8'd255 : (r_mul>>7);
 // wire [7:0]  g8 = ((g_mul>>7) > 8'd255) ? 8'd255 : (g_mul>>7);
 // wire [7:0]  b8 = ((b_mul>>7) > 8'd255) ? 8'd255 : (b_mul>>7);
  wire [7:0]  r8 = s_r;
  wire [7:0]  g8 = s_g;
  wire [7:0]  b8 = s_b;
  reg [11:0] line_cnt;
  always @(posedge clk or negedge rstn) begin
    if(!rstn) begin
      m_tvalid<=0; m_tuser<=0; m_r<=0; m_g<=0; m_b<=0;
      Lh<=0; x<=0; Lv_prev<=0; Lv<=0;
    end else begin
      

      // 坐标推进
      if(line_cnt==10'd719) begin x <= 0; line_cnt<=0; end
      if(s_tvalid_r_end) begin x <= 0; line_cnt<=line_cnt+1'b1; end
      else if(s_tvalid) begin 
	    x <= x + 1'b1;
	  // IIR 更新
        Lh <= Lh_next;
        Lv_prev <= line_lv[x];
        Lv      <= Lv_next;
        line_lv[x] <= Lv_next; 

	  end
      // 输出
	  m_r<=r8; m_g<=g8; m_b<=b8;
      m_tvalid<=s_tvalid; m_tuser<=s_tuser;

    end
  end
endmodule