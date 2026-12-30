module sw_sync #(
    parameter W = 8
) (
    input clk,
    input rst,
    input [W-1:0] sw_in,
    output reg [W-1:0] sw_sync
);
    reg [W-1:0] sw_meta;

    always @(posedge clk) begin
        if (rst) begin
            sw_meta <= {W{1'b0}};
            sw_sync <= {W{1'b0}};
        end else begin
            sw_meta <= sw_in;
            sw_sync <= sw_meta;
        end
    end
endmodule
