module ccm_3x3_axis(
  input  wire clk, rstn,
  input  wire s_tvalid, s_tuser,
  input  wire [7:0] s_r, s_g, s_b,
  input  wire [15:0] m00,m01,m02,m10,m11,m12,m20,m21,m22, // Q2.14
  input  wire ccm_en,
  output reg  m_tvalid, m_tuser,
  output reg  [7:0] m_r8, m_g8, m_b8 // 10bit输出，方便接10→8 Gamma
);
  wire signed [23:0] r_ = $signed({1'b0,s_r})* $signed(m00) +
                           $signed({1'b0,s_g})* $signed(m01) +
                           $signed({1'b0,s_b})* $signed(m02);
  wire signed [23:0] g_ = $signed({1'b0,s_r})* $signed(m10) +
                           $signed({1'b0,s_g})* $signed(m11) +
                           $signed({1'b0,s_b})* $signed(m12);
  wire signed [23:0] b_ = $signed({1'b0,s_r})* $signed(m20) +
                           $signed({1'b0,s_g})* $signed(m21) +
                           $signed({1'b0,s_b})* $signed(m22);

//  function [9:0] sat10(input signed [23:0] v);
//    reg [23:0] t; begin
//      t = v >>> 14; // Q2.14 → 整数
//      if(t[23])       sat10 = 10'd0;
//      else if(t > 10'd1023) sat10 = 10'd1023;
//      else             sat10 = t[9:0];
//    end
//  endfunction

wire [7:0] r8=(r_[23:22]>1'b0)?8'd255:r_[21:14];
wire [7:0] g8=(g_[23:22]>1'b0)?8'd255:g_[21:14];
wire [7:0] b8=(b_[23:22]>1'b0)?8'd255:b_[21:14];

  always @(posedge clk or negedge rstn) begin
    if(!rstn) begin m_tvalid <= 0; m_tuser <= 0; m_r8<=0; m_g8<=0; m_b8<=0; end
    else if(ccm_en == 1'b1) begin
      m_r8<=r8; m_g8<=g8; m_b8<=b8; 
	  m_tvalid  <=  s_tvalid;
      m_tuser  <=  s_tuser;
    end
	else if(ccm_en == 1'b0) begin
	  m_r8<=s_r; m_g8<=s_g; m_b8<=s_b; 
	  m_tvalid  <=  s_tvalid;
      m_tuser  <=  s_tuser;
	end
  end
  
  /*reg [1:0] m_tvalid_r;
  reg [1:0] m_tuser_r;
  reg [1:0] m_tlast_r;
  always@(posedge clk or negedge rstn)
  begin
	if(!rstn)
        begin
        m_tvalid_r  <=  0;
        m_tuser_r   <=  0;
        m_tlast_r   <=  0;
        end
    else
        begin
        m_tvalid_r  <=  {m_tvalid_r[0], s_tvalid};
        m_tuser_r   <=  {m_tuser_r[0],  s_tuser};
        m_tlast_r   <=  {m_tlast_r[0],  s_tlast};
        end
  end
  assign  m_tvalid    =   m_tvalid_r[1];
  assign  m_tuser     =   m_tuser_r[1];
  assign  m_tlast     =   m_tlast_r[1];*/
  
endmodule