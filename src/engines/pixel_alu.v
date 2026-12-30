module pixel_alu (
    input clk,
    input en,
    input [7:0] pix_in,
    input [7:0] op_mode,
    input [7:0] param,
    input [7:0] auto_th,
    input [7:0] lfsr_byte,
    output reg [7:0] pix_out
);
    reg [7:0] stage1;
    reg [7:0] stage2;

    function [7:0] alu_result;
        input [7:0] pixel;
        input [7:0] operation;
        input [7:0] parameter_value;
        input [7:0] threshold_value;
        input [7:0] key;
        reg signed [9:0] offset;
        reg signed [9:0] total;
        begin
            case (operation)
                8'h01: alu_result = 8'hFF - pixel;
                8'h02: begin
                    offset = {{2{parameter_value[7]}}, parameter_value};
                    total = $signed({2'b00, pixel}) + offset;
                    if (total < 0)
                        alu_result = 8'h00;
                    else if (total > 255)
                        alu_result = 8'hFF;
                    else
                        alu_result = total[7:0];
                end
                8'h03: alu_result = (pixel >= parameter_value) ? 8'hFF : 8'h00;
                8'h04: alu_result = (pixel >= threshold_value) ? 8'hFF : 8'h00;
                8'h07: alu_result = pixel ^ key;
                default: alu_result = pixel;
            endcase
        end
    endfunction

    always @(posedge clk) begin
        if (en) begin
            stage1 <= alu_result(pix_in, op_mode, param, auto_th, lfsr_byte);
            stage2 <= stage1;
            pix_out <= stage2;
        end
    end
endmodule
