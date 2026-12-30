`timescale 1ns/1ps

module tb_sw_sync;
    reg clk = 1'b0;
    reg rst = 1'b1;
    reg [7:0] sw_in = 8'h00;
    wire [7:0] sw_out;

    always #5 clk = ~clk;

    sw_sync #(.W(8)) dut (
        .clk(clk),
        .rst(rst),
        .sw_in(sw_in),
        .sw_sync(sw_out)
    );

    initial begin
        repeat (2) @(posedge clk);
        #1;
        if (sw_out !== 8'h00) $fatal(1, "reset output was not zero");

        rst = 1'b0;
        sw_in = 8'hA5;
        @(posedge clk);
        #1;
        if (sw_out !== 8'h00) $fatal(1, "switch bypassed first synchronizer stage");
        @(posedge clk);
        #1;
        if (sw_out !== 8'hA5) $fatal(1, "switch did not appear after two clocks");

        sw_in = 8'h3C;
        @(posedge clk);
        #1;
        if (sw_out !== 8'hA5) $fatal(1, "new switch value appeared too early");
        @(posedge clk);
        #1;
        if (sw_out !== 8'h3C) $fatal(1, "new switch value did not synchronize");

        $display("PASS: tb_sw_sync");
        $finish;
    end
endmodule
