/////////////////////////////////////////////////////////////////////////////////
// Company       : 姝︽眽鑺矾鎭掔鎶?鏈夐檺鍏徃
//                 http://xiaomeige.taobao.com
// Web           : http://www.corecourse.cn
// 
// Create Date   : 2019/05/01 00:00:00
// Module Name   : median_filter
// Description   : 涓?兼护娉㈡ā鍧?
// 
// Dependencies  : 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
/////////////////////////////////////////////////////////////////////////////////

module exam_highlight
#(
  parameter DATA_WIDTH = 8
)
(
  input                      clk,    //pixel clk
  input                      reset_n,
  input     [DATA_WIDTH-1:0] r_in,
  input     [DATA_WIDTH-1:0] g_in,
  input     [DATA_WIDTH-1:0] b_in,
  input                      data_in_valid,
  input                      data_in_vs,
  input     [DATA_WIDTH-1:0] thre,
  input                      en,

  output reg[DATA_WIDTH-1:0] r_out,
  output reg[DATA_WIDTH-1:0] g_out,
  output reg[DATA_WIDTH-1:0] b_out,
  //output wire                is_highlight,
  output reg                 data_out_valid,
  output reg                 data_out_vs
);

wire [15:0] data_in = (r_in*8'd77 + g_in*8'd150 + b_in*8'd29) >> 8;
wire is_highlight;

//line data
wire [DATA_WIDTH-1:0] line0_data;
wire [DATA_WIDTH-1:0] line1_data;
wire [DATA_WIDTH-1:0] line2_data;
reg  [DATA_WIDTH+3:0] data_out_tmp;
//matrix 3x3 data
reg [DATA_WIDTH-1:0] row0_col0;
reg [DATA_WIDTH-1:0] row0_col1;
reg [DATA_WIDTH-1:0] row0_col2;
reg [DATA_WIDTH-1:0] row1_col0;
reg [DATA_WIDTH-1:0] row1_col1;
reg [DATA_WIDTH-1:0] row1_col2;
reg [DATA_WIDTH-1:0] row2_col0;
reg [DATA_WIDTH-1:0] row2_col1;
reg [DATA_WIDTH-1:0] row2_col2;

//line data
wire [DATA_WIDTH-1:0] line0_data_r;
wire [DATA_WIDTH-1:0] line1_data_r;
wire [DATA_WIDTH-1:0] line2_data_r;
reg  [DATA_WIDTH+3:0] data_out_tmp_r;
//matrix 3x3 data
reg [DATA_WIDTH-1:0] row0_col0_r;
reg [DATA_WIDTH-1:0] row0_col1_r;
reg [DATA_WIDTH-1:0] row0_col2_r;
reg [DATA_WIDTH-1:0] row1_col0_r;
reg [DATA_WIDTH-1:0] row1_col1_r;
reg [DATA_WIDTH-1:0] row1_col2_r;
reg [DATA_WIDTH-1:0] row2_col0_r;
reg [DATA_WIDTH-1:0] row2_col1_r;
reg [DATA_WIDTH-1:0] row2_col2_r;

//line data
wire [DATA_WIDTH-1:0] line0_data_g;
wire [DATA_WIDTH-1:0] line1_data_g;
wire [DATA_WIDTH-1:0] line2_data_g;
reg  [DATA_WIDTH+3:0] data_out_tmp_g;
//matrix 3x3 data
reg [DATA_WIDTH-1:0] row0_col0_g;
reg [DATA_WIDTH-1:0] row0_col1_g;
reg [DATA_WIDTH-1:0] row0_col2_g;
reg [DATA_WIDTH-1:0] row1_col0_g;
reg [DATA_WIDTH-1:0] row1_col1_g;
reg [DATA_WIDTH-1:0] row1_col2_g;
reg [DATA_WIDTH-1:0] row2_col0_g;
reg [DATA_WIDTH-1:0] row2_col1_g;
reg [DATA_WIDTH-1:0] row2_col2_g;

//line data
wire [DATA_WIDTH-1:0] line0_data_b;
wire [DATA_WIDTH-1:0] line1_data_b;
wire [DATA_WIDTH-1:0] line2_data_b;
reg  [DATA_WIDTH+3:0] data_out_tmp_b;
//matrix 3x3 data
reg [DATA_WIDTH-1:0] row0_col0_b;
reg [DATA_WIDTH-1:0] row0_col1_b;
reg [DATA_WIDTH-1:0] row0_col2_b;
reg [DATA_WIDTH-1:0] row1_col0_b;
reg [DATA_WIDTH-1:0] row1_col1_b;
reg [DATA_WIDTH-1:0] row1_col2_b;
reg [DATA_WIDTH-1:0] row2_col0_b;
reg [DATA_WIDTH-1:0] row2_col1_b;
reg [DATA_WIDTH-1:0] row2_col2_b;

reg   data_in_valid_dly1;
reg   data_in_valid_dly2;
reg   data_in_valid_dly3;


wire [DATA_WIDTH-1:0] line0_max;
wire [DATA_WIDTH-1:0] line0_mid;
wire [DATA_WIDTH-1:0] line0_min;

wire [DATA_WIDTH-1:0] line1_max;
wire [DATA_WIDTH-1:0] line1_mid;
wire [DATA_WIDTH-1:0] line1_min;

wire [DATA_WIDTH-1:0] line2_max;
wire [DATA_WIDTH-1:0] line2_mid;
wire [DATA_WIDTH-1:0] line2_min;

wire [DATA_WIDTH-1:0] max_max;
wire [DATA_WIDTH-1:0] max_mid;
wire [DATA_WIDTH-1:0] max_min;

wire [DATA_WIDTH-1:0] mid_max;
wire [DATA_WIDTH-1:0] mid_mid;
wire [DATA_WIDTH-1:0] mid_min;

wire [DATA_WIDTH-1:0] min_max;
wire [DATA_WIDTH-1:0] min_mid;
wire [DATA_WIDTH-1:0] min_min;

wire [DATA_WIDTH-1:0] matrix_mid;
//

reg   data_in_vs_dly1;
reg   data_in_vs_dly2;
reg   data_in_vs_dly3;

wire [10:0] temp1;

//3xline data
shift_register_2taps
#(
  .DATA_WIDTH ( DATA_WIDTH )
)shift_register_2taps(
  .clk           (clk           ),
  .shiftin       (data_in[7:0]  ),
  .shiftin_valid (data_in_valid ),

  .shiftout      (              ),
  .taps0x        (line0_data    ),
  .taps1x        (line1_data    )
);

assign line2_data = data_in[7:0];

shift_register_2taps
#(
  .DATA_WIDTH ( DATA_WIDTH )
)shift_register_2taps_r(
  .clk           (clk           ),
  .shiftin       (r_in[7:0]     ),
  .shiftin_valid (data_in_valid ),

  .shiftout      (              ),
  .taps0x        (line0_data_r  ),
  .taps1x        (line1_data_r  )
);

assign line2_data_r = r_in[7:0];

shift_register_2taps
#(
  .DATA_WIDTH ( DATA_WIDTH )
)shift_register_2taps_g(
  .clk           (clk           ),
  .shiftin       (g_in[7:0]     ),
  .shiftin_valid (data_in_valid ),

  .shiftout      (              ),
  .taps0x        (line0_data_g  ),
  .taps1x        (line1_data_g  )
);

assign line2_data_g = g_in[7:0];

shift_register_2taps
#(
  .DATA_WIDTH ( DATA_WIDTH )
)shift_register_2taps_b(
  .clk           (clk           ),
  .shiftin       (b_in[7:0]     ),
  .shiftin_valid (data_in_valid ),

  .shiftout      (              ),
  .taps0x        (line0_data_b  ),
  .taps1x        (line1_data_b  )
);

assign line2_data_b = b_in[7:0];

//----------------------------------------------------
// matrix 3x3 data
// row0_col0   row0_col1   row0_col2
// row1_col0   row1_col1   row1_col2
// row2_col0   row2_col1   row2_col2
//----------------------------------------------------
always @(posedge clk or negedge reset_n) begin
  if(!reset_n) begin
    row0_col0 <= 'd0;
    row0_col1 <= 'd0;
    row0_col2 <= 'd0;

    row1_col0 <= 'd0;
    row1_col1 <= 'd0;
    row1_col2 <= 'd0;

    row2_col0 <= 'd0;
    row2_col1 <= 'd0;
    row2_col2 <= 'd0;
  end
  else if(data_in_vs)
    if(data_in_valid) begin
      row0_col2 <= line0_data;
      row0_col1 <= row0_col2;
      row0_col0 <= row0_col1;

      row1_col2 <= line1_data;
      row1_col1 <= row1_col2;
      row1_col0 <= row1_col1;

      row2_col2 <= line2_data;
      row2_col1 <= row2_col2;
      row2_col0 <= row2_col1;
    end
    else begin
      row0_col2 <= row0_col2;
      row0_col1 <= row0_col1;
      row0_col0 <= row0_col0;

      row1_col2 <= row1_col2;
      row1_col1 <= row1_col1;
      row1_col0 <= row1_col0;

      row2_col2 <= row2_col2;
      row2_col1 <= row2_col1;
      row2_col0 <= row2_col0;
    end
  else begin
    row0_col0 <= 'd0;
    row0_col1 <= 'd0;
    row0_col2 <= 'd0;

    row1_col0 <= 'd0;
    row1_col1 <= 'd0;
    row1_col2 <= 'd0;

    row2_col0 <= 'd0;
    row2_col1 <= 'd0;
    row2_col2 <= 'd0;
  end
end

//----------------------------------------------------
// matrix 3x3 data
// row0_col0   row0_col1   row0_col2
// row1_col0   row1_col1   row1_col2
// row2_col0   row2_col1   row2_col2
//----------------------------------------------------
always @(posedge clk or negedge reset_n) begin
  if(!reset_n) begin
    row0_col0_r <= 'd0;
    row0_col1_r <= 'd0;
    row0_col2_r <= 'd0;

    row1_col0_r <= 'd0;
    row1_col1_r <= 'd0;
    row1_col2_r <= 'd0;

    row2_col0_r <= 'd0;
    row2_col1_r <= 'd0;
    row2_col2_r <= 'd0;
  end
  else if(data_in_vs)
    if(data_in_valid) begin
      row0_col2_r <= line0_data_r;
      row0_col1_r <= row0_col2_r;
      row0_col0_r <= row0_col1_r;

      row1_col2_r <= line1_data_r;
      row1_col1_r <= row1_col2_r;
      row1_col0_r <= row1_col1_r;

      row2_col2_r <= line2_data_r;
      row2_col1_r <= row2_col2_r;
      row2_col0_r <= row2_col1_r;
    end
    else begin
      row0_col2_r <= row0_col2_r;
      row0_col1_r <= row0_col1_r;
      row0_col0_r <= row0_col0_r;

      row1_col2_r <= row1_col2_r;
      row1_col1_r <= row1_col1_r;
      row1_col0_r <= row1_col0_r;

      row2_col2_r <= row2_col2_r;
      row2_col1_r <= row2_col1_r;
      row2_col0_r <= row2_col0_r;
    end
  else begin
    row0_col0_r <= 'd0;
    row0_col1_r <= 'd0;
    row0_col2_r <= 'd0;

    row1_col0_r <= 'd0;
    row1_col1_r <= 'd0;
    row1_col2_r <= 'd0;

    row2_col0_r <= 'd0;
    row2_col1_r <= 'd0;
    row2_col2_r <= 'd0;
  end
end

//----------------------------------------------------
// matrix 3x3 data
// row0_col0   row0_col1   row0_col2
// row1_col0   row1_col1   row1_col2
// row2_col0   row2_col1   row2_col2
//----------------------------------------------------
always @(posedge clk or negedge reset_n) begin
  if(!reset_n) begin
    row0_col0_g <= 'd0;
    row0_col1_g <= 'd0;
    row0_col2_g <= 'd0;

    row1_col0_g <= 'd0;
    row1_col1_g <= 'd0;
    row1_col2_g <= 'd0;

    row2_col0_g <= 'd0;
    row2_col1_g <= 'd0;
    row2_col2_g <= 'd0;
  end
  else if(data_in_vs)
    if(data_in_valid) begin
      row0_col2_g <= line0_data_g;
      row0_col1_g <= row0_col2_g;
      row0_col0_g <= row0_col1_g;

      row1_col2_g <= line1_data_g;
      row1_col1_g <= row1_col2_g;
      row1_col0_g <= row1_col1_g;

      row2_col2_g <= line2_data_g;
      row2_col1_g <= row2_col2_g;
      row2_col0_g <= row2_col1_g;
    end
    else begin
      row0_col2_g <= row0_col2_g;
      row0_col1_g <= row0_col1_g;
      row0_col0_g <= row0_col0_g;

      row1_col2_g <= row1_col2_g;
      row1_col1_g <= row1_col1_g;
      row1_col0_g <= row1_col0_g;

      row2_col2_g <= row2_col2_g;
      row2_col1_g <= row2_col1_g;
      row2_col0_g <= row2_col0_g;
    end
  else begin
    row0_col0_g <= 'd0;
    row0_col1_g <= 'd0;
    row0_col2_g <= 'd0;

    row1_col0_g <= 'd0;
    row1_col1_g <= 'd0;
    row1_col2_g <= 'd0;

    row2_col0_g <= 'd0;
    row2_col1_g <= 'd0;
    row2_col2_g <= 'd0;
  end
end

//----------------------------------------------------
// matrix 3x3 data
// row0_col0   row0_col1   row0_col2
// row1_col0   row1_col1   row1_col2
// row2_col0   row2_col1   row2_col2
//----------------------------------------------------
always @(posedge clk or negedge reset_n) begin
  if(!reset_n) begin
    row0_col0_b <= 'd0;
    row0_col1_b <= 'd0;
    row0_col2_b <= 'd0;

    row1_col0_b <= 'd0;
    row1_col1_b <= 'd0;
    row1_col2_b <= 'd0;

    row2_col0_b <= 'd0;
    row2_col1_b <= 'd0;
    row2_col2_b <= 'd0;
  end
  else if(data_in_vs)
    if(data_in_valid) begin
      row0_col2_b <= line0_data_b;
      row0_col1_b <= row0_col2_b;
      row0_col0_b <= row0_col1_b;

      row1_col2_b <= line1_data_b;
      row1_col1_b <= row1_col2_b;
      row1_col0_b <= row1_col1_b;

      row2_col2_b <= line2_data_b;
      row2_col1_b <= row2_col2_b;
      row2_col0_b <= row2_col1_b;
    end
    else begin
      row0_col2_b <= row0_col2_b;
      row0_col1_b <= row0_col1_b;
      row0_col0_b <= row0_col0_b;

      row1_col2_b <= row1_col2_b;
      row1_col1_b <= row1_col1_b;
      row1_col0_b <= row1_col0_b;

      row2_col2_b <= row2_col2_b;
      row2_col1_b <= row2_col1_b;
      row2_col0_b <= row2_col0_b;
    end
  else begin
    row0_col0_b <= 'd0;
    row0_col1_b <= 'd0;
    row0_col2_b <= 'd0;

    row1_col0_b <= 'd0;
    row1_col1_b <= 'd0;
    row1_col2_b <= 'd0;

    row2_col0_b <= 'd0;
    row2_col1_b <= 'd0;
    row2_col2_b <= 'd0;
  end
end

always @(posedge clk)
begin
  data_in_valid_dly1 <= data_in_valid;
  data_in_valid_dly2 <= data_in_valid_dly1;
  data_in_valid_dly3 <= data_in_valid_dly2;

  data_in_vs_dly1    <= data_in_vs;
  data_in_vs_dly2    <= data_in_vs_dly1;
  data_in_vs_dly3    <= data_in_vs_dly2;
end

always @(posedge clk or negedge reset_n) begin
    if(!reset_n)
        data_out_tmp <= 'd0;
    else if(data_in_valid_dly1)
        data_out_tmp <= (row0_col0 * 1 + row0_col1 * 2 + row0_col2 * 1 + row1_col0 * 2 + row1_col1 * 4 + row1_col2 * 2 + row2_col0 * 1 + row2_col1 * 2 + row2_col2 * 1) >> 4;
    end
	
    //assign temp1 = ((data_out_tmp[11]) ? 11'd0 : data_out_tmp[10:0]);
    //----判断溢出------------------------------------
    assign is_highlight = (data_out_tmp >= thre && en == 1'b1) ? 1'b1 : 1'b0;
        
always @(posedge clk)
    begin
        data_out_valid <= data_in_valid_dly1;
        data_out_vs <= data_in_vs_dly1;
		if(is_highlight == 1'b1)begin
			r_out <= (row0_col0_r + row0_col1_r * 3 + row0_col2_r + row1_col0_r * 3 + row1_col2_r * 3 + row2_col0_r + row2_col1_r * 3 + row2_col2_r)>>4;
			g_out <= (row0_col0_g + row0_col1_g * 3 + row0_col2_g + row1_col0_g * 3 + row1_col2_g * 3 + row2_col0_g + row2_col1_g * 3 + row2_col2_g)>>4;
			b_out <= (row0_col0_b + row0_col1_b * 3 + row0_col2_b + row1_col0_b * 3 + row1_col2_b * 3 + row2_col0_b + row2_col1_b * 3 + row2_col2_b)>>4;
		end
		else if(is_highlight == 1'b0)begin
			r_out <= r_in;
			g_out <= g_in;
			b_out <= b_in;
		end
    end

endmodule