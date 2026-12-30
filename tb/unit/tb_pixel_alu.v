`timescale 1ns/1ps

module tb_pixel_alu;
    reg clk = 1'b0;
    reg en = 1'b0;
    reg [7:0] pix_in = 8'h00;
    reg [7:0] op_mode = 8'h00;
    reg [7:0] param = 8'h00;
    reg [7:0] auto_th = 8'h00;
    reg [7:0] lfsr_byte = 8'h00;
    wire [7:0] pix_out;
    reg [7:0] held_value;

    always #5 clk = ~clk;

    pixel_alu dut (
        .clk(clk),
        .en(en),
        .pix_in(pix_in),
        .op_mode(op_mode),
        .param(param),
        .auto_th(auto_th),
        .lfsr_byte(lfsr_byte),
        .pix_out(pix_out)
    );

    task check_case;
        input [7:0] command;
        input [7:0] pixel;
        input [7:0] parameter_value;
        input [7:0] threshold_value;
        input [7:0] key;
        input [7:0] expected;
        integer cycle;
        begin
            @(negedge clk);
            op_mode = command;
            pix_in = pixel;
            param = parameter_value;
            auto_th = threshold_value;
            lfsr_byte = key;
            en = 1'b1;
            for (cycle = 0; cycle < 3; cycle = cycle + 1) begin
                @(posedge clk);
                #1;
            end
            if (pix_out !== expected)
                $fatal(1, "opcode %h pixel %h gave %h instead of %h", command, pixel, pix_out, expected);
        end
    endtask

    initial begin
        @(negedge clk);
        op_mode = 8'h01;
        pix_in = 8'h00;
        en = 1'b1;
        repeat (2) begin
            @(posedge clk);
            #1;
            if (pix_out === 8'hFF) $fatal(1, "pixel output arrived before three enabled clocks");
        end
        @(posedge clk);
        #1;
        if (pix_out !== 8'hFF) $fatal(1, "pixel output did not arrive on the third enabled clock");

        check_case(8'h01, 8'hFF, 8'h00, 8'h00, 8'h00, 8'h00);
        check_case(8'h02, 8'd100, 8'h32, 8'h00, 8'h00, 8'd150);
        check_case(8'h02, 8'd230, 8'h32, 8'h00, 8'h00, 8'hFF);
        check_case(8'h02, 8'd30, 8'h9C, 8'h00, 8'h00, 8'h00);
        check_case(8'h02, 8'hFF, 8'h80, 8'h00, 8'h00, 8'd127);
        check_case(8'h03, 8'd128, 8'h80, 8'h00, 8'h00, 8'hFF);
        check_case(8'h03, 8'd127, 8'h80, 8'h00, 8'h00, 8'h00);
        check_case(8'h04, 8'd50, 8'h00, 8'd50, 8'h00, 8'hFF);
        check_case(8'h07, 8'hAA, 8'h00, 8'h00, 8'hC3, 8'h69);
        check_case(8'h08, 8'h4B, 8'h00, 8'h00, 8'h00, 8'h4B);
        check_case(8'h55, 8'h96, 8'h00, 8'h00, 8'h00, 8'h96);

        @(negedge clk);
        op_mode = 8'h02;
        pix_in = 8'd100;
        param = 8'h32;
        en = 1'b1;
        @(posedge clk);
        #1;
        held_value = pix_out;
        en = 1'b0;
        repeat (2) begin
            @(posedge clk);
            #1;
            if (pix_out !== held_value) $fatal(1, "pipeline advanced while disabled");
        end
        en = 1'b1;
        @(posedge clk);
        #1;
        if (pix_out !== held_value) $fatal(1, "pipeline output changed one enabled clock too early");
        @(posedge clk);
        #1;
        if (pix_out !== 8'd150) $fatal(1, "pipeline did not resume after enable stall");

        $display("PASS: tb_pixel_alu");
        $finish;
    end
endmodule
