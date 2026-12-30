module uart_baud_gen #(
    parameter CLK_HZ = 200_000_000,
    parameter BAUD = 115_200 
) (
    input clk,
    input rst,
    output tick_16x,
    output reg tick_1x
);
    localparam DIV = (CLK_HZ + (BAUD * 8)) / (BAUD * 16);
    reg [3:0] div16_count;

    tick_gen #(.DIV(DIV)) tick16_gen (
        .clk(clk),
        .rst(rst),
        .tick(tick_16x)
    );

    always @(posedge clk) begin
        if (rst) begin
            div16_count <= 4'd0;
            tick_1x <= 1'b0;
        end else if (tick_16x) begin
            if (div16_count == 4'd15) begin
                div16_count <= 4'd0;
                tick_1x <= 1'b1;
            end else begin
                div16_count <= div16_count + 1'b1;
                tick_1x <= 1'b0;
            end
        end else begin
            tick_1x <= 1'b0;
        end
    end
endmodule
