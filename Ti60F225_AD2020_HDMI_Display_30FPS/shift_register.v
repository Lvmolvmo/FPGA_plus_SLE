`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/09/26 17:44:34
// Design Name: 
// Module Name: shift_register
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module shift_register(
    input  wire clk, rstn,
    input  wire s_tvalid,
    input  wire s_tuser, 
    input  wire [7:0] data,
    output wire [7:0] original_data,
    output wire [7:0] shifted_data1,
    output wire [7:0] shifted_data2,
    output reg m_tvalid,m_tuser,
    output reg [10:0] x
    );
    
reg     s_tvalid_r;
always@(posedge clk or negedge rstn)
begin
    if(!rstn)
        s_tvalid_r <= 0;
    else
        s_tvalid_r <= s_tvalid;
end
wire    s_tvalid_r_end   =   (s_tvalid_r & ~s_tvalid) ? 1'b1 : 1'b0;   //EOL

reg [7:0] line0[0:1279], line1[0:1279],line2[0:1279];
always @(posedge clk or negedge rstn) begin
    if(!rstn) x<=0;
    else if(s_tvalid) begin
        line0[x] <= line1[x];
        line1[x] <= line2[x];
        line2[x] <= data;
        x<=x+1'b1;
    end
    else if(s_tvalid_r_end)
        x <= 11'd0;
end

always @(posedge clk or negedge rstn) begin
    if(!rstn) begin m_tvalid<=1'b0;m_tuser<=1'b0;end
    else begin m_tvalid<=s_tvalid;m_tuser<=s_tuser;end
end

assign original_data=line2[x-1];
assign shifted_data1=line1[x-1];
assign shifted_data2=line0[x-1];



endmodule
