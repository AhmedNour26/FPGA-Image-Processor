module window_addr_gen #(
    parameter RW = 6,
    parameter CW = 6,
    parameter AW = RW + CW
) (
    input clk,
    input rst,
    input win_step,
    input op_2d,
    input [RW-1:0] center_r,
    input [CW-1:0] center_c,
    output [AW-1:0] bram_addr,
    output reg [3:0] win_idx,
    output reg win_valid,
    output reg win_done
);
    reg [3:0] wcnt;
    reg [RW-1:0] row_addr;
    reg [CW-1:0] col_addr;

    always @(posedge clk) begin
        if (rst || !win_step) begin
            wcnt <= 4'd0;
        end else if (op_2d) begin
            if (wcnt == 4'd9)
                wcnt <= 4'd0;
            else
                wcnt <= wcnt + 1'b1;
        end else begin
            if (wcnt == 4'd1)
                wcnt <= 4'd0;
            else
                wcnt <= wcnt + 1'b1;
        end
    end

    always @(*) begin
        row_addr = center_r;
        col_addr = center_c;

        if (op_2d) begin
            case (wcnt)
                4'd0, 4'd1, 4'd2:
                    if (center_r != {RW{1'b0}}) row_addr = center_r - 1'b1;
                4'd6, 4'd7, 4'd8:
                    if (center_r != {RW{1'b1}}) row_addr = center_r + 1'b1;
                default: row_addr = center_r;
            endcase

            case (wcnt)
                4'd0, 4'd3, 4'd6:
                    if (center_c != {CW{1'b0}}) col_addr = center_c - 1'b1;
                4'd2, 4'd5, 4'd8:
                    if (center_c != {CW{1'b1}}) col_addr = center_c + 1'b1;
                default: col_addr = center_c;
            endcase
        end
    end

    always @(*) begin
        win_idx = 4'd0;
        win_valid = 1'b0;
        win_done = 1'b0;

        if (win_step) begin
            if (op_2d) begin
                if ((wcnt >= 4'd1) && (wcnt <= 4'd9)) begin
                    win_idx = wcnt - 1'b1;
                    win_valid = 1'b1;
                end
                if (wcnt == 4'd9) win_done = 1'b1;
            end else if (wcnt == 4'd1) begin
                win_idx = 4'd4;
                win_valid = 1'b1;
                win_done = 1'b1;
            end
        end
    end

    assign bram_addr = {row_addr, col_addr};
endmodule
