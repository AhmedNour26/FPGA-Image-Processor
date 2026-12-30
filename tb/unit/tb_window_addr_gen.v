`timescale 1ns/1ps

module tb_window_addr_gen;
    reg clk = 1'b0;
    reg rst = 1'b1;
    reg win_step = 1'b0;
    reg op_2d = 1'b0;
    reg [2:0] center_r = 3'd0;
    reg [2:0] center_c = 3'd0;
    wire [5:0] bram_addr;
    wire [3:0] win_idx;
    wire win_valid;
    wire win_done;
    integer expected_r;
    integer expected_c;
    integer index;
    reg [5:0] expected_addr;

    always #5 clk = ~clk;

    window_addr_gen #(.RW(3), .CW(3), .AW(6)) dut (
        .clk(clk),
        .rst(rst),
        .win_step(win_step),
        .op_2d(op_2d),
        .center_r(center_r),
        .center_c(center_c),
        .bram_addr(bram_addr),
        .win_idx(win_idx),
        .win_valid(win_valid),
        .win_done(win_done)
    );

    task check_2d_window;
        input [2:0] row;
        input [2:0] col;
        integer step_index;
        begin
            @(negedge clk);
            center_r = row;
            center_c = col;
            op_2d = 1'b1;
            win_step = 1'b1;

            for (step_index = 0; step_index < 10; step_index = step_index + 1) begin
                #1;
                if (step_index < 9) begin
                    expected_r = row + (step_index / 3) - 1;
                    expected_c = col + (step_index % 3) - 1;
                    if (expected_r < 0) expected_r = 0;
                    if (expected_r > 7) expected_r = 7;
                    if (expected_c < 0) expected_c = 0;
                    if (expected_c > 7) expected_c = 7;
                    expected_addr = (expected_r << 3) | expected_c;
                end else begin
                    expected_addr = {row, col};
                end

                if (bram_addr !== expected_addr)
                    $fatal(1, "wrong address at center %0d,%0d step %0d", row, col, step_index);
                if (win_valid !== (step_index != 0))
                    $fatal(1, "wrong valid timing at step %0d", step_index);
                if (step_index != 0 && win_idx !== step_index - 1)
                    $fatal(1, "wrong window index at step %0d", step_index);
                if (win_done !== (step_index == 9))
                    $fatal(1, "wrong done timing at step %0d", step_index);

                @(posedge clk);
                #1;
            end
            win_step = 1'b0;
        end
    endtask

    initial begin
        repeat (2) begin
            @(posedge clk);
            #1;
        end
        rst = 1'b0;

        check_2d_window(3'd0, 3'd0);
        check_2d_window(3'd0, 3'd4);
        check_2d_window(3'd7, 3'd4);
        check_2d_window(3'd3, 3'd0);
        check_2d_window(3'd3, 3'd7);
        check_2d_window(3'd7, 3'd7);
        check_2d_window(3'd3, 3'd4);

        @(negedge clk);
        center_r = 3'd3;
        center_c = 3'd4;
        op_2d = 1'b0;
        win_step = 1'b1;
        #1;
        if (bram_addr !== 6'd28 || win_valid !== 1'b0 || win_done !== 1'b0)
            $fatal(1, "point fetch did not start at the center address");

        @(posedge clk);
        #1;
        if (win_valid !== 1'b1 || win_idx !== 4'd4 || win_done !== 1'b1)
            $fatal(1, "point fetch did not validate the center on clock two");
        @(posedge clk);
        #1;
        if (win_valid !== 1'b0 || win_done !== 1'b0)
            $fatal(1, "point fetch did not self-clear after two clocks");

        win_step = 1'b0;
        #1;
        if (bram_addr !== 6'd28 || win_valid !== 1'b0 || win_done !== 1'b0)
            $fatal(1, "idle address or control outputs were incorrect");

        $display("PASS: tb_window_addr_gen");
        $finish;
    end
endmodule
