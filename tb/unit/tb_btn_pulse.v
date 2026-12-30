`timescale 1ns/1ps

module tb_btn_pulse;
    reg clk = 1'b0;
    reg rst = 1'b1;
    reg btn = 1'b0;
    wire pulse;
    integer pulse_count = 0;

    always #5 clk = ~clk;

    btn_pulse #(.STABLE(3)) dut (
        .clk(clk),
        .rst(rst),
        .btn(btn),
        .pulse(pulse)
    );

    always @(posedge clk) begin
        #1;
        if (pulse === 1'b1) pulse_count = pulse_count + 1;
    end

    task wait_cycles;
        input integer cycles;
        integer index;
        begin
            for (index = 0; index < cycles; index = index + 1) begin
                @(posedge clk);
                #2;
            end
        end
    endtask

    initial begin
        wait_cycles(2);
        rst = 1'b0;
        btn = 1'b1;
        wait_cycles(10);
        if (pulse_count != 1) $fatal(1, "press did not produce one pulse");

        btn = 1'b0;
        wait_cycles(1);
        btn = 1'b1;
        wait_cycles(8);
        if (pulse_count != 1) $fatal(1, "short bounce produced another pulse");

        btn = 1'b0;
        wait_cycles(10);
        if (pulse_count != 1) $fatal(1, "release produced a pulse");

        btn = 1'b1;
        wait_cycles(10);
        if (pulse_count != 2) $fatal(1, "second press did not produce one pulse");

        $display("PASS: tb_btn_pulse");
        $finish;
    end
endmodule
