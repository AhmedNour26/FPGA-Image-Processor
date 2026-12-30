module rst_sync (
    input clk,
    input cpu_resetn,
    output reg rst
);
    reg rst_meta;

    always @(posedge clk) begin
        rst_meta <= ~cpu_resetn;
        rst <= rst_meta;
    end
endmodule
