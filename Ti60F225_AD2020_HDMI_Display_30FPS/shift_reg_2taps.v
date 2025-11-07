module shift_register_2taps
#(
parameter DATA_WIDTH = 8
) (
input clk,
input [DATA_WIDTH-1:0] shiftin,
input shiftin_valid,
output [DATA_WIDTH-1:0] shiftout,
output [DATA_WIDTH-1:0] taps1x,
output [DATA_WIDTH-1:0] taps0x
);
assign shiftout = taps0x;
Line_Shift_RAM_8Bit_u shift_reg_ram_inst1 (
.din (shiftin ),// input wire [7 : 0] D
.clk (clk ),// input wire CLK
.clken (shiftin_valid ),// input wire CE
.dout (taps1x ), // output wire [7 : 0] Q
.rst_n(1'b1)
);
Line_Shift_RAM_8Bit_u shift_reg_ram_inst2 (
.din (taps1x ),// input wire [7 : 0] D
.clk(clk ),// input wire CLK
.clken (shiftin_valid ),// input wire CE
.dout (taps0x ), // output wire [7 : 0] Q
.rst_n(1'b1)
);
endmodule