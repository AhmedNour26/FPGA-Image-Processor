`timescale 1ns/1ps

module tb_img_datapath;
    localparam IMG_W = 8;
    localparam IMG_H = 8;
    localparam N = IMG_W * IMG_H;

    reg clk;
    reg rst;
    reg [7:0] rx_data;
    reg rx_done;
    reg rx_frame_err;
    reg [7:0] sw_sync;
    reg btn_run_pulse;
    reg tx_busy;
    reg [1:0] busy_delay;
    wire [7:0] tx_data;
    wire [31:0] cycle_count;
    wire local_run;
    wire rx_timeout;
    wire img_end;
    wire win_done;
    wire comp_done;
    wire stats_end;
    wire op_auto;
    wire op_2d;
    wire [7:0] cmd;
    wire err_frame;
    wire err_to;
    wire err_cmd;
    wire img_valid;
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

    reg [7:0] tx_bytes [0:(N+36)*9-1];
    reg [7:0] source_pixels [0:N-1];
    reg [7:0] expected_pixels [0:N-1];
    reg [15:0] histogram_ref [0:15];
    integer tx_count;
    integer pixel_index;
    integer response_index;
    integer wait_cycle;
    integer finished;

    always #5 clk = ~clk;

    main_ctrl_fsm controller (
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

    img_datapath #(.IMG_W(IMG_W), .IMG_H(IMG_H), .TO_CYCLES(2000)) datapath (
        .clk(clk), .rst(rst), .rx_data(rx_data), .rx_done(rx_done),
        .rx_frame_err(rx_frame_err), .sw_sync(sw_sync),
        .btn_run_pulse(btn_run_pulse), .ld_cmd(ld_cmd), .ld_param(ld_param),
        .ld_sw_cfg(ld_sw_cfg), .in_we(in_we), .out_we(out_we),
        .addr_clr(addr_clr), .addr_inc(addr_inc), .hist_clr(hist_clr),
        .hist_we(hist_we), .acc_clr(acc_clr), .acc_en(acc_en),
        .ld_auto_th(ld_auto_th), .win_step(win_step), .comp_en(comp_en),
        .lfsr_clr(lfsr_clr), .lfsr_en(lfsr_en), .cyc_clr(cyc_clr),
        .cyc_en(cyc_en), .tx_start(tx_start), .tx_sel(tx_sel),
        .stat_idx_clr(stat_idx_clr), .stat_idx_inc(stat_idx_inc),
        .to_en(to_en), .img_loaded(img_loaded), .tx_data(tx_data),
        .cycle_count(cycle_count), .local_run(local_run),
        .rx_timeout(rx_timeout), .img_end(img_end), .win_done(win_done),
        .comp_done(comp_done), .stats_end(stats_end), .op_auto(op_auto),
        .op_2d(op_2d), .cmd(cmd), .err_frame(err_frame), .err_to(err_to),
        .err_cmd(err_cmd), .img_valid(img_valid)
    );

    always @(posedge clk) begin
        if (rst) begin
            tx_busy <= 1'b0;
            busy_delay <= 2'd0;
            tx_count <= 0;
        end else begin
            if (tx_start) begin
                tx_bytes[tx_count] = tx_data;
                tx_count = tx_count + 1;
                tx_busy <= 1'b1;
                busy_delay <= 2'd2;
            end else if (busy_delay != 2'd0) begin
                busy_delay <= busy_delay - 1'b1;
                if (busy_delay == 2'd1)
                    tx_busy <= 1'b0;
            end
        end
    end

    task send_byte;
        input [7:0] value;
        begin
            @(negedge clk);
            rx_data = value;
            rx_done = 1'b1;
            @(negedge clk);
            rx_done = 1'b0;
        end
    endtask

    task run_frame;
        input [7:0] operation;
        input [7:0] parameter_value;
        integer i;
        integer row;
        integer col;
        integer top_row;
        integer bottom_row;
        integer left_col;
        integer right_col;
        integer gx;
        integer gy;
        integer total;
        integer mean_value;
        integer bin;
        integer frame_base;
        integer expected_cycles;
        reg [15:0] lfsr_value;
        reg feedback;
        reg [7:0] expected_value;
        reg signed [8:0] signed_offset;
        begin
            for (i = 0; i < N; i = i + 1)
                source_pixels[i] = i * 4;
            total = 0;
            for (i = 0; i < N; i = i + 1)
                total = total + source_pixels[i];
            mean_value = total / N;
            for (bin = 0; bin < 16; bin = bin + 1)
                histogram_ref[bin] = 16'd0;

            lfsr_value = 16'hACE1;
            for (i = 0; i < N; i = i + 1) begin
                row = i / IMG_W;
                col = i % IMG_W;
                case (operation)
                    8'h01: expected_value = 8'hFF - source_pixels[i];
                    8'h02: begin
                        signed_offset = $signed(parameter_value);
                        total = source_pixels[i] + signed_offset;
                        if (total < 0)
                            expected_value = 8'h00;
                        else if (total > 255)
                            expected_value = 8'hFF;
                        else
                            expected_value = total[7:0];
                    end
                    8'h03: expected_value = (source_pixels[i] >= parameter_value) ? 8'hFF : 8'h00;
                    8'h04: expected_value = (source_pixels[i] >= mean_value) ? 8'hFF : 8'h00;
                    8'h05, 8'h06: begin
                        top_row = (row == 0) ? 0 : row - 1;
                        bottom_row = (row == IMG_H - 1) ? IMG_H - 1 : row + 1;
                        left_col = (col == 0) ? 0 : col - 1;
                        right_col = (col == IMG_W - 1) ? IMG_W - 1 : col + 1;
                        if (operation == 8'h05) begin
                            gx = source_pixels[top_row*IMG_W+right_col] +
                                 2*source_pixels[row*IMG_W+right_col] +
                                 source_pixels[bottom_row*IMG_W+right_col] -
                                 source_pixels[top_row*IMG_W+left_col] -
                                 2*source_pixels[row*IMG_W+left_col] -
                                 source_pixels[bottom_row*IMG_W+left_col];
                            gy = source_pixels[bottom_row*IMG_W+left_col] +
                                 2*source_pixels[bottom_row*IMG_W+col] +
                                 source_pixels[bottom_row*IMG_W+right_col] -
                                 source_pixels[top_row*IMG_W+left_col] -
                                 2*source_pixels[top_row*IMG_W+col] -
                                 source_pixels[top_row*IMG_W+right_col];
                            if (gx < 0) gx = -gx;
                            if (gy < 0) gy = -gy;
                            total = gx + gy;
                            if (total > 255) total = 255;
                            if (parameter_value != 0)
                                expected_value = (total >= parameter_value) ? 8'hFF : 8'h00;
                            else
                                expected_value = total[7:0];
                        end else begin
                            total = source_pixels[top_row*IMG_W+left_col] +
                                    source_pixels[top_row*IMG_W+col] +
                                    source_pixels[top_row*IMG_W+right_col] +
                                    source_pixels[row*IMG_W+left_col] +
                                    source_pixels[row*IMG_W+right_col] +
                                    source_pixels[bottom_row*IMG_W+left_col] +
                                    source_pixels[bottom_row*IMG_W+col] +
                                    source_pixels[bottom_row*IMG_W+right_col];
                            expected_value = total >> 3;
                        end
                    end
                    8'h07: begin
                        expected_value = source_pixels[i] ^ lfsr_value[7:0];
                        feedback = lfsr_value[15] ^ lfsr_value[13] ^ lfsr_value[12] ^ lfsr_value[10];
                        lfsr_value = {lfsr_value[14:0], feedback};
                    end
                    default: expected_value = source_pixels[i];
                endcase
                expected_pixels[i] = expected_value;
                histogram_ref[expected_value[7:4]] = histogram_ref[expected_value[7:4]] + 1'b1;
            end

            frame_base = tx_count;
            send_byte(operation);
            send_byte(parameter_value);
            for (pixel_index = 0; pixel_index < N; pixel_index = pixel_index + 1)
                send_byte(source_pixels[pixel_index]);

            finished = 0;
            for (wait_cycle = 0; wait_cycle < 5000; wait_cycle = wait_cycle + 1) begin
                @(posedge clk);
                #1;
                if (done_pulse) begin
                    finished = 1;
                    wait_cycle = 5000;
                end
            end

            if (!finished) begin
                $display("FAIL: response timeout for command %02h", operation);
                $finish;
            end
            @(posedge clk);
            #1;
            if (tx_count - frame_base != N + 36) begin
                $display("FAIL: command %02h expected %0d response bytes, got %0d", operation, N + 36, tx_count - frame_base);
                $finish;
            end

            if (operation == 8'h05 || operation == 8'h06)
                expected_cycles = 15*N + 1;
            else if (operation == 8'h04)
                expected_cycles = 10*N + 1;
            else
                expected_cycles = 7*N + 1;

            for (response_index = 0; response_index < N + 36; response_index = response_index + 1) begin
                if (response_index < N)
                    expected_value = expected_pixels[response_index];
                else if (response_index < N + 32) begin
                    bin = (response_index - N) / 2;
                    if (((response_index - N) % 2) == 0)
                        expected_value = histogram_ref[bin][15:8];
                    else
                        expected_value = histogram_ref[bin][7:0];
                end else if (response_index == N + 32)
                    expected_value = expected_cycles[31:24];
                else if (response_index == N + 33)
                    expected_value = expected_cycles[23:16];
                else if (response_index == N + 34)
                    expected_value = expected_cycles[15:8];
                else
                    expected_value = expected_cycles[7:0];

                if (tx_bytes[frame_base + response_index] !== expected_value) begin
                    $display("FAIL: command %02h response byte %0d expected %02h got %02h", operation, response_index, expected_value, tx_bytes[frame_base + response_index]);
                    $finish;
                end
            end

            if (!img_valid || err_frame || err_to || err_cmd !== (operation == 8'h55) || cmd != operation) begin
                $display("FAIL: datapath status after command %02h", operation);
                $finish;
            end
        end
    endtask

    initial begin
        clk = 1'b0;
        rst = 1'b1;
        rx_data = 8'd0;
        rx_done = 1'b0;
        rx_frame_err = 1'b0;
        sw_sync = 8'd0;
        btn_run_pulse = 1'b0;
        tx_busy = 1'b0;
        busy_delay = 2'd0;
        tx_count = 0;
        finished = 0;

        repeat (2) @(posedge clk);
        @(negedge clk);
        rst = 1'b0;

        run_frame(8'h01, 8'h00);
        run_frame(8'h02, 8'h40);
        run_frame(8'h03, 8'h80);
        run_frame(8'h07, 8'h00);
        run_frame(8'h05, 8'h00);
        run_frame(8'h06, 8'h00);
        run_frame(8'h04, 8'h00);
        run_frame(8'h08, 8'h00);
        run_frame(8'h55, 8'h00);

        $display("PASS: tb_img_datapath");
        $finish;
    end
endmodule
