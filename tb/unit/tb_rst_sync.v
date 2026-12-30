`timescale 1ns/1ps

module tb_rst_sync;
    reg clk = 1'b0;
    reg cpu_resetn = 1'b0;
    wire rst;

    always #5 clk = ~clk;

    rst_sync dut (
        .clk(clk),
        .cpu_resetn(cpu_resetn),
        .rst(rst)
    );

    initial begin
        repeat (3) @(posedge clk);
        #1;
        if (rst !== 1'b1) $fatal(1, "reset did not assert after synchronization");

        cpu_resetn = 1'b1;
        @(posedge clk);
        #1;
        if (rst !== 1'b1) $fatal(1, "reset released too early");
        @(posedge clk);
        #1;
        if (rst !== 1'b0) $fatal(1, "reset did not release after two clocks");

        $display("PASS: tb_rst_sync");
        $finish;
    end
endmodule
