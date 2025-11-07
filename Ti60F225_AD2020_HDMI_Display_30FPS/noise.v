module sp_noise_injector_rgb #(
  parameter integer H_ACTIVE     = 1280,
  parameter integer V_ACTIVE     = 720,
  // ROI 百分比（默认整幅），也可改成坐标输入
  parameter integer ROI_H0_PCT   = 0,
  parameter integer ROI_H1_PCT   = 100,
  parameter integer ROI_V0_PCT   = 0,
  parameter integer ROI_V1_PCT   = 100,
  // 注入值（可改为 16/10bit 位宽版本）
  parameter [7:0]   SALT_VAL     = 8'hFF,
  parameter [7:0]   PEPPER_VAL   = 8'h00
)(
  input  wire        clk,
  input  wire        rst_n,
  // 输入像素流（vsync/href/de 口与工程一致即可）
  input  wire        in_vsync,
  input  wire        in_valid,
//  input  wire        in_de,
  input  wire [7:0]  r_in,
  input  wire [7:0]  g_in,
  input  wire [7:0]  b_in,

  // 控制
  input  wire        enable,              // 1=开启噪声，0=直通
  input  wire [15:0] prob_salt,           // 0..65535 ≈ 0..100%
  input  wire [15:0] prob_pepper,         // 0..65535 ≈ 0..100%
  input  wire        reseed,
  input  wire [15:0] seed,

  // 输出像素流
  output reg         out_vsync,
  output reg         out_valid,
//  output reg         out_de,
  output reg  [7:0]  r_out,
  output reg  [7:0]  g_out,
  output reg  [7:0]  b_out,
  output reg  [15:0] x_cnt,
  output reg  [15:0] y_cnt,
  output wire [15:0] rnd
);
  // ---------------- ROI 计算 ----------------
  localparam integer RX0 = (H_ACTIVE*ROI_H0_PCT)/100;
  localparam integer RX1 = (H_ACTIVE*ROI_H1_PCT)/100;
  localparam integer RY0 = (V_ACTIVE*ROI_V0_PCT)/100;
  localparam integer RY1 = (V_ACTIVE*ROI_V1_PCT)/100;

//  reg [15:0] x_cnt;
//  reg [15:0] y_cnt;
  reg        href_d, de_d, vs_d;
  reg        s_tvalid_r;
  always@(posedge clk or negedge rst_n)
  begin
      if(!rst_n)
          s_tvalid_r <= 0;
      else
          s_tvalid_r <= in_valid;
  end
  wire    s_tvalid_r_end   =   (s_tvalid_r & ~in_valid) ? 1'b1 : 1'b0;   //EOL
  // 帧内累加（可抽样，例如只计奇偶像素减少负载；这里全量）
//  reg [31:0] cnt;
//  reg [31:0] line_cnt;
  always @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin x_cnt<=0; y_cnt<=0; end
	else if(in_vsync == 1'b1)begin
		if(in_valid) begin
		  x_cnt<= x_cnt+ 1'b1;
		end
		else if(s_tvalid_r_end == 1'b1) begin 
			y_cnt<=y_cnt+1'b1;
		    if(y_cnt==10'd719)begin
				y_cnt<=0;
				x_cnt<=0;
			end			
		end  
	end
	
	//else if(s_tuser_r_end == 1'b1) line_cnt<=1'b0;
  end
//  always @(posedge clk or negedge rst_n) begin
//    if(!rst_n) begin
//      x_cnt<=0; y_cnt<=0; href_d<=0; de_d<=0; vs_d<=0;
//    end else begin
//      vs_d  <= in_vsync;
//      href_d<= in_href;
//      de_d  <= in_de;

//      if(!in_href) x_cnt <= 0;
//      else if(in_de) x_cnt <= (x_cnt==H_ACTIVE-1) ? 0 : (x_cnt + 1'b1);

//      // 行结束统计帧内行号（依据你的 in_href/in_de 定义酌情调整）
//      if(in_href && !href_d) begin
//        // 行起
//      end
//      if(href_d && !in_href) begin
//        y_cnt <= (y_cnt==V_ACTIVE-1) ? 0 : (y_cnt + 1'b1);
//      end

//      if(!vs_d && in_vsync) begin // 帧起（若 in_vsync 为脉冲，请改成 rise 检测）
//        y_cnt <= 0;
//      end
//    end
//  end

  wire in_roi = (x_cnt>=RX0) && (x_cnt<RX1) && (y_cnt>=RY0) && (y_cnt<RY1);

  // ---------------- 随机数 & 判决 ----------------
//  wire [15:0] rnd;
  lfsr16 u_rng(
    .clk(clk), .rst_n(rst_n),
    .en(in_valid), .reseed(reseed), .seed(seed),
    .rnd(rnd)
  );

  // 规则：rnd < prob_salt → SALT； rnd > 65535 - prob_pepper → PEPPER
  wire do_salt   = enable && in_valid /*&& in_roi */&& (rnd < prob_salt);
  wire do_pepper = enable && in_valid /*&& in_roi */&& (rnd > (16'hFFFF - prob_pepper));

  // ---------------- 输出 ----------------
  always @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin
      out_vsync<=0; out_valid<=0;
      r_out<=0; g_out<=0; b_out<=0;
    end else begin
      out_vsync <= in_vsync;
      out_valid  <= in_valid;
//      out_de    <= in_de;

      if(do_salt) begin
        r_out <= SALT_VAL; g_out <= SALT_VAL; b_out <= SALT_VAL;
      end else if(do_pepper) begin
        r_out <= PEPPER_VAL; g_out <= PEPPER_VAL; b_out <= PEPPER_VAL;
      end else begin
        r_out <= r_in; g_out <= g_in; b_out <= b_in;
      end
    end
  end
endmodule