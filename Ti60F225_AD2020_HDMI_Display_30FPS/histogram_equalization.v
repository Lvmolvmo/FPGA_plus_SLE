`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: Custom
// Engineer: Assistant
// 
// Create Date: 2025-01-27
// Design Name: Histogram Equalization
// Module Name: histogram_equalization
// Project Name: HDMI_DDR3_OV5640
// Target Devices: Pango
// Tool Versions: 
// Description: 适配Pango生态的直方图均衡化模块
//      
// Dependencies: 
// 
// Revision:
// Revision 1.0 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////

// 适配Pango生态的直方图均衡化模块
module histogram_equalization #(
    parameter GRAY_DEPTH    = 8,          // 灰度数据位宽（8位，0~255）
    parameter IMG_WIDTH     = 1280,       // 图像宽度（可配置，如640、1280等）
    parameter IMG_HEIGHT    = 720,        // 图像高度（可配置，如480、720等）
    parameter TOTAL_PIXELS  = IMG_WIDTH * IMG_HEIGHT  // 单帧总像素数
)(
    input  wire                        pclk,       // Pango图像像素时钟（需与系统时序匹配）
    input  wire                        rst_n,      // 复位信号（低有效）
    input  wire [GRAY_DEPTH-1:0]       i_gray,     // 输入灰度数据（伽马校正后）
    input  wire                        i_de,       // 输入数据有效信号
    input  wire                        i_vsync,    // 输入场同步信号（高电平表示帧有效）
    input  wire                        i_hsync,    // 输入行同步信号（可选，若需行级同步可扩展）
	input  wire                        histogram_en,
    output reg  [GRAY_DEPTH-1:0]       o_eq_gray,  // 输出均衡化后灰度数据
    output reg                         o_de,       // 输出数据有效信号
    output reg                         o_vsync,    // 输出场同步信号
    output reg                         o_hsync     // 输出行同步信号（与输入对齐）
);

// -------------------------- 1. 内部信号定义 --------------------------
// 时序缓存：对齐输入，消除毛刺
reg [GRAY_DEPTH-1:0] gray_buf;
reg de_buf1, de_buf2;
reg vsync_buf1, vsync_buf2;
reg hsync_buf1, hsync_buf2;

// 直方图与CDF数组
reg [31:0] hist [0:(1<<GRAY_DEPTH)-1];    // 直方图：hist[g] = 灰度g的像素数
reg [31:0] cdf [0:(1<<GRAY_DEPTH)-1];     // CDF：cdf[g] = 灰度≤g的总像素数

// 灰度映射LUT
reg [GRAY_DEPTH-1:0] lut [0:(1<<GRAY_DEPTH)-1];  // lut[原灰度] = 均衡化后灰度



// 状态机
localparam S_IDLE  = 3'b001;  // 空闲（等待新帧）
localparam S_HIST  = 3'b010;  // 直方图统计
localparam S_CDF   = 3'b100;  // 计算CDF
localparam S_DIV   = 3'b110;  // 除法计算（流水线）
localparam S_MAP   = 3'b101;  // 灰度映射输出
reg [2:0] curr_state, next_state;

// 计数器
reg [31:0] pixel_cnt;  // 已处理像素数（0~TOTAL_PIXELS-1）
reg [GRAY_DEPTH-1:0] gray_cnt;  // 灰度级遍历计数器（0~255）

// 临时变量
reg [31:0] cdf_min;    // CDF最小值
reg [31:0] eq_g_temp;  // 灰度映射临时结果
reg [31:0] numerator;  // 分子：(cdf[g] - cdf_min) * 255
reg [31:0] denominator;// 分母：TOTAL_PIXELS - cdf_min

// 流水线除法器相关信号
reg [31:0] div_dividend;  // 被除数
reg [31:0] div_divisor;   // 除数
reg [31:0] div_quotient;  // 商
reg [31:0] div_remainder; // 余数
reg [4:0]  div_cnt;       // 除法计数器
reg        div_start;     // 除法开始信号
reg        div_done;      // 除法完成信号

// 循环变量声明（移到always块外部）
integer g1, g2, g3;

// 帧同步边沿检测
//wire vsync_pos = vsync_buf1 && ~vsync_buf2;  // 场同步上升沿（新帧开始）
//wire vsync_neg = ~vsync_buf1 && vsync_buf2;  // 场同步下降沿（当前帧结束）
wire vsync_pos = (line_cnt==1'b1) ? 1'b1 : 1'b0;
wire vsync_neg = (line_cnt==10'd719) ? 1'b1 : 1'b0;
wire data_valid = de_buf2;                   // 最终有效数据标志

reg     data_valid_r;
always@(posedge pclk or negedge rst_n) 
begin
    if(!rst_n)
        data_valid_r <= 0;
    else
        data_valid_r <= data_valid;
end
wire   data_valid_r_end   =   (data_valid_r & ~data_valid) ? 1'b1 : 1'b0;   //EOL


// -------------------------- 2. 输入时序缓存 --------------------------
always @(posedge pclk or negedge rst_n) begin
    if (!rst_n) begin
        gray_buf   <= 8'd0;
        de_buf1    <= 1'b0;
        de_buf2    <= 1'b0;
        vsync_buf1 <= 1'b0;
        vsync_buf2 <= 1'b0;
        hsync_buf1 <= 1'b0;
        hsync_buf2 <= 1'b0;
    end else begin
        gray_buf   <= i_gray;
        de_buf1    <= i_de;
        de_buf2    <= de_buf1;
        vsync_buf1 <= i_vsync;
        vsync_buf2 <= vsync_buf1;
        hsync_buf1 <= i_hsync;
        hsync_buf2 <= hsync_buf1;
    end
end

reg [31:0] line_cnt;
always @(posedge pclk) begin
	if(data_valid_r_end == 1'b1)begin
		line_cnt <= line_cnt + 1'b1;
		if(line_cnt == 10'd719)begin
			line_cnt <= 0;
		end
	end
end


// -------------------------- 3. 状态机控制 --------------------------
// 状态寄存器
always @(posedge pclk or negedge rst_n) begin
    if (!rst_n) begin
        curr_state <= S_IDLE;
    end else begin
        curr_state <= next_state;
    end
end

// 下一状态决策
always @(*) begin
    next_state = curr_state;
    case (curr_state)
        S_IDLE:
            if (vsync_pos) next_state = S_HIST;  // 新帧开始，进入统计
        S_HIST:
            if (pixel_cnt == TOTAL_PIXELS-1 && data_valid) next_state = S_CDF;  // 统计完所有像素，进入CDF计算
        S_CDF:
            if (gray_cnt == (1<<GRAY_DEPTH)-1) next_state = S_DIV;  // 遍历完所有灰度级，进入除法计算
        S_DIV:
            if (div_done) next_state = S_MAP;  // 除法完成，进入映射
        S_MAP:
            if (vsync_neg) next_state = S_IDLE;  // 当前帧结束，回到空闲
    endcase
end


// -------------------------- 4. 直方图统计 --------------------------
always @(posedge pclk or negedge rst_n) begin
    if (!rst_n) begin
        for (g1 = 0; g1 < (1<<GRAY_DEPTH); g1 = g1 + 1) begin
            hist[g1] <= 32'd0;
        end
        pixel_cnt <= 32'd0;
    end else begin
        case (curr_state)
            S_IDLE:
                if (vsync_pos) begin  // 新帧前清空统计
                    for (g2 = 0; g2 < (1<<GRAY_DEPTH); g2 = g2 + 1) begin
                        hist[g2] <= 32'd0;
                    end
                    pixel_cnt <= 32'd0;
                end
            S_HIST:
                if (data_valid) begin  // 有效像素时，累加直方图并计数
                    hist[gray_buf] <= hist[gray_buf] + 32'd1;
                    pixel_cnt <= pixel_cnt + 32'd1;
                end
        endcase
    end
end


// -------------------------- 5. CDF计算与LUT生成（统一控制gray_cnt） --------------------------
always @(posedge pclk or negedge rst_n) begin
    if (!rst_n) begin
        for (g3 = 0; g3 < (1<<GRAY_DEPTH); g3 = g3 + 1) begin
            cdf[g3] <= 32'd0;
            lut[g3] <= 8'd0;
        end
        gray_cnt    <= 8'd0;
        cdf_min     <= 32'd0;
        eq_g_temp   <= 32'd0;
        numerator   <= 32'd0;
        denominator <= 32'd0;
        div_dividend <= 32'd0;
        div_divisor  <= 32'd0;
        div_quotient <= 32'd0;
        div_remainder <= 32'd0;
        div_cnt      <= 5'd0;
        div_start    <= 1'b0;
        div_done     <= 1'b0;
    end else begin
        case (curr_state)
            S_CDF: begin
                if (gray_cnt == 8'd0) begin  // 处理第1个灰度级（g=0）
                    cdf[gray_cnt] <= hist[gray_cnt];
                    cdf_min       <= hist[gray_cnt];
                    denominator   <= TOTAL_PIXELS - hist[gray_cnt];
                    lut[gray_cnt] <= 8'd0;  // g=0直接映射为0（避免除零）
                    gray_cnt      <= gray_cnt + 8'd1;
                end else begin  // 处理后续灰度级（g≥1）
                    cdf[gray_cnt] <= cdf[gray_cnt-1] + hist[gray_cnt];  // CDF递推
                    gray_cnt <= gray_cnt + 8'd1;
                end
            end
            
            S_DIV: begin
                if (gray_cnt == 8'd0) begin
                    // 开始除法计算
                    div_dividend <= (cdf[gray_cnt] - cdf_min) * 255;  // 分子
                    div_divisor  <= denominator;  // 分母
                    div_quotient <= 32'd0;
                    div_remainder <= 32'd0;
                    div_cnt      <= 5'd0;
                    div_start    <= 1'b1;
                    div_done     <= 1'b0;
                    gray_cnt     <= gray_cnt + 8'd1;
                end else if (div_start && !div_done) begin
                    // 执行移位除法
                    if (div_cnt < 32) begin
                        div_remainder <= {div_remainder[30:0], div_dividend[31]};
                        div_dividend <= {div_dividend[30:0], 1'b0};
                        
                        if (div_remainder >= div_divisor) begin
                            div_remainder <= div_remainder - div_divisor;
                            div_quotient <= {div_quotient[30:0], 1'b1};
                        end else begin
                            div_quotient <= {div_quotient[30:0], 1'b0};
                        end
                        
                        div_cnt <= div_cnt + 5'd1;
                    end else begin
                        // 除法完成，计算LUT值
                        eq_g_temp <= div_quotient;
                        
                        // 灰度截断（确保0~180，进一步避免亮部过曝）
                        if (div_quotient > 180) begin
                            lut[gray_cnt-1] <= 8'd180;  // 限制最大输出为180
                        end else if (div_quotient < 0) begin
                            lut[gray_cnt-1] <= 8'd0;
                        end else begin
                            lut[gray_cnt-1] <= div_quotient[7:0];
                        end
                        
                        div_done <= 1'b1;
                    end
                end else if (div_done) begin
                    // 准备下一个除法
                    if (gray_cnt < 256) begin
                        div_dividend <= (cdf[gray_cnt] - cdf_min) * 255;
                        div_divisor  <= denominator;
                        div_quotient <= 32'd0;
                        div_remainder <= 32'd0;
                        div_cnt      <= 5'd0;
                        div_done     <= 1'b0;
                        gray_cnt     <= gray_cnt + 8'd1;
                    end else begin
                        div_done <= 1'b0;
                    end
                end
            end
            
            default: begin
                // 其他状态保持变量不变
                gray_cnt    <= gray_cnt;
                cdf_min     <= cdf_min;
                eq_g_temp   <= eq_g_temp;
                numerator   <= numerator;
                denominator <= denominator;
                div_start   <= 1'b0;
                div_done    <= 1'b0;
            end
        endcase
    end
end




// -------------------------- 6. 灰度映射输出 --------------------------
always @(posedge pclk or negedge rst_n) begin
    if (!rst_n) begin
        o_eq_gray <= 8'd0;
        o_de      <= 1'b0;
        o_vsync   <= 1'b0;
        o_hsync   <= 1'b0;
    end else if (/*curr_state == S_MAP &&*/ histogram_en==1'b1) begin
        o_eq_gray <= data_valid ? lut[gray_buf] : 8'd0;  // 有效数据用LUT映射，否则输出0
        o_de      <= data_valid;
        o_vsync   <= vsync_buf2;
        o_hsync   <= hsync_buf2;
    end else begin
        // 在非S_MAP状态下，直接透传输入数据，避免黑屏
        o_eq_gray <= data_valid ? gray_buf : 8'd0;  // 直接输出原始灰度数据
        o_de      <= data_valid;
        o_vsync   <= vsync_buf2;
        o_hsync   <= hsync_buf2;
    end
end

endmodule
