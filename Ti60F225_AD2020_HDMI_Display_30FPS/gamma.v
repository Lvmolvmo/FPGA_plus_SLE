module gamma8to8_axis(
  input  wire clk, rstn,
  input  wire s_tvalid, s_tuser,
  input  wire [7:0] s_x,
  input  wire gamma_en,
  input  wire [1:0] curve_sel, // 0:2.2 1:2.0 2:1.8 
  output reg  m_tvalid, m_tuser,
  output reg  [7:0] m_y,
  output reg  [7:0] y_ori
);
  reg [7:0] lut0[0:255], lut1[0:255], lut2[0:255];
  initial begin
    $readmemh("C:/Users/86158/Desktop/fpga competition/Ti60F225_AD2020_HDMI_Display_30FPS/gamma_test.hex", lut0);
	$readmemh("C:/Users/86158/Desktop/fpga competition/Ti60F225_AD2020_HDMI_Display_30FPS/gamma_test.hex", lut1);
	$readmemh("C:/Users/86158/Desktop/fpga competition/Ti60F225_AD2020_HDMI_Display_30FPS/gamma_test.hex", lut2);
    //$readmemh("gamma20_10to8.hex", lut1);
    //$readmemh("gammaS_10to8.hex",  lut2);
  end

  wire [7:0] y0 = lut0[s_x];
  wire [7:0] y1 = lut1[s_x];
  wire [7:0] y2 = lut2[s_x];
  wire [7:0] y = (curve_sel==2'd0)?y0 : (curve_sel==2'd1)?y1 : y2;

  always @(posedge clk or negedge rstn) begin
    if(!rstn) begin m_tvalid <= 0; m_tuser <= 0; m_y<=0; y_ori<=s_x; end
    else if(gamma_en == 1'b1) begin
      m_y<=y;
	  y_ori<=s_x;
	  m_tvalid  <=  s_tvalid;
      m_tuser   <=  s_tuser;
    end
	else if(gamma_en == 1'b0) begin
	  m_y<=s_x;
	  y_ori<=s_x;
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