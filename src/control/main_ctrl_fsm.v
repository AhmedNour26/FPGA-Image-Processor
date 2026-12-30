module main_ctrl_fsm (
    input wire clk,
    input wire rst,
    input wire rx_done,
    input wire rx_timeout,
    input wire tx_busy,
    input wire local_run,
    input wire img_end,
    input wire win_done,
    input wire comp_done,
    input wire stats_end,
    input wire op_auto,
    output wire ld_cmd,
    output wire ld_param,
    output wire ld_sw_cfg,
    output wire in_we,
    output wire out_we,
    output wire addr_clr,
    output wire addr_inc,
    output wire hist_clr,
    output wire hist_we,
    output wire acc_clr,
    output wire acc_en,
    output wire ld_auto_th,
    output wire win_step,
    output wire comp_en,
    output wire lfsr_clr,
    output wire lfsr_en,
    output wire cyc_clr,
    output wire cyc_en,
    output wire tx_start,
    output wire tx_sel,
    output wire stat_idx_clr,
    output wire stat_idx_inc,
    output wire to_en,
    output wire img_loaded,
    output wire busy,
    output wire done_pulse,
    output wire [3:0] led_state
);

    reg [13:0] state;
    reg [13:0] next_state;

    always @(posedge clk) begin
        if (rst)
            state <= 14'b00000000000001;
        else
            state <= next_state;
    end

    always @* begin
        next_state[0] = (state[0] & ~rx_done & ~local_run) |
                        (state[1] & ~rx_done & rx_timeout) |
                        (state[2] & ~rx_done & rx_timeout) |
                        (state[13] & ~tx_busy);
        next_state[1] = (state[0] & rx_done) |
                        (state[1] & ~rx_done & ~rx_timeout);
        next_state[2] = (state[1] & rx_done) |
                        (state[2] & rx_done & ~img_end) |
                        (state[2] & ~rx_done & ~rx_timeout);
        next_state[3] = (state[0] & ~rx_done & local_run) |
                        (state[2] & rx_done & img_end);
        next_state[4] = (state[3] & op_auto) |
                        (state[4] & ~win_done) |
                        (state[5] & ~img_end);
        next_state[5] = state[4] & win_done;
        next_state[6] = (state[3] & ~op_auto) |
                        (state[5] & img_end) |
                        (state[6] & ~win_done) |
                        (state[8] & ~img_end);
        next_state[7] = (state[6] & win_done) |
                        (state[7] & ~comp_done);
        next_state[8] = state[7] & comp_done;
        next_state[9] = state[10] & ~tx_busy;
        next_state[10] = (state[8] & img_end) |
                         (state[9] & ~img_end) |
                         (state[10] & tx_busy);
        next_state[11] = state[12] & ~tx_busy;
        next_state[12] = (state[9] & img_end) |
                         (state[11] & ~stats_end) |
                         (state[12] & tx_busy);
        next_state[13] = (state[11] & stats_end) |
                         (state[13] & tx_busy);
    end

    assign ld_cmd = state[0] & rx_done;
    assign ld_param = state[1] & rx_done;
    assign ld_sw_cfg = state[0] & ~rx_done & local_run;
    assign in_we = state[2] & rx_done;
    assign out_we = state[8];
    assign addr_clr = (state[0] & (rx_done | local_run)) |
                      (state[2] & rx_done & img_end) |
                      (state[2] & ~rx_done & rx_timeout) |
                      (state[5] & img_end) |
                      (state[8] & img_end);
    assign addr_inc = (state[2] & rx_done & ~img_end) |
                      (state[5] & ~img_end) |
                      (state[8] & ~img_end) |
                      (state[9] & ~img_end);
    assign hist_clr = state[3];
    assign hist_we = state[8];
    assign acc_clr = state[3];
    assign acc_en = state[5];
    assign ld_auto_th = state[5] & img_end;
    assign win_step = state[4] | state[6];
    assign comp_en = state[7];
    assign lfsr_clr = state[3];
    assign lfsr_en = state[8];
    assign cyc_clr = (state[2] & rx_done & img_end) |
                     (state[0] & ~rx_done & local_run);
    assign cyc_en = state[3] | state[4] | state[5] | state[6] | state[7] | state[8];
    assign tx_start = state[9] | state[11];
    assign tx_sel = state[11] | state[12];
    assign stat_idx_clr = state[3];
    assign stat_idx_inc = state[11] & ~stats_end;
    assign to_en = state[1] | state[2];
    assign img_loaded = state[2] & rx_done & img_end;
    assign busy = |state[13:1];
    assign done_pulse = state[13] & ~tx_busy;
    assign led_state[0] = state[1] | state[3] | state[5] | state[7] | state[9] | state[11] | state[13];
    assign led_state[1] = state[2] | state[3] | state[6] | state[7] | state[10] | state[11];
    assign led_state[2] = state[4] | state[5] | state[6] | state[7] | state[12] | state[13];
    assign led_state[3] = state[8] | state[9] | state[10] | state[11] | state[12] | state[13];

endmodule
