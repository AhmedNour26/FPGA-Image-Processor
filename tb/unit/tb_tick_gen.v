`timescale 1ns/1ps

module tb_tick_gen;
    reg clk = 1'b0;
    reg rst = 1'b1;
    wire tick;
    integer cycle;

    always #5 clk = ~clk;

    tick_gen #(.DIV(4)) dut (
        .clk(clk),
        .rst(rst),
        .tick(tick)
    );

    initial begin
        @(posedge clk);
        #1;
        if (tick !== 1'b0) $fatal(1, "tick was high during reset");
        rst = 1'b0;

        for (cycle = 1; cycle <= 8; cycle = cycle + 1) begin
            @(posedge clk);
            #1;
            if ((cycle % 4) == 0) begin
                if (tick !== 1'b1) $fatal(1, "missing tick at cycle %0d", cycle);
            end else if (tick !== 1'b0) begin
                $fatal(1, "unexpected tick at cycle %0d", cycle);
            end
        end

        $display("PASS: tb_tick_gen");
        $finish;
    end
endmodule
