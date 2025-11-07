`timescale 1ns / 1ps

module Saturation_adj#(
parameter [8:0]  ADJUST_VAL = 128 // 饱和度调节参数，9位，默认值为128
)  
(
    input  wire             I_clk  ,    // 输入时钟信号
    input  wire             I_rst_n,    // 输入复位信号，低电平有效

    input  wire             I_tuser  ,  // 帧开始信号
    input  wire  [7:0]      s_r, s_g, s_b,
    input  wire             I_tvalid ,  // 输入数据有效信号

    output wire             O_tuser  ,  // 输出帧开始信号
    output wire  [7:0]      m_r, m_g, m_b,
    output wire             O_tvalid    // 输出数据有效信号
);

/*****************************************************************
                        将输入的96位数据切分为4个24位的像素，以便后续处理                                        
*****************************************************************/


    // 定义RGB888格式的数组，存储每个像素的R、G、B分量
    wire [7:0]  rgb888_r;
    wire [7:0]  rgb888_g;
    wire [7:0]  rgb888_b;

    // 从每个像素中提取R、G、B分量，注意位宽和位置
    assign   rgb888_r = s_r;   // 第1个像素的R分量
    assign   rgb888_g = s_g ;   // 第1个像素的G分量
    assign   rgb888_b = s_b ;   // 第1个像素的B分量



/*****************************************************************
                        信号声明部分                                         
*****************************************************************/
    // 定义调整值数组，每个像素一个调整值
    wire [8:0]   adjust_val;

    // 将参数ADJUST_VAL赋值给每个像素的调整值
    assign adjust_val = ADJUST_VAL;

    
    // 定义用于同步的寄存器，延迟输入的控制信号
    reg  [3:0]   I_tlast_r ;
    reg  [3:0]   I_tuser_r ;
    reg  [3:0]   I_tvalid_r;

    // 定义用于计算亮度Y的中间变量
    reg  [16:0]  Y_R_m;
    reg  [17:0]  Y_G_m;
    reg  [14:0]  Y_B_m;

    // 定义用于存储第一级流水线的RGB值
    reg  [7:0]   rgb888_r_r0;
    reg  [7:0]   rgb888_g_r0;
    reg  [7:0]   rgb888_b_r0;
    reg  [8:0]   RGB_C;
    
    // 定义Y的计算结果
    wire [17:0]  Y_w;
    reg  [7:0]   Y  ;

    // 定义用于存储第二级流水线的RGB值
    reg  [7:0]   rgb888_r_r1;
    reg  [7:0]   rgb888_g_r1;
    reg  [7:0]   rgb888_b_r1;

    // 定义Y_C的符号位和绝对值，用于判断调整值的正负
    reg          Y_C_sign;
    reg  [7:0]   Y_C_abs ;

    // 定义用于存储第三级流水线的中间结果
    reg  [16:0]   Y_m;

    reg  [16:0]   rgb888_r_r2;
    reg  [16:0]   rgb888_g_r2;
    reg  [16:0]   rgb888_b_r2;

    // 定义Y_m_s等用于符号扩展的变量
    wire [18:0] Y_m_s;
    wire [18:0] Y_R_m_s;
    wire [18:0] Y_G_m_s;
    wire [18:0] Y_B_m_s;

    // 定义最终新的RGB值
    reg  [7:0]  R_new;
    reg  [7:0]  G_new;
    reg  [7:0]  B_new;
    

    // 定义用于亮度计算的常数系数
    parameter C0 = 9'd306;  // 0.299*1024，用于R分量
    parameter C1 = 10'd601; // 0.587*1024，用于G分量
    parameter C2 = 7'd117;  // 0.114*1024，用于B分量

/*****************************************************************
                    计算部分，实现饱和度调整                                         
*****************************************************************/


        // 第一级流水线，计算Y的各部分并保存RGB值
        // Y=0.299*R+0.587*G+0.114*B
        always @(posedge I_clk or negedge I_rst_n) begin
            if(!I_rst_n) begin
                {Y_R_m, Y_G_m, Y_B_m} <= 0;
                {rgb888_r_r0, rgb888_g_r0, rgb888_b_r0} <= 0;
                RGB_C <= 0;
            end 
            else if(I_tvalid)begin
                Y_R_m <= rgb888_r*C0; // R分量乘以系数C0
                Y_G_m <= rgb888_g*C1; // G分量乘以系数C1
                Y_B_m <= rgb888_b*C2; // B分量乘以系数C2
                {rgb888_r_r0, rgb888_g_r0, rgb888_b_r0} <= {rgb888_r, rgb888_g, rgb888_b};
                RGB_C <= 255 + adjust_val; // 计算RGB_C，用于后续计算
            end
        end
        // 将Y_R_m、Y_G_m、Y_B_m相加，得到Y_w
        assign Y_w = Y_R_m + Y_G_m + Y_B_m;
    
        // 第二级流水线，对Y进行截取，并同步RGB值和调整值的符号与绝对值
        always @(posedge I_clk or negedge I_rst_n) begin
            if(!I_rst_n) begin
                Y <= 0;
                {rgb888_r_r1, rgb888_g_r1, rgb888_b_r1} <= 0;
                {Y_C_sign, Y_C_abs} <= 0;
            end 
            else if(I_tvalid_r[0])begin
                Y <= Y_w[17:10]; // 截取Y_w的高位，得到Y
                {rgb888_r_r1, rgb888_g_r1, rgb888_b_r1} <= {rgb888_r_r0, rgb888_g_r0, rgb888_b_r0};
                Y_C_sign <= adjust_val[8]; // 判断调整值的符号位，最高位为符号
                Y_C_abs <= adjust_val[8] ? (~adjust_val[7:0] + 1) : adjust_val;// 如果为负数，取补码+1，否则直接取值
            end
        end   
    
        // 第三级流水线，计算Y_m和RGB的中间值
        always @(posedge I_clk or negedge I_rst_n) begin
            if(!I_rst_n) begin
                Y_m <= 0;
                {rgb888_r_r2, rgb888_g_r2, rgb888_b_r2} <= 0;
            end 
            else if(I_tvalid_r)begin
                Y_m <= Y*Y_C_abs; // Y乘以调整值的绝对值
                rgb888_r_r2 <= rgb888_r_r1*RGB_C; // R分量乘以RGB_C
                rgb888_g_r2 <= rgb888_g_r1*RGB_C; // G分量乘以RGB_C
                rgb888_b_r2 <= rgb888_b_r1*RGB_C; // B分量乘以RGB_C
            end
        end
        
        // 根据调整值的符号位，对Y_m取反或保持不变
        assign Y_m_s = (~Y_C_sign) ? (~{2'b0, Y_m} + 1) : {2'b0, Y_m};
    
        // 计算新的RGB分量
        assign Y_R_m_s = Y_m_s + rgb888_r_r2;
        assign Y_G_m_s = Y_m_s + rgb888_g_r2;
        assign Y_B_m_s = Y_m_s + rgb888_b_r2;
    
        // 第四级流水线，对计算结果进行饱和处理，防止溢出，并得到最终的RGB值
        always @(posedge I_clk or negedge I_rst_n) begin
            if(!I_rst_n) begin
                {R_new, G_new, B_new} <= 0;
            end 
            else if(I_tvalid_r)begin
                // 判断结果是否为负数或溢出，进行裁剪
                R_new <= Y_R_m_s[18] ? 0 : Y_R_m_s[17:16] > 0 ? 255 : Y_R_m_s[15:8];
                G_new <= Y_G_m_s[18] ? 0 : Y_G_m_s[17:16] > 0 ? 255 : Y_G_m_s[15:8];
                B_new <= Y_B_m_s[18] ? 0 : Y_B_m_s[17:16] > 0 ? 255 : Y_B_m_s[15:8];
            end
        end       


    always @(posedge I_clk or negedge I_rst_n) begin
        if(!I_rst_n) 
            {I_tuser_r,I_tvalid_r} <= 0;
        else begin
            I_tuser_r <= {I_tuser_r[2:0],I_tuser};    // 同步I_tuser信号
            I_tvalid_r <= {I_tvalid_r[2:0],I_tvalid}; // 同步I_tvalid信号
        end
    end

    // 输出同步的控制信号 
    assign  O_tuser  = I_tuser_r[3];   
    assign  O_tvalid = I_tvalid_r[3];

    // 将新的RGB值组合成输出数据
    assign m_r = R_new;
	assign m_g = G_new;
	assign m_b = B_new;

endmodule

