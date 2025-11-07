module light8to8_axis(
  input  wire clk, rstn,
  input  wire s_tvalid, s_tuser,
  input  wire [7:0] s_x,
  input  wire light_en,
  input  wire curve_sel,
  output reg  m_tvalid, m_tuser,
  output reg  [7:0] m_y,
  output reg  [7:0] y_ori,
  output reg  big_highlight
);
  reg [7:0] lut0[0:255], lut1[0:255];
  initial begin
    //$readmemh("C:/Users/86158/Desktop/fpga competition/Ti60F225_AD2020_HDMI_Display_30FPS/s_curve_8to8.hex", lut0);
	//$readmemh("C:/Users/86158/Desktop/fpga competition/Ti60F225_AD2020_HDMI_Display_30FPS/s_curve_8to8.hex", lut1);
	$readmemh("C:/Users/86158/Desktop/fpga competition/Ti60F225_AD2020_HDMI_Display_30FPS/s_curve1_8to8_test.hex", lut0);
	$readmemh("C:/Users/86158/Desktop/fpga competition/Ti60F225_AD2020_HDMI_Display_30FPS/s_curve1_8to8_test.hex", lut1);
    //$readmemh("gamma20_10to8.hex", lut1);
    //$readmemh("gammaS_10to8.hex",  lut2);
  end

  wire [7:0] y0 = lut0[s_x];
  wire [7:0] y1 = lut1[s_x];
  //wire [7:0] y2 = lut2[s_x];
  wire [7:0] y  = (curve_sel==1'd0) ? y1 : y0;
  reg  [20:0] light_cnt;
  
  reg     s_tvalid_r;
  reg [31:0] line_cnt;
  always@(posedge clk or negedge rstn)
  begin
      if(!rstn)
          s_tvalid_r <= 0;
      else
          s_tvalid_r <= s_tvalid;
  end
  wire    s_tvalid_r_end   =   (s_tvalid_r & ~s_tvalid) ? 1'b1 : 1'b0;   //EOL
  always @(posedge clk or negedge rstn) begin
    if(!rstn) begin line_cnt<=0; light_cnt <= 1'b0; end
	else if(s_tuser == 1'b1)begin
		if(s_tvalid) begin
		    if(s_x >= 8'd200) light_cnt <= light_cnt + 1'b1;
		end
		else if(s_tvalid_r_end == 1'b1) begin 
			line_cnt<=line_cnt+1'b1;
		    if(line_cnt==10'd719)begin
				line_cnt<=0;
				light_cnt<=0;
			end			
		end  
	end
  end

  always @(posedge clk or negedge rstn) begin
    if(!rstn) begin m_tvalid <= 0; m_tuser <= 0; m_y<=0; y_ori<=s_x; end
    else if(light_en == 1'b1 && light_cnt < 20'd400000) begin
      m_y <= y;
	  y_ori <= s_x;
	  m_tvalid  <=  s_tvalid;
      m_tuser   <=  s_tuser;
	  big_highlight <= 1'b0;
    end
	else if(light_en == 1'b1 && light_cnt > 20'd400000) begin
      m_y <= y;
	  y_ori <= s_x;
	  m_tvalid  <=  s_tvalid;
      m_tuser   <=  s_tuser;
	  big_highlight <= 1'b1;
    end
	else if(light_en == 1'b0) begin
	  m_y <= s_x;
	  y_ori <= s_x;
	  m_tvalid  <=  s_tvalid;
      m_tuser   <=  s_tuser;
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