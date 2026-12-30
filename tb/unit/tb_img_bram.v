`timescale 1ns/1ps

module tb_img_bram;
    reg clk = 1'b0;
    reg we = 1'b0;
    reg [2:0] addr = 3'b000;
    reg [7:0] din = 8'h00;
    wire [7:0] dout;

    always #5 clk = ~clk;

    img_bram #(.AW(3)) dut (
        .clk(clk),
        .we(we),
        .addr(addr),
        .din(din),
        .dout(dout)
    );

    task step;
        begin
            @(posedge clk);
            #1;
        end
    endtask

    initial begin
        addr = 3'd3;
        din = 8'hA5;
        we = 1'b1;
        step();

        we = 1'b0;
        addr = 3'd3;
        step();
        if (dout !== 8'hA5) $fatal(1, "stored value was not returned on the read clock");

        we = 1'b1;
        din = 8'h3C;
        step();
        if (dout !== 8'hA5) $fatal(1, "same-address read/write was not read-first");

        we = 1'b0;
        step();
        if (dout !== 8'h3C) $fatal(1, "new value was not visible on the following read");

        addr = 3'd6;
        din = 8'h72;
        we = 1'b1;
        step();
        we = 1'b0;
        step();
        if (dout !== 8'h72) $fatal(1, "parameterized address did not store and return data");

        $display("PASS: tb_img_bram");
        $finish;
    end
endmodule
