module median_controller (
    input             clk,
    input             rst_n,
    input  [10:0]     img_width,
    input  [10:0]     img_height,
    input             start,
    input             in_valid,
    output            in_ready,
    output            pixel_valid,
    output reg [10:0] col_cnt,
    output reg [10:0] row_cnt,
    output reg        done
);

    reg active;

    assign in_ready    = active && !done;
    assign pixel_valid = active && in_valid;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            active  <= 1'b0;
            done    <= 1'b0;
            col_cnt <= 11'd0;
            row_cnt <= 11'd0;
        end else begin
            if (start) begin
                active  <= 1'b1;
                done    <= 1'b0;
                col_cnt <= 11'd0;
                row_cnt <= 11'd0;
            end

            if (active && in_valid) begin
                if (col_cnt == img_width - 1'b1) begin
                    col_cnt <= 11'd0;
                    if (row_cnt == img_height - 1'b1) begin
                        active <= 1'b0;
                        done   <= 1'b1;
								end else begin
                        row_cnt <= row_cnt + 1'b1;
                    end
						end else begin
						col_cnt <= col_cnt + 1'b1;
                end
            end
        end
    end

endmodule
