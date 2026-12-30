module img_bram #(
    parameter AW = 12
) (
    input clk,
    input we,
    input [AW-1:0] addr,
    input [7:0] din,
    output reg [7:0] dout
);
    reg [7:0] mem [0:(1 << AW)-1];

    always @(posedge clk) begin
        if (we) mem[addr] <= din;
        dout <= mem[addr];
    end
endmodule
