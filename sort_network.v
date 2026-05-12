module sort_network (
    input        clk,
    input        rst_n,
    input  [7:0] in0, in1, in2,
    input  [7:0] in3, in4, in5,
    input  [7:0] in6, in7, in8,
    input        valid_in,
    output reg [7:0] median,
    output reg       valid_out
);

    reg [7:0] q [0:9][0:8];
    reg [9:0] vld;

    wire [7:0] lo_a, hi_a, lo_b, hi_b, lo_c, hi_c, lo_d, hi_d;

    integer i;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            q[0][0]<=8'd0; q[0][1]<=8'd0; q[0][2]<=8'd0;
            q[0][3]<=<= in1; q[0][2] <= in2;
            q[0][3] <= in3; q[0][4] <= in4; q[0][5] <= in5;
            q[0][6] <= in6; q[0][7] <= in7; q[8'd0; q[0][4]<=8'd0; q[0][5]<=8'd0;
            q[0][6]<=8'd0; q[0][7]<=8'd0; q[0][8]<=8'd0;
            vld[0] <= 1'b0;
        end else begin
            vld[0]   <= valid_in;
            q[0][0] <= in0; q[0][1] 0][8] <= in8;
        end
    end
	 
    genvar s;
    generate
        for (s = 0; s < 9; s = s + 1) begin : STAGE
            wire [7:0] nxt [0:8];

            if (s % 2 == 0) begin
                compare_swap cs0 (.a(q[s][0]),.b(q[s][1]),.lo(nxt[0]),.hi(nxt[1]));
                compare_swap cs1 (.a(q[s][2]),.b(q[s][3]),.lo(nxt[2]),.hi(nxt[3]));
                compare_swap cs2 (.a(q[s][4]),.b(q[s][5]),.lo(nxt[4]),.hi(nxt[5]));
                compare_swap cs3 (.a(q[s][6]),.b(q[s][7]),.lo(nxt[6]),.hi(nxt[7]));
                assign nxt[8] = q[s][8];
            end else begin
                assign nxt[0] = q[s][0];
                compare_swap cs0 (.a(q[s][1]),.b(q[s][2]),.lo(nxt[1]),.hi(nxt[2]));
                compare_swap cs1 (.a(q[s][3]),.b(q[s][4]),.lo(nxt[3]),.hi(nxt[4]));
                compare_swap cs2 (.a(q[s][5]),.b(q[s][6]),.lo(nxt[5]),.hi(nxt[6]));
                compare_swap cs3 (.a(q[s][7]),.b(q[s][8]),.lo(nxt[7]),.hi(nxt[8]));
            end

            always @(posedge clk or negedge rst_n) begin
                if (!rst_n) begin
                    q[s+1][0]<=8'd0; q[s+1][1]<=8'd0; q[s+1][2]<=8'd0;
                    q[s+1][3]<=8'd0; q[s+1][4]<=8'd0; q[s+1][5]<=8'd0;
                    q[s+1][6]<=8'd0; q[s+1][7]<=8'd0; q[s+1][8]<=8'd0;
                    vld[s+1] <= 1'b0;
                end else begin
                    vld[s+1]    <= vld[s];
                    q[s+1][0] <= nxt[0]; q[s+1][1] <= nxt[1]; q[s+1][2] <= nxt[2];
                    q[s+1][3] <= nxt[3]; q[s+1][4] <= nxt[4]; q[s+1][5] <= nxt[5];
                    q[s+1][6] <= nxt[6]; q[s+1][7] <= nxt[7]; q[s+1][8] <= nxt[8];
                end
            end
        end
    endgenerate

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            median    <= 8'd0;
            valid_out <= 1'b0;
        end else begin
            valid_out <= vld[9];
            median    <= q[9][4];
        end
    end

endmodule
