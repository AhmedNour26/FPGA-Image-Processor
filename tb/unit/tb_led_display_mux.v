`timescale 1ns/1ps

module tb_led_display_mux;
    reg clk;
    reg rst;
    reg page_prev;
    reg page_next;
    reg [3:0] led_state;
    reg [3:0] cmd;
    reg busy;
    reg err_frame;
    reg err_to;
    reg err_cmd;
    reg sw7;
    reg img_valid;
    reg [31:0] cycle_count;
    wire [7:0] led;
    integer i;

    always #5 clk = ~clk;

    led_display_mux dut (
        .clk(clk), .rst(rst), .page_prev(page_prev), .page_next(page_next),
        .led_state(led_state), .cmd(cmd), .busy(busy), .err_frame(err_frame),
        .err_to(err_to), .err_cmd(err_cmd), .sw7(sw7), .img_valid(img_valid),
        .cycle_count(cycle_count), .led(led)
    );

    task check_led;
        input [7:0] expected;
        begin
            #1;
            if (led !== expected) begin
                $display("FAIL: LED expected %02h got %02h", expected, led);
                $finish;
            end
        end
    endtask

    task next_page;
        begin
            @(negedge clk);
            page_next = 1'b1;
            @(negedge clk);
            page_next = 1'b0;
            #1;
        end
    endtask

    initial begin
        clk = 1'b0;
        rst = 1'b1;
        page_prev = 1'b0;
        page_next = 1'b0;
        led_state = 4'hA;
        cmd = 4'h5;
        busy = 1'b1;
        err_frame = 1'b0;
        err_to = 1'b1;
        err_cmd = 1'b0;
        sw7 = 1'b1;
        img_valid = 1'b1;
        cycle_count = 32'h12_34_56_78;

        repeat (2) @(posedge clk);
        @(negedge clk);
        rst = 1'b0;
        check_led(8'hFA);

        next_page;
        check_led(8'h45);
        next_page;
        check_led(8'h12);
        next_page;
        check_led(8'h34);
        next_page;
        check_led(8'h56);
        next_page;
        check_led(8'h78);
        next_page;
        check_led(8'hFA);

        @(negedge clk);
        page_prev = 1'b1;
        @(negedge clk);
        page_prev = 1'b0;
        check_led(8'h78);

        $display("PASS: tb_led_display_mux");
        $finish;
    end
endmodule
