`timescale 1ns/1ps

module tb_system_top;
    localparam IMG_W = 8;
    localparam IMG_H = 8;
    localparam N = IMG_W * IMG_H;
    localparam BIT_CYCLES = 32;
    localparam TO_CYCLES = 4000;

    reg clk;
    reg cpu_resetn;
    reg uart_tx_in;
    reg [7:0] sw;
    reg btnc;
    reg btnl;
    reg btnr;
    wire uart_rx_out;
    wire [7:0] led;
    reg [7:0] source_pixels [0:N-1];
    reg [7:0] expected_pixels [0:N-1];
    reg [7:0] saved_pixels [0:N-1];
    reg [15:0] histogram_ref [0:15];
    integer i;
    integer row;
    integer col;
    integer top_row;
    integer bottom_row;
    integer left_col;
    integer right_col;
    integer gx;
    integer gy;
    integer total;
    integer mean_value;
    integer byte_index;
    integer bin;
    integer pattern_id;
    integer expected_cycles;
    integer wait_cycle;
    integer local_index;
    reg [15:0] lfsr_value;
    reg feedback;
    reg [7:0] expected_value;
    reg [7:0] received_value;
    reg [7:0] operation;
    reg [7:0] parameter_value;
    reg saved_valid;

    always #5 clk = ~clk;

    fpga_img_accel_core #(
        .IMG_W(IMG_W), .IMG_H(IMG_H), .UART_CLK_HZ(3_686_400),
        .UART_BAUD(115_200), .TO_CYCLES(TO_CYCLES), .BTN_STABLE(4)
    ) dut (
        .clk(clk), .cpu_resetn(cpu_resetn), .uart_tx_in(uart_tx_in),
        .sw(sw), .btnc(btnc), .btnl(btnl), .btnr(btnr),
        .uart_rx_out(uart_rx_out), .led(led)
    );

    task send_uart_byte;
        input [7:0] value;
        integer bit_number;
        begin
            @(negedge clk);
            uart_tx_in = 1'b0;
            repeat (BIT_CYCLES) @(posedge clk);
            for (bit_number = 0; bit_number < 8; bit_number = bit_number + 1) begin
                uart_tx_in = value[bit_number];
                repeat (BIT_CYCLES) @(posedge clk);
            end
            uart_tx_in = 1'b1;
            repeat (BIT_CYCLES) @(posedge clk);
        end
    endtask

    task read_uart_byte;
        output [7:0] value;
        integer bit_number;
        begin
            @(negedge uart_rx_out);
            repeat (BIT_CYCLES/2) @(posedge clk);
            if (uart_rx_out !== 1'b0) begin
                $display("FAIL: UART response start bit was not low");
                $finish;
            end
            for (bit_number = 0; bit_number < 8; bit_number = bit_number + 1) begin
                repeat (BIT_CYCLES) @(posedge clk);
                value[bit_number] = uart_rx_out;
            end
            repeat (BIT_CYCLES) @(posedge clk);
            if (uart_rx_out !== 1'b1) begin
                $display("FAIL: UART response stop bit was not high");
                $finish;
            end
        end
    endtask

    task make_source;
        input integer selected_pattern;
        begin
            for (i = 0; i < N; i = i + 1) begin
                row = i / IMG_W;
                col = i % IMG_W;
                case (selected_pattern)
                    1: source_pixels[i] = 8'd200 + (i % 56);
                    2: source_pixels[i] = (((row / 2) + (col / 2)) % 2) ? 8'hFF : 8'h00;
                    3: source_pixels[i] = 8'd77;
                    4: source_pixels[i] = ((row == 3 && col == 3) || (row == 0 && col == 0)) ? 8'hFF : 8'h00;
                    5: begin
                        if (!saved_valid) begin
                            $display("FAIL: saved LFSR image is unavailable");
                            $finish;
                        end
                        source_pixels[i] = saved_pixels[i];
                    end
                    6: source_pixels[i] = 8'hFF;
                    default: source_pixels[i] = ((i * 37 + 19) ^ (i >> 1)) & 8'hFF;
                endcase
            end
        end
    endtask

    task calculate_expected;
        input [7:0] op;
        input [7:0] param;
        integer signed_offset;
        begin
            total = 0;
            for (i = 0; i < N; i = i + 1)
                total = total + source_pixels[i];
            mean_value = total / N;
            for (bin = 0; bin < 16; bin = bin + 1)
                histogram_ref[bin] = 16'd0;
            lfsr_value = 16'hACE1;

            for (i = 0; i < N; i = i + 1) begin
                row = i / IMG_W;
                col = i % IMG_W;
                case (op)
                    8'h01: expected_value = 8'hFF - source_pixels[i];
                    8'h02: begin
                        signed_offset = (param[7]) ? (param - 256) : param;
                        total = source_pixels[i] + signed_offset;
                        if (total < 0)
                            expected_value = 8'h00;
                        else if (total > 255)
                            expected_value = 8'hFF;
                        else
                            expected_value = total[7:0];
                    end
                    8'h03: expected_value = (source_pixels[i] >= param) ? 8'hFF : 8'h00;
                    8'h04: expected_value = (source_pixels[i] >= mean_value) ? 8'hFF : 8'h00;
                    8'h05, 8'h06: begin
                        top_row = (row == 0) ? 0 : row - 1;
                        bottom_row = (row == IMG_H - 1) ? IMG_H - 1 : row + 1;
                        left_col = (col == 0) ? 0 : col - 1;
                        right_col = (col == IMG_W - 1) ? IMG_W - 1 : col + 1;
                        if (op == 8'h05) begin
                            gx = source_pixels[top_row*IMG_W+right_col] +
                                 2*source_pixels[row*IMG_W+right_col] +
                                 source_pixels[bottom_row*IMG_W+right_col] -
                                 source_pixels[top_row*IMG_W+left_col] -
                                 2*source_pixels[row*IMG_W+left_col] -
                                 source_pixels[bottom_row*IMG_W+left_col];
                            gy = source_pixels[bottom_row*IMG_W+left_col] +
                                 2*source_pixels[bottom_row*IMG_W+col] +
                                 source_pixels[bottom_row*IMG_W+right_col] -
                                 source_pixels[top_row*IMG_W+left_col] -
                                 2*source_pixels[top_row*IMG_W+col] -
                                 source_pixels[top_row*IMG_W+right_col];
                            if (gx < 0) gx = -gx;
                            if (gy < 0) gy = -gy;
                            total = gx + gy;
                            if (total > 255) total = 255;
                            if (param != 0)
                                expected_value = (total >= param) ? 8'hFF : 8'h00;
                            else
                                expected_value = total[7:0];
                        end else begin
                            total = source_pixels[top_row*IMG_W+left_col] +
                                    source_pixels[top_row*IMG_W+col] +
                                    source_pixels[top_row*IMG_W+right_col] +
                                    source_pixels[row*IMG_W+left_col] +
                                    source_pixels[row*IMG_W+right_col] +
                                    source_pixels[bottom_row*IMG_W+left_col] +
                                    source_pixels[bottom_row*IMG_W+col] +
                                    source_pixels[bottom_row*IMG_W+right_col];
                            expected_value = total >> 3;
                        end
                    end
                    8'h07: begin
                        expected_value = source_pixels[i] ^ lfsr_value[7:0];
                        feedback = lfsr_value[15] ^ lfsr_value[13] ^ lfsr_value[12] ^ lfsr_value[10];
                        lfsr_value = {lfsr_value[14:0], feedback};
                    end
                    default: expected_value = source_pixels[i];
                endcase
                expected_pixels[i] = expected_value;
                histogram_ref[expected_value[7:4]] = histogram_ref[expected_value[7:4]] + 1'b1;
            end
            if (op == 8'h05 || op == 8'h06)
                expected_cycles = 15*N + 1;
            else if (op == 8'h04)
                expected_cycles = 10*N + 1;
            else
                expected_cycles = 7*N + 1;
        end
    endtask

    task read_response;
        integer response_index;
        integer hist_bin;
        reg [31:0] cycles_value;
        begin
            cycles_value = expected_cycles;
            for (response_index = 0; response_index < N + 36; response_index = response_index + 1) begin
                read_uart_byte(received_value);
                if (response_index < N)
                    expected_value = expected_pixels[response_index];
                else if (response_index < N + 32) begin
                    hist_bin = (response_index - N) / 2;
                    if (((response_index - N) % 2) == 0)
                        expected_value = histogram_ref[hist_bin][15:8];
                    else
                        expected_value = histogram_ref[hist_bin][7:0];
                end else if (response_index == N + 32)
                    expected_value = cycles_value[31:24];
                else if (response_index == N + 33)
                    expected_value = cycles_value[23:16];
                else if (response_index == N + 34)
                    expected_value = cycles_value[15:8];
                else
                    expected_value = cycles_value[7:0];
                if (received_value !== expected_value) begin
                    $display("FAIL: command %02h response byte %0d expected %02h got %02h", operation, response_index, expected_value, received_value);
                    $finish;
                end
            end
            wait (dut.busy == 1'b0);
            @(posedge clk);
        end
    endtask

    task run_case;
        input [7:0] op;
        input [7:0] param;
        input integer selected_pattern;
        begin
            operation = op;
            parameter_value = param;
            make_source(selected_pattern);
            calculate_expected(op, param);
            send_uart_byte(op);
            send_uart_byte(param);
            for (local_index = 0; local_index < N; local_index = local_index + 1)
                send_uart_byte(source_pixels[local_index]);
            read_response;
            if (dut.err_frame || dut.err_to || dut.err_cmd !== (op == 8'h55)) begin
                $display("FAIL: status flags after command %02h", op);
                $finish;
            end
            if (op == 8'h07 && selected_pattern == 0) begin
                for (local_index = 0; local_index < N; local_index = local_index + 1)
                    saved_pixels[local_index] = expected_pixels[local_index];
                saved_valid = 1'b1;
            end
        end
    endtask

    initial begin
        clk = 1'b0;
        cpu_resetn = 1'b0;
        uart_tx_in = 1'b1;
        sw = 8'd0;
        btnc = 1'b0;
        btnl = 1'b0;
        btnr = 1'b0;
        saved_valid = 1'b0;
        repeat (5) @(posedge clk);
        @(negedge clk);
        cpu_resetn = 1'b1;
        repeat (5) @(posedge clk);

        run_case(8'h01, 8'h00, 0);
        run_case(8'h02, 8'h32, 0);
        run_case(8'h02, 8'h9C, 0);
        run_case(8'h02, 8'h7F, 1);
        run_case(8'h03, 8'h80, 0);
        run_case(8'h04, 8'h00, 0);
        run_case(8'h05, 8'h00, 0);
        run_case(8'h05, 8'h64, 2);
        run_case(8'h05, 8'h00, 4);
        run_case(8'h06, 8'h00, 0);
        run_case(8'h06, 8'h00, 3);
        run_case(8'h07, 8'h00, 0);
        run_case(8'h07, 8'h00, 5);
        run_case(8'h08, 8'h00, 0);
        run_case(8'h55, 8'h00, 0);
        run_case(8'h04, 8'h00, 6);

        send_uart_byte(8'h01);
        send_uart_byte(8'h00);
        for (local_index = 0; local_index < 10; local_index = local_index + 1)
            send_uart_byte(local_index * 9);
        repeat (TO_CYCLES + 20) @(posedge clk);
        if (!dut.err_to || dut.busy) begin
            $display("FAIL: receive timeout did not return the controller to idle");
            $finish;
        end
        run_case(8'h01, 8'h00, 0);

        operation = 8'h05;
        parameter_value = 8'h00;
        make_source(0);
        calculate_expected(operation, parameter_value);
        sw = 8'h84;
        repeat (4) @(posedge clk);
        @(negedge clk);
        btnc = 1'b1;
        repeat (12) @(posedge clk);
        @(negedge clk);
        btnc = 1'b0;
        read_response;
        if (dut.err_frame || dut.err_to || dut.err_cmd) begin
            $display("FAIL: status flags after local run");
            $finish;
        end

        $display("PASS: tb_system_top");
        $finish;
    end
endmodule
