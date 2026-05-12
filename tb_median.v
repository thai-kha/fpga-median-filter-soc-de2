`timescale 1ns/1ps

module tb_median;

    // ----------------------------------------------------------------
    // Clock / Reset
    // ----------------------------------------------------------------
    reg clk, rst_n;
    initial clk = 1'b0;
    always #10 clk = ~clk;   // 50 MHz

    // ----------------------------------------------------------------
    // Avalon interface
    // ----------------------------------------------------------------
    reg        cs_n, wr_n, rd_n;
    reg  [1:0] iAddr;
    reg [31:0] iData;
    wire[31:0] oData;

    // ----------------------------------------------------------------
    // DUT
    // ----------------------------------------------------------------
    Median dut (
        .iClk         (clk),
        .iReset_n     (rst_n),
        .iChipSelect_n(cs_n),
        .iWrite_n     (wr_n),
        .iRead_n      (rd_n),
        .iAddress     (iAddr),
        .iData        (iData),
        .oData        (oData)
    );

    // ----------------------------------------------------------------
    // Test image parameters
    // ----------------------------------------------------------------
    localparam IMG_W = 5;
    localparam IMG_H = 5;
    localparam NPIX  = IMG_W * IMG_H;

    reg [7:0] img      [0:IMG_H-1][0:IMG_W-1];
    reg [7:0] expected [0:NPIX-1];
    reg [7:0] captured [0:NPIX-1];
    integer   cap_idx;
    integer   pass_cnt, fail_cnt;

    // ----------------------------------------------------------------
    // Output monitor — taps directly into the core output registers
    // out_valid fires once per pixel, aligned to pipeline exit.
    // ----------------------------------------------------------------
    always @(posedge clk) begin
        if (dut.u_avalon_wrapper.u_core.out_valid) begin
            if (cap_idx < NPIX) begin
                captured[cap_idx] <= dut.u_avalon_wrapper.u_core.out_pixel;
                cap_idx           <= cap_idx + 1;
            end
        end
    end

    // ----------------------------------------------------------------
    // Reference model
    // For input pixel at (col_cnt=C, row_cnt=R), the window center is
    // (C-1, R-1).  The 9 neighbours are:
    //   rows  R-2, R-1, R   x   cols  C-2, C-1, C
    // All out-of-bounds positions are zero-padded.
    // ----------------------------------------------------------------
    function [7:0] ref_med9;
        input [7:0] v0,v1,v2,v3,v4,v5,v6,v7,v8;
        reg   [7:0] s [0:8];
        reg   [7:0] t;
        integer p, q;
        begin
            s[0]=v0; s[1]=v1; s[2]=v2; s[3]=v3; s[4]=v4;
            s[5]=v5; s[6]=v6; s[7]=v7; s[8]=v8;
            for (p = 0; p < 9; p = p+1)
                for (q = p+1; q < 9; q = q+1)
                    if (s[p] > s[q]) begin
                        t=s[p]; s[p]=s[q]; s[q]=t;
                    end
            ref_med9 = s[4];
        end
    endfunction

    task build_expected;
        integer r, c, dr, dc, wi;
        reg [7:0] w [0:8];
        integer nr, nc;
        begin
            for (r = 0; r < IMG_H; r = r+1) begin
                for (c = 0; c < IMG_W; c = c+1) begin
                    wi = 0;
                    for (dr = -2; dr <= 0; dr = dr+1) begin
                        for (dc = -2; dc <= 0; dc = dc+1) begin
                            nr = r + dr;
                            nc = c + dc;
                            if (nr < 0 || nr >= IMG_H || nc < 0 || nc >= IMG_W)
                                w[wi] = 8'd0;
                            else
                                w[wi] = img[nr][nc];
                            wi = wi + 1;
                        end
                    end
                    expected[r*IMG_W + c] = ref_med9(
                        w[0],w[1],w[2],w[3],w[4],w[5],w[6],w[7],w[8]);
                end
            end
        end
    endtask

    // ----------------------------------------------------------------
    // Avalon single-cycle write helper
    // Signals applied on negedge so they are stable at the next posedge.
    // ----------------------------------------------------------------
    task av_write;
        input [1:0]  a;
        input [31:0] d;
        begin
            @(negedge clk);
            cs_n  = 1'b0;
            wr_n  = 1'b0;
            rd_n  = 1'b1;
            iAddr = a;
            iData = d;
            @(posedge clk);   // DUT samples here
            @(negedge clk);
            cs_n  = 1'b1;
            wr_n  = 1'b1;
        end
    endtask

    // ----------------------------------------------------------------
    // Avalon single-cycle read helper
    // ----------------------------------------------------------------
    task av_read;
        input  [1:0]  a;
        output [31:0] d;
        begin
            @(negedge clk);
            cs_n  = 1'b0;
            rd_n  = 1'b0;
            wr_n  = 1'b1;
            iAddr = a;
            @(posedge clk);
            #1;
            d = oData;
            @(negedge clk);
            cs_n  = 1'b1;
            rd_n  = 1'b1;
        end
    endtask

    // ----------------------------------------------------------------
    // Test procedure
    // ----------------------------------------------------------------
    integer i, j, idx;
    reg [31:0] rd_val;

    initial begin
        $dumpfile("tb_median.vcd");
        $dumpvars(0, tb_median);

        rst_n = 1'b0;
        cs_n  = 1'b1;
        wr_n  = 1'b1;
        rd_n  = 1'b1;
        iAddr = 2'd0;
        iData = 32'd0;
        cap_idx  = 0;
        pass_cnt = 0;
        fail_cnt = 0;

        // ----------------------------------------------------------
        // Test image A: gradient with salt-and-pepper impulse noise
        // ----------------------------------------------------------
        img[0][0]= 10; img[0][1]= 20; img[0][2]=255; img[0][3]= 40; img[0][4]= 50;
        img[1][0]= 60; img[1][1]=  0; img[1][2]= 80; img[1][3]= 90; img[1][4]=100;
        img[2][0]=110; img[2][1]=120; img[2][2]=130; img[2][3]=255; img[2][4]=150;
        img[3][0]=160; img[3][1]=  0; img[3][2]=180; img[3][3]=190; img[3][4]=200;
        img[4][0]=210; img[4][1]=220; img[4][2]=230; img[4][3]=240; img[4][4]=250;

        build_expected;

        // ---- Reset ----
        repeat(4) @(posedge clk);
        #1; rst_n = 1'b1;
        repeat(2) @(posedge clk);

        // ---- Configure dimensions ----
        // iData[10:0] = width, iData[21:11] = height
        av_write(2'd0, {10'd0, IMG_H[10:0], IMG_W[10:0]});

        // ---- Start pulse ----
        av_write(2'd2, 32'd1);

        // Wait for 'active' to propagate (start is registered once,
        // then median_core sets active on the following cycle).
        repeat(2) @(posedge clk);

        // ---- Stream all pixels ----
        for (i = 0; i < IMG_H; i = i+1)
            for (j = 0; j < IMG_W; j = j+1)
                av_write(2'd1, {24'd0, img[i][j]});

        // ---- Flush pipeline (14 cycles deep + margin) ----
        repeat(30) @(posedge clk);

        // ---- Verify done flag via Avalon ----
        av_read(2'd2, rd_val);
        $display("");
        $display("done flag = %0b  (expect 1)", rd_val[0]);

        // ---- Print results ----
        $display("");
        $display("==========================================================");
        $display("  3x3 Median Filter — Testbench (%0dx%0d)", IMG_W, IMG_H);
        $display("  Input (C,R) -> window center (C-1, R-1), zero-padded");
        $display("==========================================================");
        $display("  IDX  (C, R)  CENTER    EXP   GOT   STATUS");
        $display("  ---  ------  ------    ---   ---   ------");

        for (idx = 0; idx < NPIX; idx = idx+1) begin
            i = idx / IMG_W;
            j = idx % IMG_W;
            if (captured[idx] === expected[idx]) begin
                pass_cnt = pass_cnt + 1;
                $display("  [%2d] (%0d,%0d)  (%2d,%2d)   %3d   %3d   PASS",
                    idx, j, i, j-1, i-1, expected[idx], captured[idx]);
            end else begin
                fail_cnt = fail_cnt + 1;
                $display("  [%2d] (%0d,%0d)  (%2d,%2d)   %3d   %3d   FAIL <<<",
                    idx, j, i, j-1, i-1, expected[idx], captured[idx]);
            end
        end

        $display("==========================================================");
        if (fail_cnt == 0)
            $display("  RESULT: ALL %0d / %0d TESTS PASSED", pass_cnt, NPIX);
        else
            $display("  RESULT: %0d PASS  /  %0d FAIL  out of %0d",
                     pass_cnt, fail_cnt, NPIX);
        $display("==========================================================");

        // ---- Manual spot-checks ----
        $display("");
        $display("--- Spot-checks (hand-computed) ---");

        // idx=0: input(0,0), center(-1,-1)
        // window: all zeros except img[0][0]=10 at (dc=0,dr=0)
        // sorted: 0,0,0,0,0,0,0,0,10  -> median = 0
        if (captured[0] === 8'd0)
            $display("Spot [0] center(-1,-1): PASS (got %0d, exp 0)", captured[0]);
        else
            $display("Spot [0] center(-1,-1): FAIL (got %0d, exp 0)", captured[0]);

        // idx=12: input(2,2), center(1,1)
        // window rows 0..2, cols 0..2:
        // 10,20,255, 60,0,80, 110,120,130
        // sorted: 0,10,20,60,80,110,120,130,255 -> median = 80
        if (captured[12] === 8'd80)
            $display("Spot [12] center(1,1):  PASS (got %0d, exp 80)", captured[12]);
        else
            $display("Spot [12] center(1,1):  FAIL (got %0d, exp 80)", captured[12]);

        // idx=24: input(4,4), center(3,3)
        // window rows 2..4, cols 2..4:
        // 130,255,150, 180,190,200, 230,240,250
        // sorted: 130,150,180,190,200,230,240,250,255 -> median = 200
        if (captured[24] === 8'd200)
            $display("Spot [24] center(3,3):  PASS (got %0d, exp 200)", captured[24]);
        else
            $display("Spot [24] center(3,3):  FAIL (got %0d, exp 200)", captured[24]);

        $display("");
        $finish;
    end

    // ----------------------------------------------------------------
    // Watchdog
    // ----------------------------------------------------------------
    initial begin
        #1_000_000;
        $display("WATCHDOG: simulation timeout");
        $finish;
    end

endmodule
