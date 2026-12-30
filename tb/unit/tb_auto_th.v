`timescale 1ns/1ps
module tb_auto_th;
    reg clk = 0;
    always #5 clk = ~clk;
    reg rst = 1;
    reg acc_clr = 0;
    reg acc_en = 0;
    reg ld_auto_th = 0;
    reg [7:0] pix_in = 0;
    wire [7:0] auto_thresh;
    integer i;

    auto_thresh_acc #(.IMG_N(8)) dut (
        .clk(clk), .rst(rst), .acc_clr(acc_clr), .acc_en(acc_en),
        .ld_auto_th(ld_auto_th), .pix_in(pix_in), .auto_thresh(auto_thresh)
    );

    task step;
        begin @(posedge clk); #1; end
    endtask

    task clear_frame;
        begin
            @(negedge clk);
            acc_clr = 1;
            acc_en = 0;
            ld_auto_th = 0;
            step;
            if (auto_thresh !== 0) $fatal(1, "frame clear did not clear threshold");
            @(negedge clk);
            acc_clr = 0;
        end
    endtask

    initial begin
        step;
        if (auto_thresh !== 0) $fatal(1, "reset threshold was nonzero");
        @(negedge clk); rst = 0;

        // First seven pixels enter the accumulator. The load cycle includes
        // the current (eighth) pixel even without acc_en, matching the datapath.
        for (i = 0; i < 7; i = i + 1) begin
            @(negedge clk); pix_in = i; acc_en = 1;
            step;
        end
        @(negedge clk); acc_en = 0; pix_in = 255;
        repeat (3) step; // disabled input must not change the running sum
        @(negedge clk); pix_in = 7; ld_auto_th = 1;
        step;
        if (auto_thresh !== 3) $fatal(1, "mean must floor 28 / 8 to 3");
        @(negedge clk); ld_auto_th = 0; pix_in = 0;
        repeat (2) step;
        if (auto_thresh !== 3) $fatal(1, "threshold did not hold without load");

        // A second frame checks sum clearing and maximum pixel range.
        clear_frame;
        for (i = 0; i < 7; i = i + 1) begin
            @(negedge clk); pix_in = 255; acc_en = 1;
            step;
        end
        @(negedge clk); acc_en = 0; ld_auto_th = 1;
        step;
        if (auto_thresh !== 255) $fatal(1, "all-white mean overflowed");

        // Clear has priority over simultaneous accumulation and threshold load.
        @(negedge clk); acc_clr = 1; acc_en = 1;
        step;
        if (auto_thresh !== 0) $fatal(1, "clear priority was incorrect");
        @(negedge clk); acc_clr = 0; acc_en = 0; pix_in = 0;
        step;
        if (auto_thresh !== 0) $fatal(1, "sum was not cleared");
        @(negedge clk); rst = 1; pix_in = 255;
        step;
        if (auto_thresh !== 0) $fatal(1, "reset priority was incorrect");
        $display("PASS: tb_auto_th");
        $finish;
    end
endmodule
