module bpc (
input clk, // 系统时钟
input rst_n, // 异步复位（低有效）
input [7:0] raw_pixel, // 当前输入的RAW像素
input pixel_valid, // 像素有效信号
input frame_vs, // 帧起始信号（高电平表示新帧开始）
output reg [7:0] corrected_pixel, // 修复后的像素输出
output reg out_valid,
output reg out_vs 
);
reg [1:0] vsync_reg;
integer i;
// ==================== 参数定义 ====================
parameter THRESHOLD = 8'd100; // 坏点判定阈值（可调）
parameter IMAGE_WIDTH = 12'd1280; // 图像宽度（像素数）
// ==================== 信号定义 ====================
reg [11:0] col; // 列计数器（0 ~ 1919）
reg [10:0] row; // 行计数器（0 ~ 1079）
// 行缓存： 存储上一行的完整像素数据
reg [7:0] prev_line [0:IMAGE_WIDTH-1];
reg [7:0] curr_line [0:IMAGE_WIDTH-1];
// 当前行缓存（用于生成左、 右邻域）
reg [7:0] curr_pixel; // 当前像素（延迟一拍）
reg [7:0] left_pixel; // 左侧像素
// 邻域像素（带边界保护）
wire [7:0] top = (row > 0) ? prev_line[col] : 12'd0; // 上方像素
wire [7:0] left = (col > 0) ? left_pixel : 12'd0; // 左侧像素
wire [7:0] right = (col < IMAGE_WIDTH-1) ? raw_pixel : 12'd0; // 右侧像素
wire [7:0] center = curr_pixel; // 中心像素（待检测）
// ==================== 中值计算（4输入： top, left, right, center）====================
// 使用纯组合逻辑排序网络， 无function， 完全可综合
wire [7:0] a = top, b = left, c = right, d = center;
// 第一级： 排序(a,b) 和 (c,d)
wire [7:0] ab_min = (a < b) ? a : b;
wire [7:0] ab_max = (a < b) ? b : a;
wire [7:0] cd_min = (c < d) ? c : d;
wire [7:0] cd_max = (c < d) ? d : c;
// 第二级： 合并
wire [7:0] min2 = (ab_min < cd_min) ? ab_min : cd_min;
wire [7:0] mid1 = (ab_min < cd_min) ? cd_min : ab_min;
wire [7:0] mid2 = (ab_max < cd_max) ? ab_max : cd_max;
wire [7:0] max2 = (ab_max < cd_max) ? cd_max : ab_max;
// 中值 = min(mid1, mid2) （4个数的下中位数）
wire [7:0] median_val = (mid1 < mid2) ? mid1 : mid2;
// ==================== 坏点检测： 绝对差值 > 阈值 ====================
wire [7:0] abs_diff = (center > median_val) ?
(center - median_val) :(median_val - center);
// ==================== 主控制逻辑 ====================
always @(posedge clk or negedge rst_n) begin
if (!rst_n) begin
// 异步复位： 清零所有寄存器
col <= 0;
row <= 0;
curr_pixel <= 0;
left_pixel <= 0;
corrected_pixel <= 0;
end else if (vsync_reg[0] && ~vsync_reg[1]) begin
// 新帧开始： 重置行列计数器
col <= 0;
row <= 0;
curr_pixel <= 0;
left_pixel <= 0;
corrected_pixel <= raw_pixel;
end else if (pixel_valid) begin
// 更新行缓存： 在行结束时， 将当前行移入prev_line
if (col == IMAGE_WIDTH - 1) begin
for (i = 0; i < 640; i = i + 1) begin
        prev_line[i] = curr_line[i];
    end // 实际应在每像素更新， 见下方
end
// 每个像素都更新prev_line对应位置（延迟一行）
curr_line[col] <= curr_pixel;
// 更新当前像素缓存
left_pixel <= curr_pixel;
curr_pixel <= raw_pixel;
// 边界处理： 跳过图像边缘（无法获取完整3x3窗口）
if (row == 0 || col == 0 || col == IMAGE_WIDTH - 1) begin
corrected_pixel <= raw_pixel;
end else begin
// 坏点检测与修复
if (abs_diff > THRESHOLD) begin
corrected_pixel <= median_val; // 替换为中值
end else begin
corrected_pixel <= raw_pixel; // 正常像素直通
end
end
// 更新列计数器
if (col == IMAGE_WIDTH - 1) begin
col <= 0;
row <= row + 1; // 行结束， 行号+1
end else begin
col <= col + 1;
end
end
end

always @(posedge clk)begin
    vsync_reg <= {vsync_reg[0],frame_vs};
end

always @(posedge clk or negedge rst_n) begin
if(!rst_n) begin
	out_valid<=0;out_vs<=0;end
else begin
	out_valid<=pixel_valid;out_vs<=frame_vs;
end
end
endmodule