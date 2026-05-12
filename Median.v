module Median (
    input            iClk,
    input            iReset_n,
    input            iChipSelect_n,
    input            iWrite_n,
    input            iRead_n,
    input      [1:0] iAddress,
    input     [31:0] iData,
    output    [31:0] oData
);

    median_avalon_wrapper #(.MAX_WIDTH(1024)) u_avalon_wrapper (
        .iClk         (iClk),
        .iReset_n     (iReset_n),
        .iChipSelect_n(iChipSelect_n),
        .iWrite_n     (iWrite_n),
        .iRead_n      (iRead_n),
        .iAddress     (iAddress),
        .iData        (iData),
        .oData        (oData)
    );

endmodule
