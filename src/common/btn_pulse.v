module btn_pulse #(
    parameter STABLE = 2_000_000
) (
    input clk,
    input rst,
    input btn,
    output pulse
);
    localparam W = (STABLE < 2) ? 1 : $clog2(STABLE);
    reg sync_a;
    reg sync_b;
    reg [W-1:0] count;
    reg button_state;
    reg button_prev;

    always @(posedge clk) begin
        sync_a <= btn;
        sync_b <= sync_a;
    end

    always @(posedge clk) begin
        if (rst) begin
            count <= {W{1'b0}};
            button_state <= 1'b0;
            button_prev <= 1'b0;
        end else begin
            button_prev <= button_state;
            if (sync_b == button_state) begin
                count <= {W{1'b0}};
            end else if (count == STABLE - 1) begin
                button_state <= sync_b;
                count <= {W{1'b0}};
            end else begin
                count <= count + 1'b1;
            end
        end
    end

    assign pulse = button_state & ~button_prev;
endmodule
