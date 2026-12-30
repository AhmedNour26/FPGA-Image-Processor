`timescale 1ns/1ps

module tb_uart_tx;
    reg clk = 1'b0;
    reg rst = 1'b1;
    reg tx_start = 1'b0;
    reg [7:0] tx_data = 8'd0;
    reg tick_1x = 1'b0;
    wire tx_out;
    wire tx_busy;
    reg [7:0] expected_data;
    integer bit_index;

    always #5 clk = ~clk;

    uart_tx dut (
        .clk(clk),
        .rst(rst),
        .tx_start(tx_start),
        .tx_data(tx_data),
        .tick_1x(tick_1x),
        .tx_out(tx_out),
        .tx_busy(tx_busy)
    );

    task pulse_tick;
        begin
            @(negedge clk);
            tick_1x = 1'b1;
            @(posedge clk);
            #1;
            tick_1x = 1'b0;
        end
    endtask

    initial begin
        @(posedge clk);
        #1;
        if (tx_busy !== 1'b0 || tx_out !== 1'b1) $fatal(1, "reset idle outputs were incorrect");

        @(negedge clk);
        rst = 1'b0;
        tx_data = 8'h25;
        expected_data = 8'h25;
        tx_start = 1'b1;
        if (tx_busy !== 1'b0) $fatal(1, "busy rose before tx_start was sampled");
        @(posedge clk);
        #1;
        tx_start = 1'b0;
        tx_data = 8'h3C;
        if (tx_busy !== 1'b1) $fatal(1, "busy did not rise after tx_start was sampled");
        if (tx_out !== 1'b1) $fatal(1, "idle line was not high before the start tick");

        pulse_tick();
        if (tx_out !== 1'b0 || tx_busy !== 1'b1) $fatal(1, "start bit timing was incorrect");

        for (bit_index = 0; bit_index < 8; bit_index = bit_index + 1) begin
            pulse_tick();
            if (tx_out !== expected_data[bit_index])
                $fatal(1, "data bit %0d was sent incorrectly", bit_index);
            if (tx_busy !== 1'b1) $fatal(1, "busy fell before the stop bit finished");
        end

        if (tx_out !== 1'b0) $fatal(1, "test data did not end with a low data bit");
        pulse_tick();
        if (tx_out !== 1'b1 || tx_busy !== 1'b1) $fatal(1, "ninth data tick did not drive the stop bit");
        pulse_tick();
        if (tx_out !== 1'b1 || tx_busy !== 1'b0) $fatal(1, "busy did not fall after the stop bit");

        $display("PASS: tb_uart_tx");
        $finish;
    end
endmodule
