// -------------------------- 子模块：3x3窗口缓冲器（通用模块） --------------------------
module window_buffer_3x3 #(
    parameter DATA_WIDTH = 8,
    parameter MAX_COL = 1280
)(
    input wire clk,
    input wire rstn,
    input wire href,
    input wire vsync,
    input wire [DATA_WIDTH-1:0] data_in,
    output reg [DATA_WIDTH-1:0] win_out,
    output reg win_valid
);

// 行缓冲：存储前2行数据
reg [DATA_WIDTH-1:0] row_buf1 [0:MAX_COL-1];
reg [DATA_WIDTH-1:0] row_buf2 [0:MAX_COL-1];
reg [10:0] col_cnt; // 列计数器（MAX_COL=1280，11位足够）
reg [1:0] row_cnt;  // 行计数器（0=当前行，1=row_buf1，2=row_buf2）
reg row_buf2_prev;
reg row_buf1_prev;
reg data_in_prev;

always @(posedge clk or negedge rstn) begin
    if (!rstn) begin
        col_cnt <= 11'd0;
        row_cnt <= 2'd0;
        win_valid <= 1'b0;
        for (integer i=0; i<MAX_COL; i=i+1) begin
            row_buf1[i] <= {DATA_WIDTH{1'b0}};
            row_buf2[i] <= {DATA_WIDTH{1'b0}};
        end
    end else if (vsync) begin // 帧同步：重置行/列计数器
        col_cnt <= 11'd0;
        row_cnt <= 2'd0;
        win_valid <= 1'b0;
    end else if (href) begin // 行有效：构建3x3窗口
        // 列计数器递增
        col_cnt <= (col_cnt == MAX_COL-1) ? 11'd0 : col_cnt + 11'd1;
        
        // 行缓冲移位（当前行→row_buf1→row_buf2）
        if (col_cnt == MAX_COL-1) begin // 行结束时切换行缓冲
            row_cnt <= row_cnt + 2'd1;
            if (row_cnt == 2'd2) row_cnt <= 2'd0;
        end else begin
            row_buf2[col_cnt] <= row_buf1[col_cnt];
            row_buf1[col_cnt] <= data_in;
        end
        
        // 构建3x3窗口（仅当列数≥2、行数≥2时有效）
        if (col_cnt >= 2 && row_cnt >= 2) begin
            win_out[0] <= row_buf2[col_cnt-2];
            win_out[1] <= row_buf2[col_cnt-1];
            win_out[2] <= row_buf2[col_cnt];
            win_out[3] <= row_buf1[col_cnt-2];
            win_out[4] <= row_buf1[col_cnt-1];
            win_out[5] <= row_buf1[col_cnt];
            win_out[6] <= row_buf2_prev; // 前一个时钟的row_buf2[col_cnt]（当前行）
            win_out[7] <= row_buf1_prev; // 前一个时钟的row_buf1[col_cnt]
            win_out[8] <= data_in_prev;  // 前一个时钟的输入数据
            win_valid <= 1'b1;
        end else begin
            win_valid <= 1'b0;
        end
        
        // 数据延迟1拍，用于窗口对齐
        row_buf2_prev <= row_buf2[col_cnt];
        row_buf1_prev <= row_buf1[col_cnt];
        data_in_prev <= data_in;
    end else begin // 行无效：重置窗口有效信号
        win_valid <= 1'b0;
    end
end

endmodule

// -------------------------- 子模块：7x7窗口缓冲器（通用模块） --------------------------
module window_buffer_7x7 #(
    parameter DATA_WIDTH = 8,
    parameter MAX_COL = 1280
)(
    input wire clk,
    input wire rstn,
    input wire href,
    input wire vsync,
    input wire [DATA_WIDTH-1:0] data_in,
    output reg [DATA_WIDTH-1:0] win_out [0:48],
    output reg win_valid
);

// 行缓冲：存储前6行数据
reg [DATA_WIDTH-1:0] row_buf1 [0:MAX_COL-1];
reg [DATA_WIDTH-1:0] row_buf2 [0:MAX_COL-1];
reg [DATA_WIDTH-1:0] row_buf3 [0:MAX_COL-1];
reg [DATA_WIDTH-1:0] row_buf4 [0:MAX_COL-1];
reg [DATA_WIDTH-1:0] row_buf5 [0:MAX_COL-1];
reg [DATA_WIDTH-1:0] row_buf6 [0:MAX_COL-1];
reg [10:0] col_cnt; // 列计数器
reg [2:0] row_cnt;  // 行计数器（0~6）

// 内部延迟信号（用于窗口对齐）
reg [DATA_WIDTH-1:0] buf_prev [0:5];
reg [5:0] col_delay;

always @(posedge clk or negedge rstn) begin
    if (!rstn) begin
        col_cnt <= 11'd0;
        row_cnt <= 3'd0;
        win_valid <= 1'b0;
        col_delay <= 6'd0;
        for (integer i=0; i<MAX_COL; i=i+1) begin
            row_buf1[i] <= {DATA_WIDTH{1'b0}};
            row_buf2[i] <= {DATA_WIDTH{1'b0}};
            row_buf3[i] <= {DATA_WIDTH{1'b0}};
            row_buf4[i] <= {DATA_WIDTH{1'b0}};
            row_buf5[i] <= {DATA_WIDTH{1'b0}};
            row_buf6[i] <= {DATA_WIDTH{1'b0}};
        end
        for (integer i=0; i<6; i=i+1) buf_prev[i] <= {DATA_WIDTH{1'b0}};
    end else if (vsync) begin
        col_cnt <= 11'd0;
        row_cnt <= 3'd0;
        win_valid <= 1'b0;
        col_delay <= 6'd0;
    end else if (href) begin
        col_cnt <= (col_cnt == MAX_COL-1) ? 11'd0 : col_cnt + 11'd1;
        col_delay <= (col_delay == 6'd6) ? 6'd6 : col_delay + 6'd1;
        
        // 行缓冲移位（当前行→row_buf1→row_buf2→...→row_buf6）
        if (col_cnt == MAX_COL-1) begin
            row_cnt <= (row_cnt == 3'd6) ? 3'd0 : row_cnt + 3'd1;
        end else begin
            row_buf6[col_cnt] <= row_buf5[col_cnt];
            row_buf5[col_cnt] <= row_buf4[col_cnt];
            row_buf4[col_cnt] <= row_buf3[col_cnt];
            row_buf3[col_cnt] <= row_buf2[col_cnt];
            row_buf2[col_cnt] <= row_buf1[col_cnt];
            row_buf1[col_cnt] <= data_in;
        end
        
        // 构建7x7窗口（列数≥6、行数≥6时有效）
        if (col_delay >= 6'd6 && row_cnt >= 3'd6) begin
            // 第1行（row_buf6）
            win_out[0]  <= row_buf6[col_cnt-6];
            win_out[1]  <= row_buf6[col_cnt-5];
            win_out[2]  <= row_buf6[col_cnt-4];
            win_out[3]  <= row_buf6[col_cnt-3];
            win_out[4]  <= row_buf6[col_cnt-2];
            win_out[5]  <= row_buf6[col_cnt-1];
            win_out[6]  <= row_buf6[col_cnt];
            // 第2行（row_buf5）
            win_out[7]  <= row_buf5[col_cnt-6];
            win_out[8]  <= row_buf5[col_cnt-5];
            win_out[9]  <= row_buf5[col_cnt-4];
            win_out[10] <= row_buf5[col_cnt-3];
            win_out[11] <= row_buf5[col_cnt-2];
            win_out[12] <= row_buf5[col_cnt-1];
            win_out[13] <= row_buf5[col_cnt];
            // 第3行（row_buf4）
            win_out[14] <= row_buf4[col_cnt-6];
            win_out[15] <= row_buf4[col_cnt-5];
            win_out[16] <= row_buf4[col_cnt-4];
            win_out[17] <= row_buf4[col_cnt-3];
            win_out[18] <= row_buf4[col_cnt-2];
            win_out[19] <= row_buf4[col_cnt-1];
            win_out[20] <= row_buf4[col_cnt];
            // 第4行（row_buf3）
            win_out[21] <= row_buf3[col_cnt-6];
            win_out[22] <= row_buf3[col_cnt-5];
            win_out[23] <= row_buf3[col_cnt-4];
            win_out[24] <= row_buf3[col_cnt-3];
            win_out[25] <= row_buf3[col_cnt-2];
            win_out[26] <= row_buf3[col_cnt-1];
            win_out[27] <= row_buf3[col_cnt];
            // 第5行（row_buf2）
            win_out[28] <= row_buf2[col_cnt-6];
            win_out[29] <= row_buf2[col_cnt-5];
            win_out[30] <= row_buf2[col_cnt-4];
            win_out[31] <= row_buf2[col_cnt-3];
            win_out[32] <= row_buf2[col_cnt-2];
            win_out[33] <= row_buf2[col_cnt-1];
            win_out[34] <= row_buf2[col_cnt];
            // 第6行（row_buf1）
            win_out[35] <= row_buf1[col_cnt-6];
            win_out[36] <= row_buf1[col_cnt-5];
            win_out[37] <= row_buf1[col_cnt-4];
            win_out[38] <= row_buf1[col_cnt-3];
            win_out[39] <= row_buf1[col_cnt-2];
            win_out[40] <= row_buf1[col_cnt-1];
            win_out[41] <= row_buf1[col_cnt];
            // 第7行（当前行，延迟6拍）
            win_out[42] <= buf_prev[5];
            win_out[43] <= buf_prev[4];
            win_out[44] <= buf_prev[3];
            win_out[45] <= buf_prev[2];
            win_out[46] <= buf_prev[1];
            win_out[47] <= buf_prev[0];
            win_out[48] <= data_in;
            win_valid <= 1'b1;
        end else begin
            win_valid <= 1'b0;
        end
        
        // 数据延迟6拍，用于7x7窗口对齐
        buf_prev[5] <= buf_prev[4];
        buf_prev[4] <= buf_prev[3];
        buf_prev[3] <= buf_prev[2];
        buf_prev[2] <= buf_prev[1];
        buf_prev[1] <= buf_prev[0];
        buf_prev[0] <= data_in;
    end else begin
        win_valid <= 1'b0;
    end
end

endmodule

module multi_scale_edge_filter #(
    parameter DATA_WIDTH    = 8,         // 输入像素位宽（灰度/单通道）
    parameter EDGE_THRESH   = 10,        // 边缘检测阈值（文档约定>10为非边缘）
    parameter HIGH_DENSITY  = 3,         // 高边缘密度阈值（3x3窗口≥3个边缘点）
    parameter WIN_3X3_SIZE  = 9,         // 3x3窗口像素数
    parameter WIN_7X7_SIZE  = 49,        // 7x7窗口像素数
    parameter MAX_COL       = 1280       // 最大列数（适配内窥图像分辨率）
)(
    // 系统与同步接口
    input wire clk,                  // 核心时钟（建议100MHz）
    input wire rstn,                 // 低电平异步复位
    input wire href,                 // 行同步信号
    input wire vsync,                // 场同步信号
    input wire filter_en,            // 滤波使能信号
    // 数据输入接口（前级为灰度化/白平衡模块）
    input wire [DATA_WIDTH-1:0] data_in,  // 输入图像数据
    // 数据输出接口（后级为锐化/去雾模块）
    output reg [DATA_WIDTH-1:0] data_out, // 滤波后输出数据
    output reg data_valid            // 输出数据有效信号
);



// -------------------------- 1. 内部信号定义 --------------------------
// 1.1 Sobel边缘检测相关
reg [DATA_WIDTH-1:0] sobel_data_out; // Sobel边缘检测输出（0=边缘，255=非边缘）
reg sobel_valid;                     // Sobel输出有效信号
reg [15:0] gx, gy;                  // Sobel水平/垂直梯度
reg [15:0] grad_mag;                // 梯度幅值（|gx| + |gy|）

// 1.2 3x3窗口缓冲（用于边缘密度统计）
reg [DATA_WIDTH-1:0] win3x3_pixels; // 3x3窗口像素
reg win3x3_valid;                     // 3x3窗口数据有效
reg [3:0] edge_count;                 // 3x3窗口内边缘点数量（0~9）
wire high_edge_density;               // 高边缘密度标志（edge_count≥HIGH_DENSITY）

// 1.3 7x7窗口缓冲（用于低边缘密度滤波）
reg [DATA_WIDTH-1:0] win7x7_pixels [0:WIN_7X7_SIZE-1]; // 7x7窗口像素
reg win7x7_valid;                     // 7x7窗口数据有效

// 1.4 多尺度滤波结果
reg [DATA_WIDTH-1:0] filter_3x3_out; // 3x3滤波结果
reg [DATA_WIDTH-1:0] filter_7x7_out; // 7x7滤波结果
reg filter_valid;                     // 滤波结果有效


// -------------------------- 2. 子模块1：Sobel边缘检测（文档4.边缘检测模块） --------------------------
// 2.1 Sobel卷积核（文档定义：Gx水平梯度，Gy垂直梯度）
//localparam signed GX[8:0] = {1,0,-1, 2,0,-2, 1,0,-1};
//localparam signed GY[8:0] = {1,2,1, 0,0,0, -1,-2,-1};

// 2.2 3x3窗口构建（用于Sobel卷积）
wire [DATA_WIDTH-1:0] sobel_win3x3;
wire sobel_win_valid;

window_buffer_3x3 #(
    .DATA_WIDTH(DATA_WIDTH),
    .MAX_COL(MAX_COL)
) u_sobel_window (
    .clk(clk),
    .rstn(rstn),
    .href(href),
    .vsync(vsync),
    .data_in(data_in),
    .win_out(sobel_win3x3),
    .win_valid(sobel_win_valid)
);

// 2.3 梯度计算（Γ_out = |I*Gx| + |I*Gy|，文档公式）
reg [15:0] gx_sum, gy_sum;
always @(posedge clk or negedge rstn) begin
    if (!rstn) begin
        gx_sum <= 16'd0;
        gy_sum <= 16'd0;
        gx <= 16'd0;
        gy <= 16'd0;
        grad_mag <= 16'd0;
    end else if (sobel_win_valid && filter_en) begin
        // 计算Gx（水平梯度）
        gx_sum <= $signed(sobel_win3x3[0])*1 + $signed(sobel_win3x3[1])*0 - $signed(sobel_win3x3[2])*1 +
                  $signed(sobel_win3x3[3])*2 + $signed(sobel_win3x3[4])*0 - $signed(sobel_win3x3[5])*2 +
                  $signed(sobel_win3x3[6])*1 + $signed(sobel_win3x3[7])*0 - $signed(sobel_win3x3[8])*1;
        // 计算Gy（垂直梯度）
        gy_sum <= $signed(sobel_win3x3[0])*1 + $signed(sobel_win3x3[1])*2 + $signed(sobel_win3x3[2])*1 +
                  $signed(sobel_win3x3[3])*0 + $signed(sobel_win3x3[4])*0 + $signed(sobel_win3x3[5])*0 -
                  $signed(sobel_win3x3[6])*1 - $signed(sobel_win3x3[7])*2 - $signed(sobel_win3x3[8])*1;
        // 梯度幅值（绝对值求和）
        gx <= (gx_sum < 16'd0) ? (-gx_sum) : gx_sum;
        gy <= (gy_sum < 16'd0) ? (-gy_sum) : gy_sum;
        grad_mag <= gx + gy;
    end else begin
        gx_sum <= 16'd0;
        gy_sum <= 16'd0;
        gx <= 16'd0;
        gy <= 16'd0;
        grad_mag <= 16'd0;
    end
end

// 2.4 边缘二值化（梯度<EDGE_THRESH为边缘（0），否则非边缘（255），文档约定）
always @(posedge clk or negedge rstn) begin
    if (!rstn) begin
        sobel_data_out <= 8'd255;
        sobel_valid <= 1'b0;
    end else begin
        sobel_data_out <= (grad_mag < EDGE_THRESH) ? 8'd0 : 8'd255;
        sobel_valid <= sobel_win_valid; // 与窗口数据同步
    end
end


// -------------------------- 3. 子模块2：边缘密度统计（文档6.边缘密度导向逻辑） --------------------------
// 3.1 边缘图3x3窗口构建（统计边缘点数量）
window_buffer_3x3 #(
    .DATA_WIDTH(DATA_WIDTH),
    .MAX_COL(MAX_COL)
) u_edge_window (
    .clk(clk),
    .rstn(rstn),
    .href(href),
    .vsync(vsync),
    .data_in(sobel_data_out),
    .win_out(win3x3_pixels),
    .win_valid(win3x3_valid)
);

// 3.2 统计3x3窗口内边缘点数量（0=边缘，计数）
always @(posedge clk or negedge rstn) begin
    if (!rstn) begin
        edge_count <= 4'd0;
    end else if (win3x3_valid && filter_en) begin
        edge_count <= (win3x3_pixels[0]==8'd0) + (win3x3_pixels[1]==8'd0) + (win3x3_pixels[2]==8'd0) +
                      (win3x3_pixels[3]==8'd0) + (win3x3_pixels[4]==8'd0) + (win3x3_pixels[5]==8'd0) +
                      (win3x3_pixels[6]==8'd0) + (win3x3_pixels[7]==8'd0) + (win3x3_pixels[8]==8'd0);
    end else begin
        edge_count <= 4'd0;
    end
end

// 3.3 边缘密度判断（高密度=边缘点≥HIGH_DENSITY，文档“高边缘密度区保留细节”）
assign high_edge_density = (edge_count >= HIGH_DENSITY) ? 1'b1 : 1'b0;


// -------------------------- 4. 子模块3：多尺度均值滤波（文档6.多尺度滤波逻辑） --------------------------
// 4.1 原始图像3x3窗口构建（用于高边缘密度滤波）
wire [DATA_WIDTH-1:0] filter3x3_win;
wire filter3x3_win_valid;

window_buffer_3x3 #(
    .DATA_WIDTH(DATA_WIDTH),
    .MAX_COL(MAX_COL)
) u_filter3x3_window (
    .clk(clk),
    .rstn(rstn),
    .href(href),
    .vsync(vsync),
    .data_in(data_in),
    .win_out(filter3x3_win),
    .win_valid(filter3x3_win_valid)
);

// 4.2 3x3均值滤波（高边缘密度区：保留细节，弱滤波）
reg [11:0] sum3x3; // 9*255=2295 < 2^11=2048？不，2295>2048，用12位（4096）
always @(posedge clk or negedge rstn) begin
    if (!rstn) begin
        sum3x3 <= 12'd0;
        filter_3x3_out <= 8'd0;
    end else if (filter3x3_win_valid && filter_en) begin
        sum3x3 <= filter3x3_win[0] + filter3x3_win[1] + filter3x3_win[2] +
                  filter3x3_win[3] + filter3x3_win[4] + filter3x3_win[5] +
                  filter3x3_win[6] + filter3x3_win[7] + filter3x3_win[8];
        filter_3x3_out <= sum3x3 / WIN_3X3_SIZE; // 均值计算（硬件除法优化）
    end else begin
        sum3x3 <= 12'd0;
        filter_3x3_out <= 8'd0;
    end
end

// 4.3 原始图像7x7窗口构建（用于低边缘密度滤波）
wire [DATA_WIDTH-1:0] filter7x7_win;
wire filter7x7_win_valid;

window_buffer_7x7 #(
    .DATA_WIDTH(DATA_WIDTH),
    .MAX_COL(MAX_COL)
) u_filter7x7_window (
    .clk(clk),
    .rstn(rstn),
    .href(href),
    .vsync(vsync),
    .data_in(data_in),
    .win_out(filter7x7_win),
    .win_valid(filter7x7_win_valid)
);

// 4.4 7x7均值滤波（低边缘密度区：强去噪，大窗口）
reg [15:0] sum7x7; // 49*255=12495 < 2^14=16384，用15位足够
always @(posedge clk or negedge rstn) begin
    if (!rstn) begin
        sum7x7 <= 15'd0;
        filter_7x7_out <= 8'd0;
    end else if (filter7x7_win_valid && filter_en) begin
        // 7x7窗口累加（硬件并行计算，避免组合逻辑过长）
        sum7x7 <= (filter7x7_win[0]+filter7x7_win[1]+filter7x7_win[2]+filter7x7_win[3]+filter7x7_win[4]+filter7x7_win[5]+filter7x7_win[6]) +
                  (filter7x7_win[7]+filter7x7_win[8]+filter7x7_win[9]+filter7x7_win[10]+filter7x7_win[11]+filter7x7_win[12]+filter7x7_win[13]) +
                  (filter7x7_win[14]+filter7x7_win[15]+filter7x7_win[16]+filter7x7_win[17]+filter7x7_win[18]+filter7x7_win[19]+filter7x7_win[20]) +
                  (filter7x7_win[21]+filter7x7_win[22]+filter7x7_win[23]+filter7x7_win[24]+filter7x7_win[25]+filter7x7_win[26]+filter7x7_win[27]) +
                  (filter7x7_win[28]+filter7x7_win[29]+filter7x7_win[30]+filter7x7_win[31]+filter7x7_win[32]+filter7x7_win[33]+filter7x7_win[34]) +
                  (filter7x7_win[35]+filter7x7_win[36]+filter7x7_win[37]+filter7x7_win[38]+filter7x7_win[39]+filter7x7_win[40]+filter7x7_win[41]) +
                  (filter7x7_win[42]+filter7x7_win[43]+filter7x7_win[44]+filter7x7_win[45]+filter7x7_win[46]+filter7x7_win[47]+filter7x7_win[48]);
        filter_7x7_out <= sum7x7 / WIN_7X7_SIZE; // 均值计算
    end else begin
        sum7x7 <= 15'd0;
        filter_7x7_out <= 8'd0;
    end
end

// 4.5 滤波结果同步（确保3x3/7x7结果与边缘密度判断同步）
reg [1:0] sync_pipeline;
always @(posedge clk or negedge rstn) begin
    if (!rstn) begin
        sync_pipeline <= 2'd0;
        filter_valid <= 1'b0;
    end else begin
        sync_pipeline <= {sync_pipeline[0], win3x3_valid}; // 两级流水线同步
        filter_valid <= sync_pipeline[1];
    end
end


// -------------------------- 5. 顶层逻辑：边缘密度导向滤波选择 --------------------------
always @(posedge clk or negedge rstn) begin
    if (!rstn) begin
        data_out <= 8'd0;
        data_valid <= 1'b0;
    end else if (filter_valid && filter_en) begin
        // 高边缘密度：选3x3滤波（保留细节）；低边缘密度：选7x7滤波（强去噪）
        data_out <= high_edge_density ? filter_3x3_out : filter_7x7_out;
        data_valid <= 1'b1;
    end else begin
        data_out <= 8'd0;
        data_valid <= 1'b0;
    end
end







endmodule