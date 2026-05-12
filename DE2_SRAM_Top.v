module DE2_SRAM_Top (
    input         CLOCK_50,
    input         KEY,

    output [17:0] SRAM_ADDR,
    inout  [15:0] SRAM_DQ,
    output        SRAM_CE_N,
    output        SRAM_WE_N,
    output        SRAM_OE_N,
    output        SRAM_UB_N,
    output        SRAM_LB_N
);

    system u_system (
        .clk_clk                             (CLOCK_50),
        .reset_reset_n                       (KEY[0]),
        .sram_controller_0_sram_conduit_LB_N (SRAM_LB_N),
        .sram_controller_0_sram_conduit_OE_N (SRAM_OE_N),
        .sram_controller_0_sram_conduit_WE_N (SRAM_WE_N),
        .sram_controller_0_sram_conduit_CE_N (SRAM_CE_N),
        .sram_controller_0_sram_conduit_ADDR (SRAM_ADDR),
        .sram_controller_0_sram_conduit_DQ   (SRAM_DQ),
        .sram_controller_0_sram_conduit_UB_N (SRAM_UB_N)
    );

endmodule
