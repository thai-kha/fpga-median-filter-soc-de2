module line_buffer #(
    parameter MAX_WIDTH = 1024
)(
    input             clk,
    input  [10:0]     col_addr,
    input  [7:0]      pixel_in,
    input             we,
    output [7:0]      row0_out,
    output [7:0]      row1_out
);

    reg [7:0] buf0 [0:MAX_WIDTH-1];
    reg [7:0] buf1 [0:MAX_WIDTH-1];

    always @(posedge clk) begin
        if (we) begin
            buf1[col_addr] <= buf0[col_addr];
            buf0[col_addr] <= pixel_in;
        end
    end

    assign row0_out = buf0[col_addr];
    assign row1_out = buf1[col_addr];

endmodule
