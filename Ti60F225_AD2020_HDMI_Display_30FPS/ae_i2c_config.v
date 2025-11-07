`timescale 1ns/1ns

module  ae_i2c_config  //30Hz
(
    input       [8:0]   LUT_INDEX,
    output  reg [23:0]  LUT_DATA,
    output      [8:0]   LUT_SIZE
);
assign  LUT_SIZE = 2;

//-----------------------------------------------------------------
/////////////////////   Config Data LUT   //////////////////////////    
always@(*)
begin
    case(LUT_INDEX)
0	:	LUT_DATA =		{16'h3049, 8'h00};
1	:	LUT_DATA =		{16'h3048, 8'h10};


		default:LUT_DATA    =   {16'h0000, 8'h00};
    endcase
end

endmodule