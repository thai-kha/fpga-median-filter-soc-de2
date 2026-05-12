module median_core #(
    parameter MAX_WIDTH = 1024
)(
    input             clk,
    input             rst_n,
    input  [10:0]     img_width,
    input  [10:0]     img_height,
    input             start,
    input  [7:0]      in_pixel,
    input             in_valid,
    output            in_ready,
    output [7:0]      out_pixel,
    output            out_valid,
    output            done
);
    wire [10:0] col_cnt;
    wire [10:0] row_cnt;
    wire        pixel_valid;
    wire [7:0]  datapath_out_pixel;
    wire        datapath_out_valid;
    wire        controller_done;
    median_controller u_controller (
        .clk        (clk),
        .rst_n      (rst_n),
        .img_width  (img_width),
        .img_height (img_height),
        .start      (start),
        .in_valid   (in_valid),
        .in_ready   (in_ready),
        .pixel_valid(pixel_valid),
        .col_cnt    (col_cnt),
        .row_cnt    (row_cnt),
        .done       (controller_done)
    );

    median_datapath #(.MAX_WIDTH(MAX_WIDTH)) u_datapath (
        .clk        (clk),
        .rst_n      (rst_n),
        .img_width  (img_width),
        .img_height (img_height),
        .col_cnt    (col_cnt),
        .row_cnt    (row_cnt),
        .in_pixel   (in_pixel),
        .pixel_valid(pixel_valid),
        .out_pixel  (datapath_out_pixel),
        .out_valid  (datapath_out_valid)
    );
    assign out_pixel = datapath_out_pixel;
    assign out_valid = datapath_out_valid;
    assign done      = controller_done;
endmodule
