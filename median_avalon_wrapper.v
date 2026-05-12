module median_avalon_wrapper #(
    parameter integer MAX_WIDTH = 1024,
    parameter [10:0] DEFAULT_WIDTH = 11'd640,
    parameter [10:0] DEFAULT_HEIGHT = 11'd480,
    parameter integer OUT_FIFO_AW = 6
)(
    input            iClk,
    input            iReset_n,
    input            iChipSelect_n,
    input            iWrite_n,
    input            iRead_n,
    input      [1:0] iAddress,
    input     [31:0] iData,
    output reg[31:0] oData
);

    reg  [10:0] img_width;
    reg  [10:0] img_height;
    reg         start;
    wire        done;
    wire        out_valid;
    wire [7:0]  out_pixel;
    reg  [7:0]  in_pixel;
    reg         in_valid;
    wire        in_ready;
    reg         out_overflow;
    localparam integer OUT_FIFO_DEPTH = (1 << OUT_FIFO_AW);
    localparam [OUT_FIFO_AW:0] OUT_FIFO_DEPTH_COUNT =
        {1'b1, {OUT_FIFO_AW{1'b0}}};
    localparam [OUT_FIFO_AW:0] OUT_FIFO_ZERO = {(OUT_FIFO_AW+1){1'b0}};

    reg  [7:0]          out_fifo [0:OUT_FIFO_DEPTH-1];
    reg  [OUT_FIFO_AW-1:0] out_wr_ptr;
    reg  [OUT_FIFO_AW-1:0] out_rd_ptr;
    reg  [OUT_FIFO_AW:0]   out_count;
    reg                 pixel_reg_read_d;

    wire avalon_write   = !iChipSelect_n && !iWrite_n;
    wire avalon_read    = !iChipSelect_n && !iRead_n;
    wire pixel_reg_read = avalon_read && (iAddress == 2'd1);
    wire fifo_empty     = (out_count == OUT_FIFO_ZERO);
    wire fifo_pop       = pixel_reg_read_d && !fifo_empty;
    wire fifo_can_push  = out_valid &&
                          ((out_count != OUT_FIFO_DEPTH_COUNT) || fifo_pop);
    wire [7:0] fifo_front = fifo_empty ? 8'd0 : out_fifo[out_rd_ptr];

    always @(posedge iClk or negedge iReset_n) begin
        if (!iReset_n) begin
            img_width  <= DEFAULT_WIDTH;
            img_height <= DEFAULT_HEIGHT;
            start      <= 1'b0;
            in_pixel   <= 8'd0;
            in_valid   <= 1'b0;
            out_overflow <= 1'b0;
            out_wr_ptr <= {OUT_FIFO_AW{1'b0}};
            out_rd_ptr <= {OUT_FIFO_AW{1'b0}};
            out_count  <= OUT_FIFO_ZERO;
            pixel_reg_read_d <= 1'b0;
        end else begin
            start    <= 1'b0;
            in_valid <= 1'b0;
            pixel_reg_read_d <= pixel_reg_read;
            if (avalon_write) begin
                case (iAddress)
                    2'd0: begin
                        img_width  <= iData[10:0];
                        img_height <= iData[21:11];
                    end
                    2'd1: begin
                        in_pixel <= iData[7:0];
                        in_valid <= 1'b1;
                    end
                    2'd2: begin
                        start <= iData[0];
                        if (iData[0]) begin
                            out_overflow <= 1'b0;
                            out_wr_ptr <= {OUT_FIFO_AW{1'b0}};
                            out_rd_ptr <= {OUT_FIFO_AW{1'b0}};
                            out_count  <= OUT_FIFO_ZERO;
                            pixel_reg_read_d <= 1'b0;
                        end
                    end
                    default: ;
                endcase
            end

            if (fifo_pop) begin
                out_rd_ptr <= out_rd_ptr + 1'b1;
            end

            if (fifo_can_push) begin
                out_fifo[out_wr_ptr] <= out_pixel;
                out_wr_ptr <= out_wr_ptr + 1'b1;
            end

            case ({fifo_can_push, fifo_pop})
                2'b10: out_count <= out_count + 1'b1;
                2'b01: out_count <= out_count - 1'b1;
                default: out_count <= out_count;
            endcase

            if (out_valid && !fifo_can_push) begin
                    out_overflow <= 1'b1;
            end
        end
    end

    always @(*) begin
        oData = 32'd0;
        if (avalon_read) begin
            case (iAddress)
                2'd0: oData = {10'd0, img_height, img_width};
                2'd1: oData = {15'd0, out_count, out_overflow,
                                !fifo_empty, fifo_front};
                2'd2: oData = {29'd0, out_overflow, in_ready, done};
                default: oData = 32'd0;
            endcase
        end
    end

    median_core #(.MAX_WIDTH(MAX_WIDTH)) u_core (
        .clk       (iClk),
        .rst_n     (iReset_n),
        .img_width (img_width),
        .img_height(img_height),
        .start     (start),
        .in_pixel  (in_pixel),
        .in_valid  (in_valid),
        .in_ready  (in_ready),
        .out_pixel (out_pixel),
        .out_valid (out_valid),
        .done      (done)
    );

endmodule 
