module recip_q14_lut #(parameter INDEX_BITS=11)( // 2^11=2048
  input  wire                  clk,
  input  wire [INDEX_BITS-1:0] idx,   // 归一化到 [2^(n) .. 2^(n+1)-1] 的上半区
  output reg  [15:0]           inv_q14
);
  // 例：idx ∈ [1024..2047]，LUT 大小 1024
  reg [15:0] lut[0:(1<<(INDEX_BITS-1))-1];
  initial $readmemh("C:/Users/86158/Desktop/fpga competition/Ti60F225_AD2020_HDMI_Display_30FPS/recip_q14_1024.hex", lut);
  always @(posedge clk) begin
    inv_q14 <= lut[idx - (1<<(INDEX_BITS-1))];
  end
endmodule

module awb_grayworld_axis #(parameter W=1280, H=720)(
  input  wire clk, rstn,
  input  wire s_tvalid, s_tuser,
  input  wire [7:0] s_r, s_g, s_b,
  input  wire [15:0] alpha, // EMA 系数 Q2.14 (1/8 = 0x0200)
  input  wire awb_en,
  output reg  m_tvalid, m_tuser,
  output reg  [7:0] m_r, m_g, m_b
); 
  reg     s_tuser_r;
  always@(posedge clk or negedge rstn)
  begin
      if(!rstn)
          s_tuser_r <= 0;
      else
          s_tuser_r <= s_tuser;
  end
  wire    s_tuser_r_rising   =   (~s_tuser_r & s_tuser & ~s_tvalid) ? 1'b1 : 1'b0;   //SOF
  wire    s_tuser_r_end   =   (s_tuser_r & ~s_tuser & ~s_tvalid) ? 1'b1 : 1'b0;
  reg     s_tvalid_r;
  always@(posedge clk or negedge rstn)
  begin
      if(!rstn)
          s_tvalid_r <= 0;
      else
          s_tvalid_r <= s_tvalid;
  end
  wire    s_tvalid_r_end   =   (s_tvalid_r & ~s_tvalid) ? 1'b1 : 1'b0;   //EOL
  // 帧内累加（可抽样，例如只计奇偶像素减少负载；这里全量）
  reg [31:0] SR, SG, SB;
  reg [31:0] cnt;
  reg [31:0] line_cnt;
  always @(posedge clk or negedge rstn) begin
    if(!rstn) begin SR<=0; SG<=0; SB<=0; end
	else if(s_tuser == 1'b1)begin
		if(s_tvalid) begin
		  SR <= SR + s_r;
		  SG <= SG + s_g;
		  SB <= SB + s_b;
		  if(s_r>0&&s_g>0&&s_b>0)
		  cnt<= cnt+ 1'b1;
		end
		else if(s_tvalid_r_end == 1'b1) begin 
			line_cnt<=line_cnt+1'b1;
		    if(line_cnt==10'd719)begin
				line_cnt<=0;
				cnt<=0;
				SR<=0; SG<=0; SB<=0;
			end			
		end  
	end
	
	//else if(s_tuser_r_end == 1'b1) line_cnt<=1'b0;
  end

  // —— 在下一帧帧起（tuser=1）锁存上一帧的累加并更新增益
  reg [31:0] SR_l, SG_l, SB_l;
  reg [15:0] gain_r = 16'd16384; // Q2.14，初值1.0
  reg [15:0] gain_b = 16'd16384;
 

  // 归一化：把 x 左移/右移到[1024..2047]，返回 idx 与 shift
  function [4:0] norm_shift(input [31:0] x);
    integer k;
    begin
      k=0;
      if(x==0) norm_shift=5'd0;
      else begin
        // 让 x 位于 [2^10,2^11) → idx 11位
        while(x>>(10+k+1)) k=k+1; // 找到最高位落在 >=2^11 时缩回
        norm_shift = (x < 1024) ? 5'd0 : k[4:0];
      end
    end
  endfunction

  wire [4:0] sh_r = norm_shift(SR);
  wire [4:0] sh_b = norm_shift(SB);
  wire [4:0] sh_g = norm_shift(SG);
  // 拆分写法
  wire [31:0] sr_shifted = SR >> sh_r;
  wire [10:0] idx_r = (SR==0) ? 11'd1024 : sr_shifted[10:0];
  wire [31:0] sb_shifted = SB >> sh_b;
  wire [10:0] idx_b = (SB==0) ? 11'd1024 : sb_shifted[10:0] ;
  wire [31:0] sg_shifted = SG >> sh_g;
  wire [10:0] idx_g = (SG==0) ? 11'd1024 : sg_shifted[10:0];

  wire [15:0] invR_q14, invB_q14;
  recip_q14_lut #(.INDEX_BITS(11)) u_lut_r(.clk(clk), .idx(idx_r), .inv_q14(invR_q14));
  recip_q14_lut #(.INDEX_BITS(11)) u_lut_b(.clk(clk), .idx(idx_b), .inv_q14(invB_q14));

  // 目标增益：gain* = (SG * inv(SR)) << 调整移位
  // SG 可同样归一化以减少乘法位宽；简单起见直接乘 32x16 → 48 位
  wire [47:0] gr_mul = idx_g * invR_q14;  // Q2.14
  wire [47:0] gb_mul = idx_g * invB_q14;

  // 将(>>sh_r)折算回去：inv(SR) ≈ LUT(idx_r) >> sh_r
  wire [31:0] gainR_star_q14 = (gr_mul<<sh_g)>>sh_r; // 48→32，留有余量
  wire [31:0] gainB_star_q14 = (gb_mul<<sh_g)>>sh_b;

  // EMA：gain = gain + α*(star - gain)
  function [15:0] ema_q14(input [15:0] g, input [31:0] star, input [15:0] alpha);
    reg signed [31:0] diff; reg [31:0] delta;
    begin
      diff  = $signed({{16{1'b0}},star[15:0]}) - $signed({{16{1'b0}},g});
      delta = (diff * alpha) >>> 14;
      ema_q14 = g + delta[15:0];
    end
  endfunction

  always @(posedge clk or negedge rstn) begin
    if(!rstn) begin SR_l<=0;SG_l<=0;SB_l<=0; gain_r<=16'd16384; gain_b<=16'd16384; end
    else if(s_tvalid_r_end == 1'b1 && cnt==20'd921600) begin
      SR_l <= SR; SG_l <= SG; SB_l <= SB; 
	  if(SR!=0)  gain_r <= ema_q14(gain_r, gainR_star_q14, alpha); 
	  if(SB!=0)  gain_b <= ema_q14(gain_b, gainB_star_q14, alpha); 
	  //if(SR!=0)  gain_r <= gainR_star_q14; 
	  //if(SB!=0)  gain_b <= gainB_star_q14; 
    end
  end

  // 应用增益（Q2.14）
  wire [23:0] r_mul = s_r * gain_r;
  wire [23:0] b_mul = s_b * gain_b;
  wire [7:0]  r8 = (r_mul[23:14] > 8'd255) ? 8'd255 : r_mul[21:14];
  wire [7:0]  b8 = (b_mul[23:14] > 8'd255) ? 8'd255 : b_mul[21:14];
  

  always @(posedge clk or negedge rstn) begin
    if(!rstn) begin m_r<=0; m_g<=0; m_b<=0;	m_tvalid  <= 0;m_tuser <= 0; end
    else if(awb_en) begin
      m_r<=r8; m_g<=s_g; m_b<=b8;
	  m_tvalid  <=  s_tvalid;
      m_tuser   <=  s_tuser;
    end
	else if(!awb_en)begin
	  m_r<=s_r; m_g<=s_g; m_b<=s_b;
	  m_tvalid  <=  s_tvalid;
      m_tuser   <=  s_tuser;
	end
		
  end
 /* reg [1:0] m_tvalid_r;
  reg [1:0] m_tuser_r;
  always@(posedge clk or negedge rstn)
  begin
	if(!rstn)
        begin
        m_tvalid_r  <=  0;
        m_tuser_r   <=  0;
        end
    else
        begin
        m_tvalid_r  <=  {m_tvalid_r[0], s_tvalid};
        m_tuser_r   <=  {m_tuser_r[0],  s_tuser};
        end
  end
  assign  m_tvalid    =   m_tvalid_r[1];
  assign  m_tuser     =   m_tuser_r[1];*/
  
  
endmodule