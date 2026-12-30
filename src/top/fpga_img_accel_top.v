module fpga_img_accel_top (
    input wire sysclk_p,
    input wire sysclk_n,
    input wire cpu_resetn,
    input wire uart_tx_in,
    input wire [7:0] sw,
    input wire btnc,
    input wire btnd,
    input wire btnl,
    input wire btnr,
    input wire btnu,
    output wire uart_rx_out,
    output wire [7:0] led
);
    wire clk;

    clk_genesys2 board_clock (
        .sysclk_p(sysclk_p), .sysclk_n(sysclk_n), .clk(clk)
    );

    fpga_img_accel_core #(
        .IMG_W(64),
        .IMG_H(64),
        .UART_CLK_HZ(200_000_000),
        .UART_BAUD(115_200),
        .TO_CYCLES(20_000_000),
        .BTN_STABLE(2_000_000)
    ) processor (
        .clk(clk), .cpu_resetn(cpu_resetn), .uart_tx_in(uart_tx_in),
        .sw(sw), .btnc(btnc), .btnl(btnl), .btnr(btnr),
        .uart_rx_out(uart_rx_out), .led(led)
    );
endmodule
