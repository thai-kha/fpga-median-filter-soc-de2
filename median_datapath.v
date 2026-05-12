module median_datapath #(
    parameter MAX_WIDTH = 1024
)(
    input             clk,
    input             rst_n,
    input  [10:0]     img_width,
    input  [10:0]     img_height,
    input  [10:0]     col_cnt,
    input  [10:0]     row_cnt,
    input  [7:0]      in_pixel,
    input             pixel_valid,
    output reg [7:0]  out_pixel,
    output reg        out_valid
);

    wire [7:0] p00, p01, p02;
    wire [7:0] p10, p11, p12;
    wire [7:0] p20, p21, p22;
    wire       window_valid;

    sliding_window #(.MAX_WIDTH(MAX_WIDTH)) u_win (
        .clk        (clk),
        .rst_n      (rst_n),
        .img_width  (img_width),
        .img_height (img_height),
        .col_cnt    (col_cnt),
        .row_cnt    (row_cnt),
        .pixel_in   (in_pixel),
        .pixel_valid(pixel_valid),
        .p00(p00), .p01(p01), .p02(p02),
        .p10(p10), .p11(p11), .p12(p12),
        .p20(p20), .p21(p21), .p22(p22),
        .window_valid(window_valid)
    );

    wire [7:0] median_out;
    wire       sort_valid;

    sort_network u_sort (
        .clk      (clk),
        .rst_n    (rst_n),
        .in0      (p00), .in1(p01), .in2(p02),
        .in3      (p10), .in4(p11), .in5(p12),
        .in6      (p20), .in7(p21), .in8(p22),
        .valid_in (window_valid),
        .median   (median_out),
        .valid_out(sort_valid)
    );

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            out_pixel <= 8'd0;
            out_valid <= 1'b0;
        end else begin
            out_pixel <= median_out;
            out_valid <= sort_valid;
        end
    end

endmodule
