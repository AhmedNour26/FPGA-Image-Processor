`timescale 1ns/1ps

module tb_2d_engine;
    reg clk = 1'b0;
    reg en = 1'b0;
    reg [7:0] p0 = 8'd0;
    reg [7:0] p1 = 8'd0;
    reg [7:0] p2 = 8'd0;
    reg [7:0] p3 = 8'd0;
    reg [7:0] p4 = 8'd0;
    reg [7:0] p5 = 8'd0;
    reg [7:0] p6 = 8'd0;
    reg [7:0] p7 = 8'd0;
    reg [7:0] p8 = 8'd0;
    wire [7:0] sobel_mag;
    wire [7:0] blur_out;
    reg [7:0] held_value;
    reg [7:0] held_blur;

    always #5 clk = ~clk;

    sobel_unit dut (
        .clk(clk),
        .en(en),
        .p0(p0),
        .p1(p1),
        .p2(p2),
        .p3(p3),
        .p4(p4),
        .p5(p5),
        .p6(p6),
        .p7(p7),
        .p8(p8),
        .sobel_mag(sobel_mag)
    );

    box_blur_unit blur_dut (
        .clk(clk),
        .en(en),
        .p0(p0),
        .p1(p1),
        .p2(p2),
        .p3(p3),
        .p4(p4),
        .p5(p5),
        .p6(p6),
        .p7(p7),
        .p8(p8),
        .blur_out(blur_out)
    );

    task run_window;
        input [7:0] a0;
        input [7:0] a1;
        input [7:0] a2;
        input [7:0] a3;
        input [7:0] a4;
        input [7:0] a5;
        input [7:0] a6;
        input [7:0] a7;
        input [7:0] a8;
        input [7:0] expected_sobel;
        input [7:0] expected_blur;
        integer cycle;
        begin
            @(negedge clk);
            p0 = a0;
            p1 = a1;
            p2 = a2;
            p3 = a3;
            p4 = a4;
            p5 = a5;
            p6 = a6;
            p7 = a7;
            p8 = a8;
            en = 1'b1;
            for (cycle = 0; cycle < 3; cycle = cycle + 1) begin
                @(posedge clk);
                #1;
            end
            if (sobel_mag !== expected_sobel)
                $fatal(1, "Sobel result was %h instead of %h", sobel_mag, expected_sobel);
            if (blur_out !== expected_blur)
                $fatal(1, "blur result was %h instead of %h", blur_out, expected_blur);
        end
    endtask

    initial begin
        @(negedge clk);
        p0 = 8'd1;
        p1 = 8'd1;
        p2 = 8'd2;
        p3 = 8'd2;
        p4 = 8'd99;
        p5 = 8'd4;
        p6 = 8'd4;
        p7 = 8'd8;
        p8 = 8'd16;
        en = 1'b1;
        repeat (2) begin
            @(posedge clk);
            #1;
            if (sobel_mag === 8'd48) $fatal(1, "Sobel result arrived before three enabled clocks");
            if (blur_out === 8'd4) $fatal(1, "blur result arrived before three enabled clocks");
        end
        @(posedge clk);
        #1;
        if (sobel_mag !== 8'd48) $fatal(1, "Sobel result did not arrive on the third enabled clock");
        if (blur_out !== 8'd4) $fatal(1, "blur result did not arrive on the third enabled clock");

        run_window(8'd77, 8'd77, 8'd77, 8'd77, 8'd77, 8'd77, 8'd77, 8'd77, 8'd77, 8'd0, 8'd77);
        run_window(8'd0, 8'd0, 8'hFF, 8'd0, 8'd0, 8'hFF, 8'd0, 8'd0, 8'hFF, 8'hFF, 8'd95);
        run_window(8'd0, 8'd0, 8'd0, 8'd0, 8'd0, 8'd0, 8'hFF, 8'hFF, 8'hFF, 8'hFF, 8'd95);
        run_window(8'd2, 8'd1, 8'd1, 8'd4, 8'd99, 8'd2, 8'd16, 8'd8, 8'd4, 8'd48, 8'd4);

        @(negedge clk);
        p0 = 8'd77;
        p1 = 8'd77;
        p2 = 8'd77;
        p3 = 8'd77;
        p4 = 8'd77;
        p5 = 8'd77;
        p6 = 8'd77;
        p7 = 8'd77;
        p8 = 8'd77;
        en = 1'b1;
        @(posedge clk);
        #1;
        held_value = sobel_mag;
        held_blur = blur_out;
        en = 1'b0;
        repeat (2) begin
            @(posedge clk);
            #1;
            if (sobel_mag !== held_value) $fatal(1, "Sobel pipeline advanced while disabled");
            if (blur_out !== held_blur) $fatal(1, "blur pipeline advanced while disabled");
        end
        en = 1'b1;
        @(posedge clk);
        #1;
        if (sobel_mag !== held_value) $fatal(1, "Sobel output changed too early after enable resumed");
        if (blur_out !== held_blur) $fatal(1, "blur output changed too early after enable resumed");
        @(posedge clk);
        #1;
        if (sobel_mag !== 8'd0) $fatal(1, "Sobel pipeline did not resume after enable stall");
        if (blur_out !== 8'd77) $fatal(1, "blur pipeline did not resume after enable stall");

        $display("PASS: tb_2d_engine");
        $finish;
    end
endmodule
