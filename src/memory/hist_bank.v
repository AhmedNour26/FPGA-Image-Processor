module hist_bank #(
    parameter BIN_W = 13
) (
    input clk,
    input rst,
    input hist_clr,
    input hist_we,
    input [7:0] pix_in,
    input [3:0] rd_idx,
    output [BIN_W-1:0] rd_data
);
    reg [BIN_W-1:0] hist [0:15];
    integer index;

    always @(posedge clk) begin
        if (rst) begin
            for (index = 0; index < 16; index = index + 1)
                hist[index] <= {BIN_W{1'b0}};
        end else if (hist_clr) begin
            for (index = 0; index < 16; index = index + 1)
                hist[index] <= {BIN_W{1'b0}};
        end else if (hist_we) begin
            hist[pix_in[7:4]] <= hist[pix_in[7:4]] + 1'b1;
        end
    end

    assign rd_data = hist[rd_idx];
endmodule
