module sliding_window #(
    parameter MAX_WIDTH = 1024
)(
    input             clk,
    input             rst_n,
    input  [10:0]     img_width,
    input  [10:0]     img_height,
    input  [10:0]     col_cnt,
    input  [10:0]     row_cnt,
    input  [7:0]      pixel_in,
    input             pixel_valid,

    output reg [7:0]  p00, p01, p02,
    output reg [7:0]  p10, p11, p12,
    output reg [7:0]  p20, p21, p22,
    output reg        window_valid
);

    wire [7:0] bram_r1, bram_r2;

    line_buffer #(.MAX_WIDTH(MAX_WIDTH)) u_lb (
        .clk      (clk),
        .col_addr (col_cnt),
        .pixel_in (pixel_in),
        .we       (pixel_valid),
        .row0_out (bram_r1),
        .row1_out (bram_r2)
    );

    // 2-tap shift registers per row
    reg [7:0] sr_r0_0, sr_r0_1;
    reg [7:0] sr_r1_0, sr_r1_1;
    reg [7:0] sr_r2_0, sr_r2_1;

    // Border flags based on window center position (col_cnt-1, row_cnt-1)
    wire no_left   = (col_cnt < 11'd2);
    wire no_center_col = (col_cnt == 11'd0);
    wire no_top    = (row_cnt < 11'd2);
    wire no_center_row = (row_cnt == 11'd0);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sr_r0_0 <= 8'd0; sr_r0_1 <= 8'd0;
            sr_r1_0 <= 8'd0; sr_r1_1 <= 8'd0;
            sr_r2_0 <= 8'd0; sr_r2_1 <= 8'd0;
            p00 <= 8'd0; p01 <= 8'd0; p02 <= 8'd0;
            p10 <= 8'd0; p11 <= 8'd0; p12 <= 8'd0;
            p20 <= 8'd0; p21 <= 8'd0; p22 <= 8'd0;
            window_valid <= 1'b0;
        end else if (pixel_valid) begin

            // Shift registers: [0] = col-1, [1] = col-2 (old values used as outputs below)
            sr_r0_1 <= sr_r0_0;  sr_r0_0 <= pixel_in;
            sr_r1_1 <= sr_r1_0;  sr_r1_0 <= bram_r1;
            sr_r2_1 <= sr_r2_0;  sr_r2_0 <= bram_r2;

            // Row 0 = current row (row_cnt): col-2, col-1, col
            p00 <= no_left       ? 8'd0 : sr_r0_1;
            p01 <= no_center_col ? 8'd0 : sr_r0_0;
            p02 <= pixel_in;

            // Row 1 = row_cnt-1: col-2, col-1, col
            // bram_r1 is buf0[col_cnt] read BEFORE write = value from row_cnt-1
            p10 <= (no_left       || no_center_row) ? 8'd0 : sr_r1_1;
            p11 <= (no_center_col || no_center_row) ? 8'd0 : sr_r1_0;
            p12 <= no_center_row                    ? 8'd0 : bram_r1;

            // Row 2 = row_cnt-2: col-2, col-1, col
            p20 <= (no_left       || no_top) ? 8'd0 : sr_r2_1;
            p21 <= (no_center_col || no_top) ? 8'd0 : sr_r2_0;
            p22 <= no_top                    ? 8'd0 : bram_r2;

            window_valid <= 1'b1;
        end else begin
            window_valid <= 1'b0;
        end
    end

endmodule
