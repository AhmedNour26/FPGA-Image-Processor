module uart_tx (
    input clk,
    input rst,
    input tx_start,
    input [7:0] tx_data,
    input tick_1x,
    output reg tx_out,
    output tx_busy
);
    localparam TX_IDLE = 2'd0;
    localparam TX_START = 2'd1;
    localparam TX_DATA = 2'd2;
    localparam TX_STOP = 2'd3;

    reg [1:0] state;
    reg [7:0] shift_reg;
    reg [3:0] bit_count;

    assign tx_busy = (state != TX_IDLE);

    always @(posedge clk) begin
        if (rst) begin
            state <= TX_IDLE;
            shift_reg <= 8'hFF;
            bit_count <= 4'd0;
            tx_out <= 1'b1;
        end else begin
            case (state)
                TX_IDLE: begin
                    tx_out <= 1'b1;
                    bit_count <= 4'd0;
                    if (tx_start) begin
                        shift_reg <= tx_data;
                        state <= TX_START;
                    end
                end
                TX_START: begin
                    if (tick_1x) begin
                        tx_out <= 1'b0;
                        bit_count <= 4'd0;
                        state <= TX_DATA;
                    end
                end
                TX_DATA: begin
                    if (tick_1x) begin
                        tx_out <= shift_reg[0];
                        shift_reg <= {1'b1, shift_reg[7:1]};
                        if (bit_count == 4'd8) begin
                            bit_count <= 4'd0;
                            state <= TX_STOP;
                        end else begin
                            bit_count <= bit_count + 1'b1;
                        end
                    end
                end
                TX_STOP: begin
                    if (tick_1x) begin
                        tx_out <= 1'b1;
                        state <= TX_IDLE;
                    end
                end
                default: begin
                    state <= TX_IDLE;
                    tx_out <= 1'b1;
                    bit_count <= 4'd0;
                end
            endcase
        end
    end
endmodule
