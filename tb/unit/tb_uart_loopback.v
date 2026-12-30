`timescale 1ns/1ps

module tb_uart_loopback;
    reg clk = 1'b0;
    reg rst = 1'b1;
    reg tx_start = 1'b0;
    reg [7:0] tx_data = 8'd0;
    wire tick_16x;
    wire tick_1x;
    wire tx_out;
    wire tx_busy;
    wire [7:0] rx_data;
    wire rx_done;
    wire rx_frame_err;
    integer done_count = 0;
    integer error_count = 0;
    reg [7:0] first_data = 8'd0;
    reg [7:0] second_data = 8'd0;

    always #0.25 clk = ~clk;

    uart_baud_gen #(.CLK_HZ(32000), .BAUD(1000)) baud_gen (
        .clk(clk),
        .rst(rst),
        .tick_16x(tick_16x),
        .tick_1x(tick_1x)
    );

    uart_tx tx_dut (
        .clk(clk),
        .rst(rst),
        .tx_start(tx_start),
        .tx_data(tx_data),
        .tick_1x(tick_1x),
        .tx_out(tx_out),
        .tx_busy(tx_busy)
    );

    uart_rx rx_dut (
        .clk(clk),
        .rst(rst),
        .rx_in(tx_out),
        .tick_16x(tick_16x),
        .rx_data(rx_data),
        .rx_done(rx_done),
        .rx_frame_err(rx_frame_err)
    );

    always @(posedge clk) begin
        #0.1;
        if (rx_frame_err && !rx_done) $fatal(1, "loopback framing error was not aligned with rx_done");
        if (rx_done) begin
            if (done_count == 0) first_data = rx_data;
            if (done_count == 1) second_data = rx_data;
            done_count = done_count + 1;
            if (rx_frame_err) error_count = error_count + 1;
        end
    end

    task send_byte;
        input [7:0] value;
        begin
            @(negedge clk);
            tx_data = value;
            tx_start = 1'b1;
            @(negedge clk);
            tx_start = 1'b0;
            while (tx_busy !== 1'b0) @(negedge clk);
        end
    endtask

    initial begin
        repeat (3) @(posedge clk);
        @(negedge clk);
        rst = 1'b0;

        send_byte(8'hA5);
        send_byte(8'h3C);
        repeat (4) @(posedge clk);
        #0.2;
        if (done_count != 2) $fatal(1, "loopback did not receive two frames");
        if (first_data !== 8'hA5) $fatal(1, "first loopback byte was incorrect");
        if (second_data !== 8'h3C) $fatal(1, "second loopback byte was incorrect");
        if (error_count != 0) $fatal(1, "valid loopback frames reported framing errors");

        $display("PASS: tb_uart_loopback");
        $finish;
    end
endmodule
