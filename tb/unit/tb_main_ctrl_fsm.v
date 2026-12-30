`timescale 1ns/1ps

module tb_main_ctrl_fsm;
    reg clk;
    reg rst;
    reg rx_done;
    reg rx_timeout;
    reg tx_busy;
    reg local_run;
    reg img_end;
    reg win_done;
    reg comp_done;
    reg stats_end;
    reg op_auto;
    wire ld_cmd;
    wire ld_param;
    wire ld_sw_cfg;
    wire in_we;
    wire out_we;
    wire addr_clr;
    wire addr_inc;
    wire hist_clr;
    wire hist_we;
    wire acc_clr;
    wire acc_en;
    wire ld_auto_th;
    wire win_step;
    wire comp_en;
    wire lfsr_clr;
    wire lfsr_en;
    wire cyc_clr;
    wire cyc_en;
    wire tx_start;
    wire tx_sel;
    wire stat_idx_clr;
    wire stat_idx_inc;
    wire to_en;
    wire img_loaded;
    wire busy;
    wire done_pulse;
    wire [3:0] led_state;

    main_ctrl_fsm dut (
        .clk(clk), .rst(rst), .rx_done(rx_done), .rx_timeout(rx_timeout),
        .tx_busy(tx_busy), .local_run(local_run), .img_end(img_end),
        .win_done(win_done), .comp_done(comp_done), .stats_end(stats_end),
        .op_auto(op_auto), .ld_cmd(ld_cmd), .ld_param(ld_param),
        .ld_sw_cfg(ld_sw_cfg), .in_we(in_we), .out_we(out_we),
        .addr_clr(addr_clr), .addr_inc(addr_inc), .hist_clr(hist_clr),
        .hist_we(hist_we), .acc_clr(acc_clr), .acc_en(acc_en),
        .ld_auto_th(ld_auto_th), .win_step(win_step), .comp_en(comp_en),
        .lfsr_clr(lfsr_clr), .lfsr_en(lfsr_en), .cyc_clr(cyc_clr),
        .cyc_en(cyc_en), .tx_start(tx_start), .tx_sel(tx_sel),
        .stat_idx_clr(stat_idx_clr), .stat_idx_inc(stat_idx_inc),
        .to_en(to_en), .img_loaded(img_loaded), .busy(busy),
        .done_pulse(done_pulse), .led_state(led_state)
    );

    always #5 clk = ~clk;

    task step;
        begin
            @(posedge clk);
            #1;
        end
    endtask

    task expect_state;
        input [13:0] expected;
        reg [3:0] expected_led;
        begin
            expected_led[0] = expected[1] | expected[3] | expected[5] | expected[7] | expected[9] | expected[11] | expected[13];
            expected_led[1] = expected[2] | expected[3] | expected[6] | expected[7] | expected[10] | expected[11];
            expected_led[2] = expected[4] | expected[5] | expected[6] | expected[7] | expected[12] | expected[13];
            expected_led[3] = expected[8] | expected[9] | expected[10] | expected[11] | expected[12] | expected[13];
            if (dut.state !== expected) begin
                $display("FAIL: state expected %b got %b at %0t", expected, dut.state, $time);
                $finish;
            end
            if ((expected & (expected - 1'b1)) != 0) begin
                $display("FAIL: state is not one-hot at %0t", $time);
                $finish;
            end
            if (busy !== (expected != 14'h0001)) begin
                $display("FAIL: busy mismatch for state %b", expected);
                $finish;
            end
            if (to_en !== (expected[1] | expected[2])) begin
                $display("FAIL: timeout enable mismatch for state %b", expected);
                $finish;
            end
            if (win_step !== (expected[4] | expected[6])) begin
                $display("FAIL: window step mismatch for state %b", expected);
                $finish;
            end
            if (hist_clr !== expected[3] || acc_clr !== expected[3] || lfsr_clr !== expected[3] || stat_idx_clr !== expected[3]) begin
                $display("FAIL: clear Moore output mismatch for state %b", expected);
                $finish;
            end
            if (acc_en !== expected[5] || cyc_en !== (|expected[8:3])) begin
                $display("FAIL: processing enable mismatch for state %b", expected);
                $finish;
            end
            if (comp_en !== expected[7] || out_we !== expected[8] || hist_we !== expected[8] || lfsr_en !== expected[8]) begin
                $display("FAIL: compute or write Moore output mismatch for state %b", expected);
                $finish;
            end
            if (tx_sel !== (expected[11] | expected[12]) || tx_start !== (expected[9] | expected[11])) begin
                $display("FAIL: transmit Moore output mismatch for state %b", expected);
                $finish;
            end
            if (led_state !== expected_led) begin
                $display("FAIL: LED state mismatch for state %b", expected);
                $finish;
            end
        end
    endtask

    task restart;
        begin
            @(negedge clk);
            rst = 1'b1;
            rx_done = 1'b0;
            rx_timeout = 1'b0;
            tx_busy = 1'b0;
            local_run = 1'b0;
            img_end = 1'b0;
            win_done = 1'b0;
            comp_done = 1'b0;
            stats_end = 1'b0;
            op_auto = 1'b0;
            step;
            rst = 1'b0;
            expect_state(14'h0001);
        end
    endtask

    initial begin
        clk = 1'b0;
        rst = 1'b1;
        rx_done = 1'b0;
        rx_timeout = 1'b0;
        tx_busy = 1'b0;
        local_run = 1'b0;
        img_end = 1'b0;
        win_done = 1'b0;
        comp_done = 1'b0;
        stats_end = 1'b0;
        op_auto = 1'b0;

        step;
        rst = 1'b0;
        expect_state(14'h0001);
        if (ld_cmd || ld_sw_cfg || addr_clr || addr_inc || cyc_en || to_en) begin
            $display("FAIL: unexpected idle controls");
            $finish;
        end

        @(negedge clk);
        rx_done = 1'b1;
        #1;
        if (!ld_cmd || !addr_clr) begin
            $display("FAIL: command capture controls");
            $finish;
        end
        step;
        expect_state(14'h0002);

        @(negedge clk);
        rx_done = 1'b0;
        rx_timeout = 1'b1;
        step;
        expect_state(14'h0001);

        @(negedge clk);
        rx_timeout = 1'b0;
        local_run = 1'b1;
        #1;
        if (!ld_sw_cfg || !cyc_clr || !addr_clr) begin
            $display("FAIL: local run controls");
            $finish;
        end
        step;
        expect_state(14'h0008);
        if (!hist_clr || !acc_clr || !lfsr_clr || !stat_idx_clr || !cyc_en) begin
            $display("FAIL: clear state controls");
            $finish;
        end

        @(negedge clk);
        local_run = 1'b0;
        op_auto = 1'b0;
        step;
        expect_state(14'h0040);

        @(negedge clk);
        win_done = 1'b0;
        step;
        expect_state(14'h0040);
        @(negedge clk);
        win_done = 1'b1;
        step;
        expect_state(14'h0080);
        @(negedge clk);
        win_done = 1'b0;
        comp_done = 1'b0;
        step;
        expect_state(14'h0080);
        @(negedge clk);
        comp_done = 1'b1;
        step;
        expect_state(14'h0100);
        @(negedge clk);
        comp_done = 1'b0;
        img_end = 1'b0;
        #1;
        if (!addr_inc || !out_we || !hist_we || !lfsr_en) begin
            $display("FAIL: non-final output write controls");
            $finish;
        end
        step;
        expect_state(14'h0040);
        @(negedge clk);
        win_done = 1'b1;
        step;
        expect_state(14'h0080);
        @(negedge clk);
        win_done = 1'b0;
        comp_done = 1'b1;
        step;
        expect_state(14'h0100);
        @(negedge clk);
        comp_done = 1'b0;
        img_end = 1'b1;
        #1;
        if (!addr_clr || !out_we || !hist_we) begin
            $display("FAIL: final output write controls");
            $finish;
        end
        step;
        expect_state(14'h0400);

        @(negedge clk);
        img_end = 1'b0;
        tx_busy = 1'b1;
        step;
        expect_state(14'h0400);
        @(negedge clk);
        tx_busy = 1'b0;
        step;
        expect_state(14'h0200);

        @(negedge clk);
        img_end = 1'b0;
        #1;
        if (!addr_inc) begin
            $display("FAIL: image transmit address increment");
            $finish;
        end
        step;
        expect_state(14'h0400);
        @(negedge clk);
        img_end = 1'b1;
        step;
        expect_state(14'h0200);
        step;
        expect_state(14'h1000);

        @(negedge clk);
        img_end = 1'b0;
        tx_busy = 1'b1;
        step;
        expect_state(14'h1000);
        @(negedge clk);
        tx_busy = 1'b0;
        stats_end = 1'b0;
        step;
        expect_state(14'h0800);
        #1;
        if (!stat_idx_inc) begin
            $display("FAIL: stats index increment");
            $finish;
        end
        step;
        expect_state(14'h1000);
        @(negedge clk);
        tx_busy = 1'b1;
        step;
        expect_state(14'h1000);
        @(negedge clk);
        tx_busy = 1'b0;
        stats_end = 1'b1;
        step;
        expect_state(14'h0800);
        step;
        expect_state(14'h2000);
        #1;
        if (!done_pulse) begin
            $display("FAIL: done pulse");
            $finish;
        end
        @(negedge clk);
        tx_busy = 1'b1;
        step;
        expect_state(14'h2000);
        @(negedge clk);
        tx_busy = 1'b0;
        step;
        expect_state(14'h0001);

        restart;
        @(negedge clk);
        rx_done = 1'b1;
        step;
        expect_state(14'h0002);
        @(negedge clk);
        rx_done = 1'b0;
        rx_timeout = 1'b0;
        step;
        expect_state(14'h0002);
        @(negedge clk);
        rx_timeout = 1'b1;
        step;
        expect_state(14'h0001);

        restart;
        @(negedge clk);
        rx_done = 1'b1;
        step;
        expect_state(14'h0002);
        @(negedge clk);
        rx_done = 1'b1;
        #1;
        if (!ld_param) begin
            $display("FAIL: parameter capture control");
            $finish;
        end
        step;
        expect_state(14'h0004);
        @(negedge clk);
        rx_done = 1'b1;
        img_end = 1'b0;
        #1;
        if (!in_we || !addr_inc || img_loaded) begin
            $display("FAIL: non-final input capture controls");
            $finish;
        end
        step;
        expect_state(14'h0004);
        @(negedge clk);
        rx_done = 1'b0;
        rx_timeout = 1'b1;
        #1;
        if (!addr_clr) begin
            $display("FAIL: image timeout address clear");
            $finish;
        end
        step;
        expect_state(14'h0001);

        restart;
        @(negedge clk);
        rx_done = 1'b1;
        step;
        @(negedge clk);
        rx_done = 1'b1;
        step;
        expect_state(14'h0004);
        @(negedge clk);
        rx_done = 1'b1;
        img_end = 1'b1;
        #1;
        if (!in_we || !img_loaded || !addr_clr || !cyc_clr) begin
            $display("FAIL: final input capture controls");
            $finish;
        end
        step;
        expect_state(14'h0008);

        restart;
        @(negedge clk);
        local_run = 1'b1;
        step;
        expect_state(14'h0008);
        @(negedge clk);
        local_run = 1'b0;
        op_auto = 1'b1;
        step;
        expect_state(14'h0010);
        if (!win_step || !cyc_en) begin
            $display("FAIL: auto first pass fetch controls");
            $finish;
        end
        @(negedge clk);
        win_done = 1'b1;
        step;
        expect_state(14'h0020);
        if (!acc_en || !cyc_en) begin
            $display("FAIL: auto accumulator controls");
            $finish;
        end
        @(negedge clk);
        win_done = 1'b0;
        img_end = 1'b0;
        step;
        expect_state(14'h0010);
        @(negedge clk);
        win_done = 1'b1;
        step;
        expect_state(14'h0020);
        @(negedge clk);
        win_done = 1'b0;
        img_end = 1'b1;
        #1;
        if (!ld_auto_th || !addr_clr) begin
            $display("FAIL: automatic threshold load controls");
            $finish;
        end
        step;
        expect_state(14'h0040);

        $display("PASS: tb_main_ctrl_fsm");
        $finish;
    end
endmodule
