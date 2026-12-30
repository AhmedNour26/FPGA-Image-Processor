`timescale 1ns/1ps

module tb_window_reg_bank;
    reg clk = 1'b0;
    reg rst = 1'b1;
    reg win_valid = 1'b0;
    reg [3:0] win_idx = 4'd0;
    reg [7:0] pix_in = 8'd0;
    wire [7:0] p0;
    wire [7:0] p1;
    wire [7:0] p2;
    wire [7:0] p3;
    wire [7:0] p4;
    wire [7:0] p5;
    wire [7:0] p6;
    wire [7:0] p7;
    wire [7:0] p8;
    integer index;
    reg [7:0] expected0;
    reg [7:0] expected1;
    reg [7:0] expected2;
    reg [7:0] expected3;
    reg [7:0] expected4;
    reg [7:0] expected5;
    reg [7:0] expected6;
    reg [7:0] expected7;
    reg [7:0] expected8;

    always #5 clk = ~clk;

    window_reg_bank dut (
        .clk(clk),
        .rst(rst),
        .win_valid(win_valid),
        .win_idx(win_idx),
        .pix_in(pix_in),
        .p0(p0),
        .p1(p1),
        .p2(p2),
        .p3(p3),
        .p4(p4),
        .p5(p5),
        .p6(p6),
        .p7(p7),
        .p8(p8)
    );

    task step;
        begin
            @(posedge clk);
            #1;
        end
    endtask

    task check_outputs;
        begin
            if (p0 !== expected0) $fatal(1, "p0 value was incorrect");
            if (p1 !== expected1) $fatal(1, "p1 value was incorrect");
            if (p2 !== expected2) $fatal(1, "p2 value was incorrect");
            if (p3 !== expected3) $fatal(1, "p3 value was incorrect");
            if (p4 !== expected4) $fatal(1, "p4 value was incorrect");
            if (p5 !== expected5) $fatal(1, "p5 value was incorrect");
            if (p6 !== expected6) $fatal(1, "p6 value was incorrect");
            if (p7 !== expected7) $fatal(1, "p7 value was incorrect");
            if (p8 !== expected8) $fatal(1, "p8 value was incorrect");
        end
    endtask

    initial begin
        expected0 = 8'd0;
        expected1 = 8'd0;
        expected2 = 8'd0;
        expected3 = 8'd0;
        expected4 = 8'd0;
        expected5 = 8'd0;
        expected6 = 8'd0;
        expected7 = 8'd0;
        expected8 = 8'd0;
        step();
        check_outputs();
        rst = 1'b0;

        for (index = 0; index < 9; index = index + 1) begin
            win_valid = 1'b1;
            win_idx = index[3:0];
            pix_in = 8'h40 + index;
            step();
            case (index)
                0: expected0 = pix_in;
                1: expected1 = pix_in;
                2: expected2 = pix_in;
                3: expected3 = pix_in;
                4: expected4 = pix_in;
                5: expected5 = pix_in;
                6: expected6 = pix_in;
                7: expected7 = pix_in;
                8: expected8 = pix_in;
            endcase
            check_outputs();
        end

        win_valid = 1'b0;
        win_idx = 4'd4;
        pix_in = 8'hFF;
        step();
        check_outputs();

        win_valid = 1'b1;
        win_idx = 4'd9;
        step();
        check_outputs();

        rst = 1'b1;
        win_valid = 1'b0;
        step();
        expected0 = 8'd0;
        expected1 = 8'd0;
        expected2 = 8'd0;
        expected3 = 8'd0;
        expected4 = 8'd0;
        expected5 = 8'd0;
        expected6 = 8'd0;
        expected7 = 8'd0;
        expected8 = 8'd0;
        check_outputs();

        $display("PASS: tb_window_reg_bank");
        $finish;
    end
endmodule
