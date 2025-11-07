/*-----------------------------------------------------------------------
                                 \\\|///
                               \\  - -  //
                                (  @ @  )
+-----------------------------oOOo-(_)-oOOo-----------------------------+
CONFIDENTIAL IN CONFIDENCE
This confidential and proprietary software may be only used as authorized
by a licensing agreement from CrazyBingo (Thereturnofbingo).
In the event of publication, the following notice is applicable:
Copyright (C) 2013-20xx CrazyBingo Corporation
The entire notice above must be reproduced on all authorized copies.
Author				:		CrazyBingo
Technology blogs 	: 		www.crazyfpga.com
Email Address 		: 		crazyfpga@vip.qq.com
Filename			:		FPGA_UART_Test.v
Date				:		2013-10-31
Description			:		Test UART Communication with frame parse (send param1 and param2)
Modification History	:
Date			By			Version			Change Description
=========================================================================
13/10/31		CrazyBingo	1.0				Original
25/10/22		Modified	1.1				Add frame parse, disable loopback
25/10/22		Modified	1.2				Send param1 and param2 in order when frame is valid
-------------------------------------------------------------------------
|                                     Oooo								|
+------------------------------oooO--(   )-----------------------------+
                              (   )   ) /
                               \ (   (_/
                                \_)
----------------------------------------------------------------------*/   

/*`timescale 1ns/1ns
module FPGA_UART_Test
(
	//global clock
    input               pll_inst1_CLKOUT0,  //96MHz
    input               pll_inst1_LOCKED,
	
	//user interface
	input				fpga_rxd,		//pc 2 fpga uart receiver
	output				fpga_txd,		//fpga 2 pc uart transfer	
	output reg          uart_awb_en,
	output reg          uart_ae_en,
    output reg [7:0]    uart_ae_parameter,
    output reg          uart_noise_en,
    output reg          uart_denoise_en,
    output reg          uart_extinction_en,
    output reg [15:0]   uart_extinction_parameter,
    output reg          uart_dark_en,
    output reg          uart_sharpen_en,
    output reg          uart_edge_en,
    output reg [7:0]    uart_edge_parameter
);
wire    clk_ref = pll_inst1_CLKOUT0;    //96MHz
wire    sys_rst_n = pll_inst1_LOCKED;


//------------------------------------
//Precise clk divider
wire	divide_clken;
integer_divider	
#(
	.DEVIDE_CNT	(52)	//115200bps * 16 (96MHz / 52 ≈ 1.8432MHz = 115200 * 16)
)
u_integer_devider
(
	//global
	.clk				(clk_ref),		//96MHz clock
	.rst_n				(sys_rst_n),    //global reset
	
	//user interface
	.divide_clken		(divide_clken)
);


wire	clken_16bps = divide_clken;
//---------------------------------
//Data receive for PC to FPGA.
wire			rxd_flag;
wire	[7:0]	rxd_data;
uart_receiver	u_uart_receiver
(
	//gobal clock
	.clk			(clk_ref),
	.rst_n			(sys_rst_n),
	
	//uart interface
	.clken_16bps	(clken_16bps),	//clk_bps * 16
	.rxd			(fpga_rxd),		//uart txd interface
	
	//user interface
	.rxd_data		(rxd_data),		//uart data receive
	.rxd_flag		(rxd_flag)  	//uart data receive done
);

//---------------------------------
//Frame parse logic: 0x55 [param1] [param2] 0xff
localparam [1:0] IDLE        = 2'd0;  //等待帧头0x55
localparam [1:0] WAIT_PARAM1 = 2'd1;  //等待参数1
localparam [1:0] WAIT_PARAM2 = 2'd2;  //等待参数2
localparam [1:0] WAIT_END    = 2'd3;  //等待帧尾0xff

reg [1:0] current_state;
reg [1:0] next_state;

//寄存器存储参数1和参数2
reg [7:0] param1_reg;  //存储参数1
reg [7:0] param2_reg;  //存储参数2

//帧解析完成标志（正确接收完整帧时置位）
reg frame_valid;

//状态机时序逻辑
always @(posedge clk_ref or negedge sys_rst_n) begin
    if (!sys_rst_n) begin
        current_state <= IDLE;
    end else begin
        current_state <= next_state;
    end
end

//状态机组合逻辑-状态转换
always @(*) begin
    case (current_state)
        IDLE: begin
            //收到帧头0x55则进入下一状态
            if (rxd_flag && rxd_data == 8'h55) begin
                next_state = WAIT_PARAM1;
            end else begin
                next_state = IDLE;
            end
        end
        
        WAIT_PARAM1: begin
            //收到任意字节作为参数1，存入寄存器并进入下一状态
            if (rxd_flag) begin
                next_state = WAIT_PARAM2;
            end else begin
                next_state = WAIT_PARAM1;
            end
        end
        
        WAIT_PARAM2: begin
            //收到任意字节作为参数2，存入寄存器并进入下一状态
            if (rxd_flag) begin
                next_state = WAIT_END;
            end else begin
                next_state = WAIT_PARAM2;
            end
        end
        
        WAIT_END: begin
            //无论帧尾是否正确，都回到IDLE（仅正确时触发发送）
            if (rxd_flag) begin
                next_state = IDLE;
            end else begin
                next_state = WAIT_END;
            end
        end
        
        default: next_state = IDLE;
    endcase
end

//参数存储与帧有效标志逻辑
always @(posedge clk_ref or negedge sys_rst_n) begin
    if (!sys_rst_n) begin
        param1_reg <= 8'd0;
        param2_reg <= 8'd0;
        frame_valid <= 1'b0;
		uart_awb_en <= 1'b0;
		uart_ae_en <= 1'b0;
        uart_ae_parameter <= 8'd100;
        uart_noise_en <= 8'd0;
        uart_denoise_en <= 1'b0;
        uart_extinction_en <= 1'b0;
        uart_extinction_parameter <= 16'h0;
        uart_dark_en <= 1'b0;
        uart_sharpen_en <= 1'b0;
        uart_edge_en <= 1'b0;
        uart_edge_parameter <= 8'd100;
    end else begin
        frame_valid <= 1'b0;  //默认无效，仅在特定条件下置位
        case (current_state)
            WAIT_PARAM1: begin
                if (rxd_flag) begin  //收到参数1时存储
                    param1_reg <= rxd_data;
                end
            end
            WAIT_PARAM2: begin
                if (rxd_flag) begin  //收到参数2时存储
                    param2_reg <= rxd_data;
                end
            end
            WAIT_END: begin
                if (rxd_flag && rxd_data == 8'hff) begin  //帧尾正确时，标记帧有效
                    frame_valid <= 1'b1;
					if (param1_reg == 8'h00 && param2_reg == 8'h01) begin
                        uart_awb_en <= 1'b1;
                    end
                    else if (param1_reg == 8'h00 && param2_reg == 8'h00) begin
                        uart_awb_en <= 1'b0;
                    end
					else if (param1_reg == 8'h10 && param2_reg == 8'h01) begin
                        uart_ae_en <= 1'b1;
                    end
                    else if (param1_reg == 8'h10 && param2_reg == 8'h00) begin
                        uart_ae_en <= 1'b0;
                    end
                    else if (param1_reg == 8'h02) begin
                        uart_ae_parameter <= param2_reg;
                    end
                    else if (param1_reg == 8'h03 && param2_reg == 8'h00) begin
                        uart_noise_en <= 1'b0;
                    end
                    else if (param1_reg == 8'h03 && param2_reg == 8'h01) begin
                        uart_noise_en <= 1'b1;
                    end
                    else if (param1_reg == 8'h04 && param2_reg == 8'h00) begin
                        uart_denoise_en <= 1'b0;
                    end
                    else if (param1_reg == 8'h04 && param2_reg == 8'h01) begin
                        uart_denoise_en <= 1'b1;
                    end
                    else if (param1_reg == 8'h05 && param2_reg == 8'h00) begin
                        uart_extinction_en <= 1'b0;
                    end
                    else if (param1_reg == 8'h05 && param2_reg == 8'h01) begin
                        uart_extinction_en <= 1'b1;
                    end
                    else if (param1_reg == 8'h01) begin
                        uart_extinction_parameter <= param2_reg;
                    end
                    else if (param1_reg == 8'h06 && param2_reg == 8'h00) begin
                        uart_dark_en <= 1'b0;
                    end
                    else if (param1_reg == 8'h06 && param2_reg == 8'h01) begin
                        uart_dark_en <= 1'b1;
                    end
                    else if (param1_reg == 8'h07 && param2_reg == 8'h00) begin
                        uart_sharpen_en <= 1'b0;
                    end
                    else if (param1_reg == 8'h07 && param2_reg == 8'h01) begin
                        uart_sharpen_en <= 1'b1;
                    end
                    else if (param1_reg == 8'h08 && param2_reg == 8'h00) begin
                        uart_edge_en <= 1'b0;
                    end
                    else if (param1_reg == 8'h08 && param2_reg == 8'h01) begin
                        uart_edge_en <= 1'b1;
                    end
                     else if (param1_reg == 8'h09) begin
                        uart_edge_parameter <= param2_reg;
                    end
                end
            end
            default: begin
                //默认状态不操作
            end
        endcase
    end
end

//---------------------------------
//发送控制逻辑：依次发送参数1和参数2
localparam [1:0] SEND_IDLE    = 2'd0;  //发送空闲
localparam [1:0] SEND_PARAM1  = 2'd1;  //发送参数1
localparam [1:0] SEND_PARAM2  = 2'd2;  //发送参数2

reg [1:0] send_state;
reg [1:0] send_next_state;
reg txd_en;           //发送使能
reg [7:0] txd_data;   //发送数据
wire txd_flag;        //发送完成标志

//发送状态机时序逻辑
always @(posedge clk_ref or negedge sys_rst_n) begin
    if (!sys_rst_n) begin
        send_state <= SEND_IDLE;
    end else begin
        send_state <= send_next_state;
    end
end

//发送状态机组合逻辑-状态转换
always @(*) begin
    case (send_state)
        SEND_IDLE: begin
            //当帧有效时，进入发送参数1状态
            if (frame_valid) begin
                send_next_state = SEND_PARAM1;
            end else begin
                send_next_state = SEND_IDLE;
            end
        end
        SEND_PARAM1: begin
            //参数1发送完成后，进入发送参数2状态
            if (txd_flag) begin
                send_next_state = SEND_PARAM2;
            end else begin
                send_next_state = SEND_PARAM1;
            end
        end
        SEND_PARAM2: begin
            //参数2发送完成后，回到空闲状态
            if (txd_flag) begin
                send_next_state = SEND_IDLE;
            end else begin
                send_next_state = SEND_PARAM2;
            end
        end
        default: send_next_state = SEND_IDLE;
    endcase
end

//发送数据与使能控制
always @(*) begin
    case (send_state)
        SEND_IDLE: begin
            txd_en = 1'b0;
            txd_data = 8'd0;  //空闲时无数据
        end
        SEND_PARAM1: begin
            txd_en = 1'b1;    //使能发送
            txd_data = param1_reg;  //发送参数1
        end
        SEND_PARAM2: begin
            txd_en = 1'b1;    //使能发送
            txd_data = param2_reg;  //发送参数2
        end
        default: begin
            txd_en = 1'b0;
            txd_data = 8'd0;
        end
    endcase
end

//---------------------------------
//UART发送模块
uart_transfer	u_uart_transfer
(
	//gobal clock
	.clk			(clk_ref),
	.rst_n			(sys_rst_n),
	
	//uart interface
	.clken_16bps	(clken_16bps),	//clk_bps * 16
	.txd			(fpga_txd),  	//uart txd interface
           
	//user interface   
	.txd_en			(txd_en),		//发送使能
	.txd_data		(txd_data), 	//发送数据（参数1或参数2）
	.txd_flag		(txd_flag)  	//发送完成标志
);

endmodule*/
/*-----------------------------------------------------------------------
                                 \\\|///
                               \\  - -  //
                                (  @ @  )
+-----------------------------oOOo-(_)-oOOo-----------------------------+
CONFIDENTIAL IN CONFIDENCE
This confidential and proprietary software may be only used as authorized
by a licensing agreement from CrazyBingo (Thereturnofbingo).
In the event of publication, the following notice is applicable:
Copyright (C) 2013-20xx CrazyBingo Corporation
The entire notice above must be reproduced on all authorized copies.
Author				:		CrazyBingo
Technology blogs 	: 		www.crazyfpga.com
Email Address 		: 		crazyfpga@vip.qq.com
Filename			:		FPGA_UART_Test.v
Date				:		2013-10-31
Description			:		Test UART Communication with frame parse (send param1 and param2)
Modification History	:
Date			By			Version			Change Description
=========================================================================
13/10/31		CrazyBingo	1.0				Original
25/10/22		Modified	1.1				Add frame parse, disable loopback
25/10/22		Modified	1.2				Send param1 and param2 in order when frame is valid
-------------------------------------------------------------------------
|                                     Oooo								|
+------------------------------oooO--(   )-----------------------------+
                              (   )   ) /
                               \ (   (_/
                                \_)
----------------------------------------------------------------------*/   

`timescale 1ns/1ns
module FPGA_UART_Test
(
	//global clock
    input               pll_inst1_CLKOUT0,  //96MHz
    input               pll_inst1_LOCKED,
	
	//user interface
	input				fpga_rxd,		//pc 2 fpga uart receiver
	output				fpga_txd,		//fpga 2 pc uart transfer	
	output reg          uart_awb_en,
	output reg          uart_ae_en,
    output reg          uart_ae_en_1,
    output reg [7:0]    uart_ae_parameter,
    output reg          uart_noise_en,
    output reg          uart_denoise_en,
    output reg          uart_denoise_en_1,
    output reg          uart_extinction_en,
    output reg [15:0]   uart_extinction_parameter,
    output reg          uart_dark_en,
    output reg          uart_sharpen_en,
    output reg          uart_edge_en,
    output reg [7:0]    uart_edge_parameter
);
wire    clk_ref = pll_inst1_CLKOUT0;    //96MHz
wire    sys_rst_n = pll_inst1_LOCKED;


//------------------------------------
//Precise clk divider
wire	divide_clken;
integer_divider	
#(
	.DEVIDE_CNT	(52)	//115200bps * 16 (96MHz / 52 ≈ 1.8432MHz = 115200 * 16)
)
u_integer_devider
(
	//global
	.clk				(clk_ref),		//96MHz clock
	.rst_n				(sys_rst_n),    //global reset
	
	//user interface
	.divide_clken		(divide_clken)
);


wire	clken_16bps = divide_clken;
//---------------------------------
//Data receive for PC to FPGA.
wire			rxd_flag;
wire	[7:0]	rxd_data;
uart_receiver	u_uart_receiver
(
	//gobal clock
	.clk			(clk_ref),
	.rst_n			(sys_rst_n),
	
	//uart interface
	.clken_16bps	(clken_16bps),	//clk_bps * 16
	.rxd			(fpga_rxd),		//uart txd interface
	
	//user interface
	.rxd_data		(rxd_data),		//uart data receive
	.rxd_flag		(rxd_flag)  	//uart data receive done
);

//---------------------------------
//Frame parse logic: 0x55 [param1] [param2] 0xff
localparam [1:0] IDLE        = 2'd0;  //等待帧头0x55
localparam [1:0] WAIT_PARAM1 = 2'd1;  //等待参数1
localparam [1:0] WAIT_PARAM2 = 2'd2;  //等待参数2
localparam [1:0] WAIT_END    = 2'd3;  //等待帧尾0xff

reg [1:0] current_state;
reg [1:0] next_state;

//寄存器存储参数1和参数2
reg [7:0] param1_reg;  //存储参数1
reg [7:0] param2_reg;  //存储参数2

//帧解析完成标志（正确接收完整帧时置位）
reg frame_valid;

//状态机时序逻辑
always @(posedge clk_ref or negedge sys_rst_n) begin
    if (!sys_rst_n) begin
        current_state <= IDLE;
    end else begin
        current_state <= next_state;
    end
end

//状态机组合逻辑-状态转换
always @(*) begin
    case (current_state)
        IDLE: begin
            //收到帧头0x55则进入下一状态
            if (rxd_flag && rxd_data == 8'h55) begin
                next_state = WAIT_PARAM1;
            end else begin
                next_state = IDLE;
            end
        end
        
        WAIT_PARAM1: begin
            //收到任意字节作为参数1，存入寄存器并进入下一状态
            if (rxd_flag) begin
                next_state = WAIT_PARAM2;
            end else begin
                next_state = WAIT_PARAM1;
            end
        end
        
        WAIT_PARAM2: begin
            //收到任意字节作为参数2，存入寄存器并进入下一状态
            if (rxd_flag) begin
                next_state = WAIT_END;
            end else begin
                next_state = WAIT_PARAM2;
            end
        end
        
        WAIT_END: begin
            //无论帧尾是否正确，都回到IDLE（仅正确时触发发送）
            if (rxd_flag) begin
                next_state = IDLE;
            end else begin
                next_state = WAIT_END;
            end
        end
        
        default: next_state = IDLE;
    endcase
end

//参数存储与帧有效标志逻辑
always @(posedge clk_ref or negedge sys_rst_n) begin
    if (!sys_rst_n) begin
        param1_reg <= 8'd0;
        param2_reg <= 8'd0;
        frame_valid <= 1'b0;
		uart_awb_en <= 1'b0;
        uart_ae_en_1 <= 1'b0;
		uart_ae_en <= 1'b0;
        uart_ae_parameter <= 8'd100;
        uart_noise_en <= 8'd0;
        uart_denoise_en <= 1'b0;
        uart_denoise_en_1 <= 1'b0;
        uart_extinction_en <= 1'b0;
        uart_extinction_parameter <= 16'h0;
        uart_dark_en <= 1'b0;
        uart_sharpen_en <= 1'b0;
        uart_edge_en <= 1'b0;
        uart_edge_parameter <= 8'd100;
    end else begin
        frame_valid <= 1'b0;  //默认无效，仅在特定条件下置位
        case (current_state)
            WAIT_PARAM1: begin
                if (rxd_flag) begin  //收到参数1时存储
                    param1_reg <= rxd_data;
                end
            end
            WAIT_PARAM2: begin
                if (rxd_flag) begin  //收到参数2时存储
                    param2_reg <= rxd_data;
                end
            end
            WAIT_END: begin
                if (rxd_flag && rxd_data == 8'hff) begin  //帧尾正确时，标记帧有效
                    frame_valid <= 1'b1;
					if (param1_reg == 8'h00 && param2_reg == 8'h01) begin
                        uart_awb_en <= 1'b1;
                    end
                    else if (param1_reg == 8'h00 && param2_reg == 8'h00) begin
                        uart_awb_en <= 1'b0;
                    end
					else if (param1_reg == 8'h10 && param2_reg == 8'h01) begin
                        uart_ae_en <= 1'b1;
                    end
                    else if (param1_reg == 8'h10 && param2_reg == 8'h00) begin
                        uart_ae_en <= 1'b0;
                    end
                    else if (param1_reg == 8'h02) begin
                        uart_ae_parameter <= param2_reg;
                    end
                    else if (param1_reg == 8'h03 && param2_reg == 8'h00) begin
                        uart_noise_en <= 1'b0;
                    end
                    else if (param1_reg == 8'h03 && param2_reg == 8'h01) begin
                        uart_noise_en <= 1'b1;
                    end
                    else if (param1_reg == 8'h04 && param2_reg == 8'h00) begin
                        uart_denoise_en <= 1'b0;
                    end
                    else if (param1_reg == 8'h04 && param2_reg == 8'h01) begin
                        uart_denoise_en <= 1'b1;
                    end
                    else if (param1_reg == 8'h05 && param2_reg == 8'h00) begin
                        uart_extinction_en <= 1'b0;
                    end
                    else if (param1_reg == 8'h05 && param2_reg == 8'h01) begin
                        uart_extinction_en <= 1'b1;
                    end
                    else if (param1_reg == 8'h01) begin
                        uart_extinction_parameter <= param2_reg;
                    end
                    else if (param1_reg == 8'h06 && param2_reg == 8'h00) begin
                        uart_dark_en <= 1'b0;
                    end
                    else if (param1_reg == 8'h06 && param2_reg == 8'h01) begin
                        uart_dark_en <= 1'b1;
                    end
                    else if (param1_reg == 8'h07 && param2_reg == 8'h00) begin
                        uart_sharpen_en <= 1'b0;
                    end
                    else if (param1_reg == 8'h07 && param2_reg == 8'h01) begin
                        uart_sharpen_en <= 1'b1;
                    end
                    else if (param1_reg == 8'h08 && param2_reg == 8'h00) begin
                        uart_edge_en <= 1'b0;
                    end
                    else if (param1_reg == 8'h08 && param2_reg == 8'h01) begin
                        uart_edge_en <= 1'b1;
                    end
                     else if (param1_reg == 8'h09) begin
                        uart_edge_parameter <= param2_reg;
                    end
                    if (param1_reg == 8'h11 && param2_reg == 8'h00) begin
                        uart_denoise_en_1 <= 1'b0;
                    end
                    else if (param1_reg == 8'h11 && param2_reg == 8'h01) begin
                        uart_denoise_en_1 <= 1'b1;
                    end
                     if (param1_reg == 8'h12 && param2_reg == 8'h00) begin
                        uart_ae_en_1 <= 1'b0;
                    end
                    else if (param1_reg == 8'h12 && param2_reg == 8'h01) begin
                        uart_ae_en_1 <= 1'b1;
                    end
                end
            end
            default: begin
                //默认状态不操作
            end
        endcase
    end
end

//---------------------------------
//发送控制逻辑：依次发送参数1和参数2
localparam [1:0] SEND_IDLE    = 2'd0;  //发送空闲
localparam [1:0] SEND_PARAM1  = 2'd1;  //发送参数1
localparam [1:0] SEND_PARAM2  = 2'd2;  //发送参数2

reg [1:0] send_state;
reg [1:0] send_next_state;
reg txd_en;           //发送使能
reg [7:0] txd_data;   //发送数据
wire txd_flag;        //发送完成标志

//发送状态机时序逻辑
always @(posedge clk_ref or negedge sys_rst_n) begin
    if (!sys_rst_n) begin
        send_state <= SEND_IDLE;
    end else begin
        send_state <= send_next_state;
    end
end

//发送状态机组合逻辑-状态转换
always @(*) begin
    case (send_state)
        SEND_IDLE: begin
            //当帧有效时，进入发送参数1状态
            if (frame_valid) begin
                send_next_state = SEND_PARAM1;
            end else begin
                send_next_state = SEND_IDLE;
            end
        end
        SEND_PARAM1: begin
            //参数1发送完成后，进入发送参数2状态
            if (txd_flag) begin
                send_next_state = SEND_PARAM2;
            end else begin
                send_next_state = SEND_PARAM1;
            end
        end
        SEND_PARAM2: begin
            //参数2发送完成后，回到空闲状态
            if (txd_flag) begin
                send_next_state = SEND_IDLE;
            end else begin
                send_next_state = SEND_PARAM2;
            end
        end
        default: send_next_state = SEND_IDLE;
    endcase
end

//发送数据与使能控制
always @(*) begin
    case (send_state)
        SEND_IDLE: begin
            txd_en = 1'b0;
            txd_data = 8'd0;  //空闲时无数据
        end
        SEND_PARAM1: begin
            txd_en = 1'b1;    //使能发送
            txd_data = param1_reg;  //发送参数1
        end
        SEND_PARAM2: begin
            txd_en = 1'b1;    //使能发送
            txd_data = param2_reg;  //发送参数2
        end
        default: begin
            txd_en = 1'b0;
            txd_data = 8'd0;
        end
    endcase
end

//---------------------------------
//UART发送模块
uart_transfer	u_uart_transfer
(
	//gobal clock
	.clk			(clk_ref),
	.rst_n			(sys_rst_n),
	
	//uart interface
	.clken_16bps	(clken_16bps),	//clk_bps * 16
	.txd			(fpga_txd),  	//uart txd interface
           
	//user interface   
	.txd_en			(txd_en),		//发送使能
	.txd_data		(txd_data), 	//发送数据（参数1或参数2）
	.txd_flag		(txd_flag)  	//发送完成标志
);

endmodule