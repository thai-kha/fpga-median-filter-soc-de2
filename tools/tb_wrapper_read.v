`timescale 1ns/1ps

module tb_wrapper_read;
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
    integer out_count;
    integer empty_count;
    reg [31:0] word;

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

    task av_read;
        input [1:0] a;
        output [31:0] d;
        begin
            @(negedge clk);
            cs_n = 1'b0;
            wr_n = 1'b1;
            rd_n = 1'b0;
            addr = a;
            @(posedge clk);
            #1 d = rdata;
            @(negedge clk);
            cs_n = 1'b1;
            rd_n = 1'b1;
        end
    endtask

    task drain_outputs;
        begin
            av_read(2'd1, word);
            while (word[8]) begin
                out_count = out_count + 1;
                av_read(2'd1, word);
            end
        end
    endtask

    initial begin
        rst_n = 1'b0;
        cs_n = 1'b1;
        wr_n = 1'b1;
        rd_n = 1'b1;
        addr = 2'd0;
        wdata = 32'd0;
        out_count = 0;
        empty_count = 0;

        repeat (6) @(posedge clk);
        rst_n = 1'b1;
        repeat (4) @(posedge clk);

        av_write(2'd0, {10'd0, H[10:0], W[10:0]});
        av_write(2'd2, 32'd1);

        for (i = 0; i < N; i = i + 1) begin
            av_read(2'd2, word);
            while (!word[1]) begin
                av_read(2'd2, word);
            end
            av_write(2'd1, i[7:0]);
            drain_outputs;
        end

        while (out_count < N && empty_count < 1000) begin
            av_read(2'd1, word);
            if (word[8]) begin
                out_count = out_count + 1;
                empty_count = 0;
            end else begin
                empty_count = empty_count + 1;
            end
        end

        av_read(2'd2, word);
        $display("STATUS 0x%08x", word);
        $display("OUT_COUNT %0d / %0d", out_count, N);
        if (out_count == N) begin
            $display("TB_PASS");
        end else begin
            $display("TB_FAIL");
        end
        $finish;
    end
endmodule
