module cycle_counter (
    input clk,
    input rst,
    input cyc_clr,
    input cyc_en,
    output reg [31:0] cycle_count
);
    always @(posedge clk) begin
        if (rst)
            cycle_count <= 32'd0;
        else if (cyc_clr)
            cycle_count <= 32'd0;
        else if (cyc_en)
            cycle_count <= cycle_count + 1'b1;
    end
endmodule
