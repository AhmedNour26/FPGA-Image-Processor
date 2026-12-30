module uart_rx (
    input clk,
    input rst,
    input rx_in,
    input tick_16x,
    output reg [7:0] rx_data,
    output reg rx_done,
    output reg rx_frame_err
);
    localparam RX_IDLE = 2'd0;
    localparam RX_START = 2'd1;
    localparam RX_DATA = 2'd2;
    localparam RX_STOP = 2'd3;

    reg [1:0] state;
    reg [3:0] tick_count;
    reg [2:0] bit_count; 
    reg [7:0] shift_reg;
    reg rx_meta;
    reg rx_sync;

    always @(posedge clk) begin
        if (rst) begin
            rx_meta <= 1'b1;
            rx_sync <= 1'b1;
        end else begin
            rx_meta <= rx_in;
            rx_sync <= rx_meta;
        end
    end

    always @(posedge clk) begin
        if (rst) begin
            state <= RX_IDLE;
            tick_count <= 4'd0;
            bit_count <= 3'd0;
            shift_reg <= 8'd0;
            rx_data <= 8'd0;
            rx_done <= 1'b0;
            rx_frame_err <= 1'b0;
        end else begin
            rx_done <= 1'b0;
            rx_frame_err <= 1'b0;
            case (state)
                RX_IDLE: begin
                    tick_count <= 4'd0;
                    bit_count <= 3'd0;
                    if (!rx_sync) state <= RX_START;
                end
                RX_START: begin
                    if (tick_16x) begin
                        if (tick_count == 4'd7) begin
                            tick_count <= 4'd0;
                            if (!rx_sync)
                                state <= RX_DATA;
                            else
                                state <= RX_IDLE;
                        end else begin
                            tick_count <= tick_count + 1'b1;
                        end
                    end
                end
                RX_DATA: begin
                    if (tick_16x) begin
                        if (tick_count == 4'd15) begin
                            tick_count <= 4'd0;
                            shift_reg <= {rx_sync, shift_reg[7:1]};
                            if (bit_count == 3'd7) begin
                                bit_count <= 3'd0;
                                state <= RX_STOP;
                            end else begin
                                bit_count <= bit_count + 1'b1;
                            end
                        end else begin
                            tick_count <= tick_count + 1'b1;
                        end
                    end
                end
                RX_STOP: begin
                    if (tick_16x) begin
                        if (tick_count == 4'd15) begin
                            tick_count <= 4'd0;
                            rx_data <= shift_reg;
                            rx_done <= 1'b1;
                            rx_frame_err <= ~rx_sync;
                            state <= RX_IDLE;
                        end else begin
                            tick_count <= tick_count + 1'b1;
                        end
                    end
                end
                default: begin
                    state <= RX_IDLE;
                    tick_count <= 4'd0;
                    bit_count <= 3'd0;
                end
            endcase
        end
    end
endmodule
