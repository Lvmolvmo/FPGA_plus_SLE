module nn_aided_ae #(
    parameter DATA_WIDTH    = 8,        // RGB像素位宽
    parameter DDR3_ADDR_W   = 24,       // DDR3地址位宽
    parameter DDR3_DATA_W   = 32,       // DDR3数据位宽
    parameter AE_PARAM_NUM  = 5,        // 神经网络输出AE参数数量（A0-A4，文档多项式迭代参数）
    parameter TARGET_BRIGHT = 101       // 目标亮度均值（文档表1指定）
)(
    // 系统时钟与复位
    input wire clk,                  // 核心时钟（建议100MHz+，匹配FPGA流水线）
    input wire rstn,                 // 低电平异步复位
    // 图像输入接口（与摄像头/MIPI模块对接）
    input wire href,                 // 行同步信号
    input wire vsync,                // 场同步信号
    input wire [DATA_WIDTH-1:0] r_in, // 输入红色通道
    input wire [DATA_WIDTH-1:0] g_in, // 输入绿色通道
    input wire [DATA_WIDTH-1:0] b_in, // 输入蓝色通道
    // DDR3接口（加载神经网络预训练参数）
    input wire [DDR3_DATA_W-1:0] ddr3_rdata, // DDR3读数据
    input wire ddr3_rready,                 // DDR3读就绪
    output reg [DDR3_ADDR_W-1:0] ddr3_raddr, // DDR3读地址
    output reg ddr3_ren,                    // DDR3读使能
    // 图像输出接口（与后续滤波/锐化模块对接）
    output reg [DATA_WIDTH-1:0] r_out, // 输出红色通道
    output reg [DATA_WIDTH-1:0] g_out, // 输出绿色通道
    output reg [DATA_WIDTH-1:0] b_out, // 输出蓝色通道
    output reg data_valid              // 输出数据有效信号
);

// -------------------------- 1. 内部信号定义 --------------------------
// 1.1 参数加载相关信号
reg [2:0] param_load_state;  // 参数加载状态机（IDLE→READ→STORE→READY）
reg [2:0] param_cnt;         // 已加载参数计数器（0~4对应A0~A4）
reg [15:0] ae_param [0:AE_PARAM_NUM-1]; // 存储DDR3加载的AE参数（A0~A4，16位定点）
reg param_load_done;         // 参数加载完成标志

// 1.2 亮度统计相关信号
reg [31:0] frame_bright_sum; // 单帧亮度总和（避免溢出，32位宽）
reg [23:0] frame_pixel_cnt;  // 单帧像素计数器
reg vsync_prev;              // 上一周期vsync信号（检测帧结束）
wire frame_end;              // 帧结束标志（vsync下降沿）
wire [DATA_WIDTH-1:0] pixel_bright; // 当前像素亮度（文档YUV公式）

// 1.3 神经网络辅助曝光计算信号
reg [15:0] iter_bright [0:AE_PARAM_NUM-1]; // 多项式迭代中间结果（E0~E4）
reg [15:0] final_gain;       // 最终曝光增益（16位定点：高8位整数，低8位小数）
reg [1:0] calc_pipeline;     // 计算流水线状态（统计→迭代→增益）

// -------------------------- 2. 核心逻辑实现 --------------------------
// 2.1 像素亮度计算（严格遵循文档公式：Y=(77R+150G+29B)>>8）
assign pixel_bright = ( (77 * r_in) + (150 * g_in) + (29 * b_in) ) >> 8;

// 2.2 帧结束检测（用于触发亮度统计与增益更新）
assign frame_end = vsync_prev & ~vsync;
always @(posedge clk or negedge rstn) begin
    if (!rstn) begin
        vsync_prev <= 1'b0;
    end else begin
        vsync_prev <= vsync;
    end
end

// 2.3 DDR3参数加载（加载PC端训练的AE参数A0~A4）
always @(posedge clk or negedge rstn) begin
    if (!rstn) begin
        param_load_state <= 3'd0; // IDLE状态
        param_cnt        <= 3'd0;
        ddr3_raddr       <= {DDR3_ADDR_W{1'b0}};
        ddr3_ren         <= 1'b0;
        param_load_done  <= 1'b0;
        for (integer i=0; i<AE_PARAM_NUM; i=i+1) begin
            ae_param[i] <= 16'h0000;
        end
    end else begin
        case (param_load_state)
            3'd0: begin // IDLE：等待系统初始化完成
                if (rstn) begin // 复位释放后，启动参数加载
                    ddr3_raddr <= 24'h000000; // AE参数在DDR3中的起始地址（文档约定）
                    ddr3_ren   <= 1'b1;       // 发起DDR3读请求
                    param_load_state <= 3'd1;
                end
            end
            3'd1: begin // READ：等待DDR3读就绪
                if (ddr3_rready) begin
                    // 读取DDR3数据（32位拆分为2个16位参数，文档参数存储格式）
                    ae_param[param_cnt]   <= ddr3_rdata[15:0];
                    ae_param[param_cnt+1] <= ddr3_rdata[31:16];
                    param_cnt <= param_cnt + 3'd2;
                    ddr3_ren  <= 1'b0; // 关闭读使能
                    param_load_state <= 3'd2;
                end
            end
            3'd2: begin // STORE：判断参数是否加载完成
                if (param_cnt >= AE_PARAM_NUM) begin
                    param_load_done  <= 1'b1; // 所有参数（A0~A4）加载完成
                    param_load_state <= 3'd3; // 进入READY状态
                end else begin
                    // 未完成，继续读取下一个DDR3地址
                    ddr3_raddr <= ddr3_raddr + 24'd4; // DDR3按4字节对齐
                    ddr3_ren   <= 1'b1;
                    param_load_state <= 3'd1;
                end
            end
            3'd3: begin // READY：参数加载完成，等待图像处理
                param_load_state <= 3'd3;
            end
        endcase
    end
end

// 2.4 单帧亮度统计（仅在参数加载完成后执行）
always @(posedge clk or negedge rstn) begin
    if (!rstn || !param_load_done) begin
        frame_bright_sum <= 32'd0;
        frame_pixel_cnt  <= 24'd0;
    end else if (href && vsync) begin // 行有效+帧有效，统计当前像素
        frame_bright_sum <= frame_bright_sum + pixel_bright;
        frame_pixel_cnt  <= frame_pixel_cnt + 24'd1;
    end else if (frame_end) begin // 帧结束，清零统计值
        frame_bright_sum <= 32'd0;
        frame_pixel_cnt  <= 24'd0;
    end
end
reg [15:0] avg_bright; // 单帧平均亮度（16位定点）
// 2.5 神经网络辅助增益计算（基于文档多项式迭代模型：E_n = I×E_{n-1} + A_n）
always @(posedge clk or negedge rstn) begin
    if (!rstn || !param_load_done) begin
        for (integer i=0; i<AE_PARAM_NUM; i=i+1) begin
            iter_bright[i] <= 16'h0000;
        end
        final_gain     <= 16'h1000; // 初始增益1.0（16位定点）
        calc_pipeline  <= 2'd0;
    end else if (frame_end) begin // 帧结束后，计算下一帧曝光增益
        
        
        // 步骤1：计算当前帧平均亮度
        avg_bright = (frame_bright_sum << 8) / frame_pixel_cnt; // 左移8位保留小数
        
        // 步骤2：多项式迭代计算（E0=A0，E1=I×E0+A1，...，E4=I×E3+A4）
        iter_bright[0] = ae_param[0]; // E0 = A0（神经网络参数A0）
        iter_bright[1] = ( (avg_bright * iter_bright[0]) >> 8 ) + ae_param[1]; // E1=I×E0+A1
        iter_bright[2] = ( (avg_bright * iter_bright[1]) >> 8 ) + ae_param[2]; // E2=I×E1+A2
        iter_bright[3] = ( (avg_bright * iter_bright[2]) >> 8 ) + ae_param[3]; // E3=I×E2+A3
        iter_bright[4] = ( (avg_bright * iter_bright[3]) >> 8 ) + ae_param[4]; // E4=I×E3+A4
        
        // 步骤3：计算最终曝光增益（结合目标亮度与迭代结果）
        final_gain = ( (TARGET_BRIGHT << 8) * iter_bright[4] ) / (avg_bright << 4);
        calc_pipeline <= 2'd1; // 计算完成，标记可应用增益
    end
end

// 2.6 曝光校正应用（流水线处理，避免延迟）
reg [DATA_WIDTH-1:0] r_buf, g_buf, b_buf;
always @(posedge clk or negedge rstn) begin
    if (!rstn || !param_load_done) begin
        r_out <= 8'd0;
        g_out <= 8'd0;
        b_out <= 8'd0;
        data_valid <= 1'b0;
    end else begin
        // 流水线1：缓冲输入像素（与增益计算同步）
        
        r_buf <= r_in;
        g_buf <= g_in;
        b_buf <= b_in;
        
        // 流水线2：应用曝光增益（定点乘法，避免溢出）
        if (calc_pipeline == 2'd1 && href && vsync) begin
            r_out <= ( (r_buf * final_gain) >> 8 ) > 8'd255 ? 8'd255 : ( (r_buf * final_gain) >> 8 );
            g_out <= ( (g_buf * final_gain) >> 8 ) > 8'd255 ? 8'd255 : ( (g_buf * final_gain) >> 8 );
            b_out <= ( (b_buf * final_gain) >> 8 ) > 8'd255 ? 8'd255 : ( (b_buf * final_gain) >> 8 );
        end else begin
            r_out <= r_buf;
            g_out <= g_buf;
            b_out <= b_buf;
        end
        
        // 数据有效信号与图像同步
        data_valid <= href && vsync;
    end
end

endmodule