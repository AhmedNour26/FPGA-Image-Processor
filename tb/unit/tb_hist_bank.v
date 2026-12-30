`timescale 1ns/1ps

module tb_hist_bank;
    reg clk = 1'b0;
    reg rst = 1'b1;
    reg hist_clr = 1'b0;
    reg hist_we = 1'b0;
    reg [7:0] pix_in = 8'h00;
    reg [3:0] rd_idx = 4'h0;
    wire [6:0] rd_data;
    integer index;

    always #5 clk = ~clk;

    hist_bank #(.BIN_W(7)) dut (
        .clk(clk),
        .rst(rst),
        .hist_clr(hist_clr),
        .hist_we(hist_we),
        .pix_in(pix_in),
        .rd_idx(rd_idx),
        .rd_data(rd_data)
    );

    task step;
        begin
            @(posedge clk);
            #1;
        end
    endtask

    initial begin
        step();
        step();
        rst = 1'b0;

        for (index = 0; index < 16; index = index + 1) begin
            rd_idx = index[3:0];
            pix_in = {index[3:0], 4'hA};
            hist_we = 1'b1;
            step();
            hist_we = 1'b0;
            #1;
            if (rd_data !== 7'd1) $fatal(1, "bin %0d did not increment", index);
        end

        pix_in = 8'h5F;
        hist_we = 1'b1;
        repeat (8) step();
        hist_we = 1'b0;
        rd_idx = 4'd5;
        #1;
        if (rd_data !== 7'd9) $fatal(1, "consecutive same-bin updates were lost");

        rd_idx = 4'd6;
        #1;
        if (rd_data !== 7'd1) $fatal(1, "combinational read index did not select bin 6");

        pix_in = 8'h5F;
        hist_clr = 1'b1;
        hist_we = 1'b1;
        step();
        hist_clr = 1'b0;
        hist_we = 1'b0;
        for (index = 0; index < 16; index = index + 1) begin
            rd_idx = index[3:0];
            #1;
            if (rd_data !== 7'd0) $fatal(1, "clear priority failed for bin %0d", index);
        end

        pix_in = 8'h7F;
        hist_we = 1'b1;
        repeat (64) step();
        hist_we = 1'b0;
        rd_idx = 4'd7;
        #1;
        if (rd_data !== 7'd64) $fatal(1, "maximum 8x8 bin count was incorrect");

        $display("PASS: tb_hist_bank");
        $finish;
    end
endmodule
