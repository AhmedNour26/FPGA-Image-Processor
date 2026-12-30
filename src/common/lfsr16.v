module lfsr16 #(
    parameter [15:0] SEED = 16'hACE1
) (
    input wire clk,
    input wire rst,
    input wire en,
    output reg [15:0] q
);

    wire feedback = q[15] ^ q[13] ^ q[12] ^ q[10];

    always @(posedge clk) begin
        if (rst)
            q <= SEED;
        else if (en)
            q <= {q[14:0], feedback};
    end

endmodule
