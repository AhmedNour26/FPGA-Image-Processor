module auto_thresh_acc #(
    parameter IMG_N = 64,
    parameter SUM_W = $clog2(IMG_N * 255 + 1)
) (
    input wire clk,
    input wire rst,
    input wire acc_clr,
    input wire acc_en,
    input wire ld_auto_th,
    input wire [7:0] pix_in,
    output reg [7:0] auto_thresh
);

    reg [SUM_W-1:0] sum;
    wire [SUM_W-1:0] sum_with_pixel = sum + pix_in;
    localparam SHIFT = $clog2(IMG_N);

    always @(posedge clk) begin
        if (rst || acc_clr) begin
            sum <= {SUM_W{1'b0}};
            auto_thresh <= 8'd0;
        end else begin
            if (acc_en)
                sum <= sum_with_pixel;
            if (ld_auto_th)
                auto_thresh <= sum_with_pixel >> SHIFT;
        end
    end

endmodule
