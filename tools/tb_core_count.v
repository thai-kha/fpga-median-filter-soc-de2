`timescale 1ns/1ps

module tb_core_count;
    reg clk;
    reg rst_n;
    reg cs_n;
    reg wr_n;
    reg rd_n;
    reg [1:0] addr;
    reg [31:0] wdata;
    wire [31:0] rdata;

    localparam W = 16;
    localparam H = 16;
    localparam N = W * H;

    integer i;
    integer core_count;

    Median dut (
        .iClk(clk),
        .iReset_n(rst_n),
        .iChipSelect_n(cs_n),
        .iWrite_n(wr_n),
        .iRead_n(rd_n),
        .iAddress(addr),
        .iData(wdata),
        .oData(rdata)
    );

    initial clk = 1'b0;
    always #10 clk = ~clk;

    always @(posedge clk) begin
        if (dut.u_avalon_wrapper.u_core.out_valid) begin
            core_count = core_count + 1;
        end
    end

    task av_write;
        input [1:0] a;
        input [31:0] d;
        begin
            @(negedge clk);
            cs_n = 1'b0;
            wr_n = 1'b0;
            rd_n = 1'b1;
            addr = a;
            wdata = d;
            @(posedge clk);
            @(negedge clk);
            cs_n = 1'b1;
            wr_n = 1'b1;
        end
    endtask

    initial begin
        rst_n = 1'b0;
        cs_n = 1'b1;
        wr_n = 1'b1;
        rd_n = 1'b1;
        addr = 2'd0;
        wdata = 32'd0;
        core_count = 0;

        repeat (6) @(posedge clk);
        rst_n = 1'b1;
        repeat (4) @(posedge clk);

        av_write(2'd0, {10'd0, H[10:0], W[10:0]});
        av_write(2'd2, 32'd1);
        repeat (2) @(posedge clk);

        for (i = 0; i < N; i = i + 1) begin
            av_write(2'd1, i[7:0]);
        end

        repeat (100) @(posedge clk);
        $display("CORE_COUNT %0d / %0d", core_count, N);
        if (core_count == N) begin
            $display("TB_PASS");
        end else begin
            $display("TB_FAIL");
        end
        $finish;
    end
endmodule
