module clk_genesys2 (
    input wire sysclk_p,
    input wire sysclk_n,
    output wire clk
);
    wire clk_ibuf;

    IBUFDS #(
        .DIFF_TERM("FALSE"),
        .IBUF_LOW_PWR("FALSE")
    ) differential_clock_input (
        .I(sysclk_p),
        .IB(sysclk_n),
        .O(clk_ibuf)
    );

    BUFG global_clock_buffer (
        .I(clk_ibuf),
        .O(clk)
    );
endmodule
