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

module gaussian
#(
  parameter DATA_WIDTH = 8
)
(
  input                      clk,    //pixel clk
  input                      reset_n,
  input     [DATA_WIDTH-1:0] data_in,
  input                      data_in_valid,
  input                      data_in_vs,
  input                      gaussian_en,
  input                      gaussian_sel,

  output    [DATA_WIDTH-1:0] data_out,
  output reg                 data_out_valid,
  output reg                 data_out_vs
);
//line data
wire [DATA_WIDTH-1:0] line0_data;
wire [DATA_WIDTH-1:0] line1_data;
wire [DATA_WIDTH-1:0] line2_data;
reg  [DATA_WIDTH+7:0] data_out_tmp;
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
  .shiftin       (data_in       ),
  .shiftin_valid (data_in_valid ),

  .shiftout      (              ),
  .taps0x        (line0_data    ),
  .taps1x        (line1_data    )
);

assign line2_data = data_in;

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
    else if(data_in_valid_dly1 && gaussian_sel == 1'b0)
        //data_out_tmp <= (row1_col1<<3) - row0_col1 - row1_col0 - row1_col2 - row2_col1 - row0_col0 - row0_col2 - row2_col0 - row2_col2 + row1_col1;
		data_out_tmp <= (row0_col0 + row0_col1 * 2 + row0_col2 + row1_col0 * 2 + row1_col1 * 4 + row1_col2 * 2 + row2_col0 + row2_col1 * 2 + row2_col2) >> 4;
		//data_out_tmp <= (row0_col0 + row0_col1 + row0_col2 + row1_col0 + row1_col2 + row2_col0 + row2_col1 + row2_col2) >> 3;
	else if(data_in_valid_dly1 && gaussian_sel == 1'b1)
		//data_out_tmp <= (row1_col1<<2) - row0_col1 - row1_col0 - row1_col2 - row2_col1 + row1_col1;
		data_out_tmp <= (row0_col0 + row0_col1 * 2 + row0_col2 + row1_col0 * 2 + row1_col1 * 4 + row1_col2 * 2 + row2_col0 + row2_col1 * 2 + row2_col2) >> 4;
		//data_out_tmp <= (row0_col0 + row0_col1 + row0_col2 + row1_col0 + row1_col2 + row2_col0 + row2_col1 + row2_col2) >> 3;
    end
	
    assign temp1 = ((data_out_tmp[11]) ? 11'd0 : data_out_tmp[10:0]);
    //----判断溢出------------------------------------
    assign data_out = gaussian_en ? ((temp1[8])?8'hff:temp1[7:0]) : data_in;
        
always @(posedge clk)
    begin
	if(gaussian_en == 1'b1)begin
        data_out_valid <= data_in_valid_dly1;
        data_out_vs <= data_in_vs_dly1;
	end
	else if(gaussian_en == 1'b0)begin
		data_out_valid <= data_in_valid;
        data_out_vs <= data_in_vs;
	end
    end

endmodule