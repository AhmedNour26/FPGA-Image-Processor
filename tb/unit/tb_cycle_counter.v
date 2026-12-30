`timescale 1ns/1ps

module tb_cycle_counter;
    reg clk = 1'b0;
    reg rst = 1'b1;
    reg cyc_clr = 1'b0;
    reg cyc_en = 1'b0;
    wire [31:0] cycle_count;

    always #5 clk = ~clk;

    cycle_counter dut (
        .clk(clk),
        .rst(rst),
        .cyc_clr(cyc_clr),
        .cyc_en(cyc_en),
        .cycle_count(cycle_count)
    );

    task step;
        begin
            @(posedge clk);
            #1;
        end
    endtask

    initial begin
        step();
        if (cycle_count !== 32'd0) $fatal(1, "reset did not clear the counter");
        rst = 1'b0;

        cyc_en = 1'b1;
        repeat (5) step();
        if (cycle_count !== 32'd5) $fatal(1, "counter did not increment for five enables");

        cyc_en = 1'b0;
        repeat (3) step();
        if (cycle_count !== 32'd5) $fatal(1, "counter changed while disabled");

        cyc_en = 1'b1;
        cyc_clr = 1'b1;
        step();
        if (cycle_count !== 32'd0) $fatal(1, "clear did not take priority over enable");

        cyc_clr = 1'b0;
        repeat (3) step();
        if (cycle_count !== 32'd3) $fatal(1, "counter did not resume after clear");

        cyc_en = 1'b0;
        cyc_clr = 1'b1;
        step();
        if (cycle_count !== 32'd0) $fatal(1, "clear did not work while counting was disabled");

        $display("PASS: tb_cycle_counter");
        $finish;
    end
endmodule
