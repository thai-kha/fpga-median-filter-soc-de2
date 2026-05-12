module compare_swap (
    input  [7:0] a,
    input  [7:0] b,
    output [7:0] lo,
    output [7:0] hi
);
    assign lo = (a < b) ? a : b;
    assign hi = (a < b) ? b : a;
endmodule
