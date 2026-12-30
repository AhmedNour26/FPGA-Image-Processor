module box_blur_unit (
    input clk,
    input en,
    input [7:0] p0,
    input [7:0] p1,
    input [7:0] p2,
    input [7:0] p3,
    input [7:0] p4,
    input [7:0] p5,
    input [7:0] p6,
    input [7:0] p7,
    input [7:0] p8,
    output reg [7:0] blur_out
);
    reg [8:0] q0;
    reg [8:0] q1;
    reg [8:0] q2;
    reg [8:0] q3;
    reg [10:0] sum8;

    always @(posedge clk) begin
        if (en) begin
            q0 <= {1'b0, p0} + {1'b0, p1};
            q1 <= {1'b0, p2} + {1'b0, p3};
            q2 <= {1'b0, p5} + {1'b0, p6};
            q3 <= {1'b0, p7} + {1'b0, p8};
            sum8 <= {2'b00, q0} + {2'b00, q1} + {2'b00, q2} + {2'b00, q3};
            blur_out <= sum8[10:3];
        end
    end
endmodule
