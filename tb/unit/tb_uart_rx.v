`timescale 1ns/1ps

module tb_uart_rx;
    reg clk = 1'b0;
    reg rst = 1'b1;
    reg rx_in = 1'b1;
    wire tick_16x;
    wire tick_1x;
    wire [7:0] rx_data;
    wire rx_done;
    wire rx_frame_err;
    integer done_count = 0;
    integer error_count = 0;
    reg [7:0] last_data = 8'd0;
    reg last_frame_err = 1'b0;
    integer bit_index;

    always #0.25 clk = ~clk;

    uart_baud_gen #(.CLK_HZ(32000), .BAUD(1000)) baud_gen (
        .clk(clk),
        .rst(rst),
        .tick_16x(tick_16x),
        .tick_1x(tick_1x)
    );

    uart_rx dut (
        .clk(clk),
        .rst(rst),
        .rx_in(rx_in),
        .tick_16x(tick_16x),
        .rx_data(rx_data),
        .rx_done(rx_done),
        .rx_frame_err(rx_frame_err)
    );

    always @(posedge clk) begin
        #0.1;
        if (rx_frame_err && !rx_done) $fatal(1, "frame error was not aligned with rx_done");
        if (rx_done) begin
            done_count = done_count + 1;
            last_data = rx_data;
            last_frame_err = rx_frame_err;
            if (rx_frame_err) error_count = error_count + 1;
        end
    end

    task hold_bit;
        input bit_value;
        integer clock_count;
        begin
            rx_in = bit_value;
            for (clock_count = 0; clock_count < 32; clock_count = clock_count + 1)
                @(negedge clk);
        end
    endtask

    task send_frame;
        input [7:0] value;
        input stop_value;
        begin
            hold_bit(1'b0);
            for (bit_index = 0; bit_index < 8; bit_index = bit_index + 1)
                hold_bit(value[bit_index]);
            hold_bit(stop_value);
        end
    endtask

    initial begin
        repeat (3) @(posedge clk);
        @(negedge clk);
        rst = 1'b0;
        rx_in = 1'b1;

        rx_in = 1'b0;
        repeat (8) @(negedge clk);
        rx_in = 1'b1;
        repeat (40) @(negedge clk);
        if (done_count != 0) $fatal(1, "false start produced a received byte");

        send_frame(8'hA5, 1'b1);
        repeat (4) @(posedge clk);
        #0.2;
        if (done_count != 1) $fatal(1, "first valid frame was not received once");
        if (last_data !== 8'hA5) $fatal(1, "first received byte was incorrect");
        if (last_frame_err !== 1'b0) $fatal(1, "valid stop bit was reported as a framing error");

        send_frame(8'h3C, 1'b1);
        repeat (4) @(posedge clk);
        #0.2;
        if (done_count != 2) $fatal(1, "back-to-back frame was not received once");
        if (last_data !== 8'h3C) $fatal(1, "back-to-back received byte was incorrect");

        send_frame(8'h96, 1'b0);
        rx_in = 1'b1;
        repeat (64) @(negedge clk);
        if (done_count != 3) $fatal(1, "framing-error byte was not accepted once");
        if (last_data !== 8'h96) $fatal(1, "framing-error byte data was not accepted");
        if (last_frame_err !== 1'b1 || error_count != 1)
            $fatal(1, "bad stop bit did not produce one framing error");

        $display("PASS: tb_uart_rx");
        $finish;
    end
endmodule
