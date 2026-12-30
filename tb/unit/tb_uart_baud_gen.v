`timescale 1ns/1ps

module tb_uart_baud_gen;
    reg clk = 1'b0;
    reg rst = 1'b1;
    wire tick_16x_sim;
    wire tick_1x_sim;
    wire tick_16x_hw;
    wire tick_1x_hw;
    integer cycle;
    integer sim16_count;
    integer sim1_count;
    integer hw16_count;
    reg expected_sim16;
    reg expected_sim1;
    reg expected_hw16;

    always #1 clk = ~clk;

    uart_baud_gen #(.CLK_HZ(32000), .BAUD(1000)) sim_dut (
        .clk(clk),
        .rst(rst),
        .tick_16x(tick_16x_sim),
        .tick_1x(tick_1x_sim)
    );

    uart_baud_gen hw_dut (
        .clk(clk),
        .rst(rst),
        .tick_16x(tick_16x_hw),
        .tick_1x(tick_1x_hw)
    );

    initial begin
        sim16_count = 0;
        sim1_count = 0;
        hw16_count = 0;
        @(posedge clk);
        #0.1;
        rst = 1'b0;

        for (cycle = 1; cycle <= 220; cycle = cycle + 1) begin
            @(posedge clk);
            #0.1;
            expected_sim16 = (cycle % 2) == 0;
            expected_sim1 = (cycle >= 33) && (((cycle - 33) % 32) == 0);
            expected_hw16 = (cycle == 109) || (cycle == 218);

            if (tick_16x_sim !== expected_sim16)
                $fatal(1, "simulation 16x tick timing was wrong at cycle %0d", cycle);
            if (tick_1x_sim !== expected_sim1)
                $fatal(1, "simulation 1x tick timing was wrong at cycle %0d", cycle);
            if (tick_16x_hw !== expected_hw16)
                $fatal(1, "hardware 16x tick timing was wrong at cycle %0d", cycle);
            if (tick_1x_hw !== 1'b0)
                $fatal(1, "hardware 1x tick occurred before one full baud interval");

            if (tick_16x_sim) sim16_count = sim16_count + 1;
            if (tick_1x_sim) sim1_count = sim1_count + 1;
            if (tick_16x_hw) hw16_count = hw16_count + 1;
        end

        if (sim16_count != 110) $fatal(1, "simulation 16x pulse count was incorrect");
        if (sim1_count != 6) $fatal(1, "simulation 1x pulse count was incorrect");
        if (hw16_count != 2) $fatal(1, "hardware 16x pulse count was incorrect");

        $display("PASS: tb_uart_baud_gen");
        $finish;
    end
endmodule
