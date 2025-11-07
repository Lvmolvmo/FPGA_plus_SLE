module lfsr16(
  input  wire       clk,
  input  wire       rst_n,
  input  wire       en,            // 在像素有效时拉高即可
  input  wire       reseed,        // 置1时用seed重置随机数
  input  wire [15:0] seed,
  output reg  [15:0] rnd=16'hACE1
);
  wire fb = rnd[15] ^ rnd[13] ^ rnd[12] ^ rnd[10];
  always @(posedge clk or negedge rst_n) begin
    if(!rst_n)        rnd <= 16'hACE1;
    else if(reseed)   rnd <= (seed == 16'd0) ? 16'h1 : seed;
    else if(en)       rnd <= (rnd == 16'd0) ? 16'hACE1 : {rnd[14:0], fb};
  end
endmodule