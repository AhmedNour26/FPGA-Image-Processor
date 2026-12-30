module img_datapath #(
    parameter IMG_W = 8,
    parameter IMG_H = 8,
    parameter TO_CYCLES = 2000
) (
    input wire clk,
    input wire rst,
    input wire [7:0] rx_data,
    input wire rx_done,
    input wire rx_frame_err,
    input wire [7:0] sw_sync,
    input wire btn_run_pulse,
    input wire ld_cmd,
    input wire ld_param,
    input wire ld_sw_cfg,
    input wire in_we,
    input wire out_we,
    input wire addr_clr,
    input wire addr_inc,
    input wire hist_clr,
    input wire hist_we,
    input wire acc_clr,
    input wire acc_en,
    input wire ld_auto_th,
    input wire win_step,
    input wire comp_en,
    input wire lfsr_clr,
    input wire lfsr_en,
    input wire cyc_clr,
    input wire cyc_en,
    input wire tx_start,
    input wire tx_sel,
    input wire stat_idx_clr,
    input wire stat_idx_inc,
    input wire to_en,
    input wire img_loaded,
    output wire [7:0] tx_data,
    output wire [31:0] cycle_count,
    output wire local_run,
    output wire rx_timeout,
    output wire img_end,
    output wire win_done,
    output wire comp_done,
    output wire stats_end,
    output wire op_auto,
    output wire op_2d,
    output wire [7:0] cmd,
    output reg err_frame,
    output reg err_to,
    output reg err_cmd,
    output reg img_valid
);

    localparam RW = $clog2(IMG_H);
    localparam CW = $clog2(IMG_W);
    localparam AW = RW + CW;
    localparam PIXELS = IMG_W * IMG_H;
    localparam BIN_W = $clog2(PIXELS + 1);
    localparam TO_W = (TO_CYCLES <= 1) ? 1 : $clog2(TO_CYCLES);

    reg [7:0] cmd_reg;
    reg [7:0] param_reg;
    reg [AW-1:0] pix_addr;
    reg [TO_W-1:0] timeout_count;
    reg [1:0] comp_count;
    reg [5:0] stat_idx;
    reg [7:0] res_reg;
    reg [7:0] stats_pipe0;
    reg [7:0] stats_pipe1;

    wire [AW-1:0] window_addr;
    wire [3:0] window_idx;
    wire window_valid;
    wire [7:0] input_pixel;
    wire [7:0] output_pixel;
    wire [7:0] hist_pixel = res_reg;
    wire [BIN_W-1:0] hist_rd_data;
    wire [7:0] auto_thresh;
    wire [15:0] lfsr_q;
    wire [7:0] alu_out;
    wire [7:0] sobel_out;
    wire [7:0] blur_out;
    wire [7:0] p0;
    wire [7:0] p1;
    wire [7:0] p2;
    wire [7:0] p3;
    wire [7:0] p4;
    wire [7:0] p5;
    wire [7:0] p6;
    wire [7:0] p7;
    wire [7:0] p8;
    wire [BIN_W-1:0] hist_count = hist_rd_data;
    wire [15:0] hist_word = {{(16-BIN_W){1'b0}}, hist_count};
    wire [7:0] stats_raw;
    wire [AW-1:0] input_addr = win_step ? window_addr : pix_addr;

    assign cmd = cmd_reg;
    assign op_auto = (cmd_reg == 8'h04);
    assign op_2d = (cmd_reg == 8'h05) || (cmd_reg == 8'h06);
    assign local_run = btn_run_pulse & sw_sync[7] & img_valid;
    assign img_end = &pix_addr;
    assign rx_timeout = to_en & (timeout_count == TO_CYCLES - 1);
    assign comp_done = comp_en & (comp_count == 2'd3);
    assign stats_end = (stat_idx == 6'd35);
    assign stats_raw = (stat_idx < 6'd32) ?
                       (stat_idx[0] ? hist_word[7:0] : hist_word[15:8]) :
                       ((stat_idx == 6'd32) ? cycle_count[31:24] :
                        (stat_idx == 6'd33) ? cycle_count[23:16] :
                        (stat_idx == 6'd34) ? cycle_count[15:8] : cycle_count[7:0]);
    assign tx_data = tx_sel ? stats_pipe1 : output_pixel;

    always @(posedge clk) begin
        if (rst)
            pix_addr <= {AW{1'b0}};
        else if (addr_clr)
            pix_addr <= {AW{1'b0}};
        else if (addr_inc)
            pix_addr <= pix_addr + 1'b1;
    end

    always @(posedge clk) begin
        if (rst || rx_done || !to_en)
            timeout_count <= {TO_W{1'b0}};
        else if (timeout_count < TO_CYCLES - 1)
            timeout_count <= timeout_count + 1'b1;
    end

    always @(posedge clk) begin
        if (rst)
            comp_count <= 2'd0;
        else if (!comp_en || comp_done)
            comp_count <= 2'd0;
        else
            comp_count <= comp_count + 1'b1;
    end

    always @(posedge clk) begin
        if (rst) begin
            cmd_reg <= 8'd0;
            param_reg <= 8'd0;
        end else begin
            if (ld_cmd)
                cmd_reg <= rx_data;
            else if (ld_sw_cfg)
                cmd_reg <= {5'd0, sw_sync[2:0]} + 1'b1;
            if (ld_param)
                param_reg <= rx_data;
            else if (ld_sw_cfg)
                param_reg <= {sw_sync[6:4], 5'b00000};
        end
    end

    always @(posedge clk) begin
        if (rst) begin
            err_frame <= 1'b0;
            err_to <= 1'b0;
            err_cmd <= 1'b0;
            img_valid <= 1'b0;
        end else begin
            if (ld_cmd) begin
                err_frame <= 1'b0;
                err_to <= 1'b0;
                err_cmd <= !((rx_data == 8'h01) || (rx_data == 8'h02) ||
                             (rx_data == 8'h03) || (rx_data == 8'h04) ||
                             (rx_data == 8'h05) || (rx_data == 8'h06) ||
                             (rx_data == 8'h07) || (rx_data == 8'h08));
            end else if (ld_sw_cfg) begin
                err_cmd <= 1'b0;
            end
            if (rx_frame_err)
                err_frame <= 1'b1;
            if (rx_timeout)
                err_to <= 1'b1;
            if (img_loaded)
                img_valid <= 1'b1;
        end
    end

    always @(posedge clk) begin
        if (rst || stat_idx_clr)
            stat_idx <= 6'd0;
        else if (stat_idx_inc && !stats_end)
            stat_idx <= stat_idx + 1'b1;
    end

    always @(posedge clk) begin
        if (rst) begin
            res_reg <= 8'd0;
            stats_pipe0 <= 8'd0;
            stats_pipe1 <= 8'd0;
        end else begin
            if (comp_done) begin
                if (cmd_reg == 8'h05 && param_reg != 8'd0)
                    res_reg <= (sobel_out >= param_reg) ? 8'hFF : 8'h00;
                else if (cmd_reg == 8'h05)
                    res_reg <= sobel_out;
                else if (cmd_reg == 8'h06)
                    res_reg <= blur_out;
                else
                    res_reg <= alu_out;
            end
            stats_pipe0 <= stats_raw;
            stats_pipe1 <= stats_pipe0;
        end
    end

    img_bram #(.AW(AW)) input_bram (
        .clk(clk),
        .we(in_we),
        .addr(input_addr),
        .din(rx_data),
        .dout(input_pixel)
    );

    img_bram #(.AW(AW)) output_bram (
        .clk(clk),
        .we(out_we),
        .addr(pix_addr),
        .din(res_reg),
        .dout(output_pixel)
    );

    hist_bank #(.BIN_W(BIN_W)) output_histogram (
        .clk(clk),
        .rst(rst),
        .hist_clr(hist_clr),
        .hist_we(hist_we),
        .pix_in(hist_pixel),
        .rd_idx(stat_idx[4:1]),
        .rd_data(hist_rd_data)
    );

    window_addr_gen #(.RW(RW), .CW(CW), .AW(AW)) fetch_window (
        .clk(clk),
        .rst(rst),
        .win_step(win_step),
        .op_2d(op_2d),
        .center_r(pix_addr[AW-1:CW]),
        .center_c(pix_addr[CW-1:0]),
        .bram_addr(window_addr),
        .win_idx(window_idx),
        .win_valid(window_valid),
        .win_done(win_done)
    );

    window_reg_bank window_registers (
        .clk(clk),
        .rst(rst),
        .win_valid(window_valid),
        .win_idx(window_idx),
        .pix_in(input_pixel),
        .p0(p0), .p1(p1), .p2(p2), .p3(p3), .p4(p4),
        .p5(p5), .p6(p6), .p7(p7), .p8(p8)
    );

    pixel_alu point_operations (
        .clk(clk),
        .en(comp_en),
        .pix_in(p4),
        .op_mode(cmd_reg),
        .param(param_reg),
        .auto_th(auto_thresh),
        .lfsr_byte(lfsr_q[7:0]),
        .pix_out(alu_out)
    );

    sobel_unit sobel_engine (
        .clk(clk), .en(comp_en),
        .p0(p0), .p1(p1), .p2(p2), .p3(p3), .p4(p4),
        .p5(p5), .p6(p6), .p7(p7), .p8(p8),
        .sobel_mag(sobel_out)
    );

    box_blur_unit blur_engine (
        .clk(clk), .en(comp_en),
        .p0(p0), .p1(p1), .p2(p2), .p3(p3), .p4(p4),
        .p5(p5), .p6(p6), .p7(p7), .p8(p8),
        .blur_out(blur_out)
    );

    auto_thresh_acc #(.IMG_N(PIXELS)) threshold_accumulator (
        .clk(clk),
        .rst(rst),
        .acc_clr(acc_clr),
        .acc_en(acc_en),
        .ld_auto_th(ld_auto_th),
        .pix_in(p4),
        .auto_thresh(auto_thresh)
    );

    lfsr16 #(.SEED(16'hACE1)) key_generator (
        .clk(clk),
        .rst(rst | lfsr_clr),
        .en(lfsr_en),
        .q(lfsr_q)
    );

    cycle_counter performance_counter (
        .clk(clk),
        .rst(rst),
        .cyc_clr(cyc_clr),
        .cyc_en(cyc_en),
        .cycle_count(cycle_count)
    );

endmodule
