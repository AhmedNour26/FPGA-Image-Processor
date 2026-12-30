module tick_gen #(
    parameter DIV = 109
) (
    input clk,
    input rst,
    output reg tick
);
    localparam W = (DIV < 2) ? 1 : $clog2(DIV);
    reg [W-1:0] cnt;

    always @(posedge clk) begin
        if (rst) begin
            cnt <= {W{1'b0}};
            tick <= 1'b0;
        end else if (cnt == DIV - 1) begin
            cnt <= {W{1'b0}};
            tick <= 1'b1;
        end else begin
            cnt <= cnt + 1'b1;
            tick <= 1'b0;
        end
    end
endmodule
