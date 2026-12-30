module window_reg_bank (
    input clk,
    input rst,
    input win_valid,
    input [3:0] win_idx,
    input [7:0] pix_in,
    output reg [7:0] p0,
    output reg [7:0] p1,
    output reg [7:0] p2,
    output reg [7:0] p3,
    output reg [7:0] p4,
    output reg [7:0] p5,
    output reg [7:0] p6,
    output reg [7:0] p7,
    output reg [7:0] p8
);
    always @(posedge clk) begin
        if (rst) begin
            p0 <= 8'd0;
            p1 <= 8'd0;
            p2 <= 8'd0;
            p3 <= 8'd0;
            p4 <= 8'd0;
            p5 <= 8'd0;
            p6 <= 8'd0;
            p7 <= 8'd0;
            p8 <= 8'd0;
        end else if (win_valid) begin
            case (win_idx)
                4'd0: p0 <= pix_in;
                4'd1: p1 <= pix_in;
                4'd2: p2 <= pix_in;
                4'd3: p3 <= pix_in;
                4'd4: p4 <= pix_in;
                4'd5: p5 <= pix_in;
                4'd6: p6 <= pix_in;
                4'd7: p7 <= pix_in;
                4'd8: p8 <= pix_in;
                default: begin
                    p0 <= p0;
                    p1 <= p1;
                    p2 <= p2;
                    p3 <= p3;
                    p4 <= p4;
                    p5 <= p5;
                    p6 <= p6;
                    p7 <= p7;
                    p8 <= p8;
                end
            endcase
        end
    end
endmodule
