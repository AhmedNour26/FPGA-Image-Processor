module sobel_unit (
    input clk,
    input en,
    input [7:0] p0,
    input [7:0] p1,
    input [7:0] p2,
    input [7:0] p3,
    input [7:0] p4,
    input [7:0] p5,
    input [7:0] p6,
    input [7:0] p7,
    input [7:0] p8,
    output reg [7:0] sobel_mag
);
    reg [9:0] sxp;
    reg [9:0] sxn;
    reg [9:0] syp;
    reg [9:0] syn;
    reg [9:0] ax;
    reg [9:0] ay;

    wire [9:0] next_sxp = {2'b00, p2} + ({2'b00, p5} << 1) + {2'b00, p8};
    wire [9:0] next_sxn = {2'b00, p0} + ({2'b00, p3} << 1) + {2'b00, p6};
    wire [9:0] next_syp = {2'b00, p6} + ({2'b00, p7} << 1) + {2'b00, p8};
    wire [9:0] next_syn = {2'b00, p0} + ({2'b00, p1} << 1) + {2'b00, p2};

    wire signed [10:0] diff_x = $signed({1'b0, sxp}) - $signed({1'b0, sxn});
    wire signed [10:0] diff_y = $signed({1'b0, syp}) - $signed({1'b0, syn});
    wire [9:0] abs_x = diff_x[10] ? -diff_x : diff_x[9:0];
    wire [9:0] abs_y = diff_y[10] ? -diff_y : diff_y[9:0];
    wire [10:0] magnitude_sum = {1'b0, ax} + {1'b0, ay};

    always @(posedge clk) begin
        if (en) begin
            sxp <= next_sxp;
            sxn <= next_sxn;
            syp <= next_syp;
            syn <= next_syn;
            ax <= abs_x;
            ay <= abs_y;
            if (magnitude_sum > 11'd255)
                sobel_mag <= 8'hFF;
            else
                sobel_mag <= magnitude_sum[7:0];
        end
    end
endmodule
