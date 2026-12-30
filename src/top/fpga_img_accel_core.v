module fpga_img_accel_core #(
    parameter IMG_W = 64,
    parameter IMG_H = 64,
    parameter UART_CLK_HZ = 200_000_000,
    parameter UART_BAUD = 115_200,
    parameter TO_CYCLES = 20_000_000,
    parameter BTN_STABLE = 2_000_000
) (
    input wire clk,
    input wire cpu_resetn,
    input wire uart_tx_in,
    input wire [7:0] sw,
    input wire btnc,
    input wire btnl,
    input wire btnr,
    output wire uart_rx_out,
    output wire [7:0] led
);
    wire rst;
    wire [7:0] sw_sync_value;
    wire btnc_pulse;
    wire btnl_pulse;
    wire btnr_pulse;
    wire tick_16x;
    wire tick_1x;
    wire [7:0] rx_data;
    wire rx_done;
    wire rx_frame_err;
    wire [7:0] tx_data;
    wire tx_busy;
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

    rst_sync reset_conditioning (
        .clk(clk), .cpu_resetn(cpu_resetn), .rst(rst)
    );

    sw_sync #(.W(8)) switch_conditioning (
        .clk(clk), .rst(rst), .sw_in(sw), .sw_sync(sw_sync_value)
    );

    btn_pulse #(.STABLE(BTN_STABLE)) center_button (
        .clk(clk), .rst(rst), .btn(btnc), .pulse(btnc_pulse)
    );

    btn_pulse #(.STABLE(BTN_STABLE)) left_button (
        .clk(clk), .rst(rst), .btn(btnl), .pulse(btnl_pulse)
    );

    btn_pulse #(.STABLE(BTN_STABLE)) right_button (
        .clk(clk), .rst(rst), .btn(btnr), .pulse(btnr_pulse)
    );

    uart_baud_gen #(.CLK_HZ(UART_CLK_HZ), .BAUD(UART_BAUD)) baud_generator (
        .clk(clk), .rst(rst), .tick_16x(tick_16x), .tick_1x(tick_1x)
    );

    uart_rx receiver (
        .clk(clk), .rst(rst), .rx_in(uart_tx_in), .tick_16x(tick_16x),
        .rx_data(rx_data), .rx_done(rx_done), .rx_frame_err(rx_frame_err)
    );

    uart_tx transmitter (
        .clk(clk), .rst(rst), .tx_start(tx_start), .tx_data(tx_data),
        .tick_1x(tick_1x), .tx_out(uart_rx_out), .tx_busy(tx_busy)
    );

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

    img_datapath #(.IMG_W(IMG_W), .IMG_H(IMG_H), .TO_CYCLES(TO_CYCLES)) datapath (
        .clk(clk), .rst(rst), .rx_data(rx_data), .rx_done(rx_done),
        .rx_frame_err(rx_frame_err), .sw_sync(sw_sync_value),
        .btn_run_pulse(btnc_pulse), .ld_cmd(ld_cmd), .ld_param(ld_param),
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

    led_display_mux indicators (
        .clk(clk), .rst(rst), .page_prev(btnl_pulse), .page_next(btnr_pulse),
        .led_state(led_state), .cmd(cmd[3:0]), .busy(busy),
        .err_frame(err_frame), .err_to(err_to), .err_cmd(err_cmd),
        .sw7(sw_sync_value[7]), .img_valid(img_valid),
        .cycle_count(cycle_count), .led(led)
    );
endmodule
