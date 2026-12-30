module led_display_mux (
    input wire clk,
    input wire rst,
    input wire page_prev,
    input wire page_next,
    input wire [3:0] led_state,
    input wire [3:0] cmd,
    input wire busy,
    input wire err_frame,
    input wire err_to,
    input wire err_cmd,
    input wire sw7,
    input wire img_valid,
    input wire [31:0] cycle_count,
    output reg [7:0] led
);
    reg [2:0] page;
    wire err_any = err_frame | err_to | err_cmd;

    always @(posedge clk) begin
        if (rst)
            page <= 3'd0;
        else if (page_prev && !page_next)
            page <= (page == 3'd0) ? 3'd5 : page - 1'b1;
        else if (page_next && !page_prev)
            page <= (page == 3'd5) ? 3'd0 : page + 1'b1;
    end

    always @* begin
        case (page)
            3'd0: led = {busy, err_any, sw7, img_valid, led_state};
            3'd1: led = {err_frame, err_to, err_cmd, 1'b0, cmd};
            3'd2: led = cycle_count[31:24];
            3'd3: led = cycle_count[23:16];
            3'd4: led = cycle_count[15:8];
            3'd5: led = cycle_count[7:0];
            default: led = 8'd0;
        endcase
    end
endmodule
