module SRAM_controller #(
    parameter ADDRESS_WIDTH     = 18,
    parameter DATA_WIDTH        = 16,
    parameter READ_WAIT_CYCLES  = 2,
    parameter WRITE_WAIT_CYCLES = 1
)(
    input                         clk,
    input                         reset_n,

    input      [ADDRESS_WIDTH-1:0] address,
    input                         chipselect,
    input      [1:0]              byte_enable,
    input                         read,
    input                         write,
    input      [DATA_WIDTH-1:0]   write_data,
    output reg [DATA_WIDTH-1:0]   read_data,
    output                        waitrequest,

    output     [ADDRESS_WIDTH-1:0] SRAM_ADDR,
    inout      [DATA_WIDTH-1:0]    SRAM_DQ,
    output                        SRAM_CE_N,
    output                        SRAM_WE_N,
    output                        SRAM_OE_N,
    output                        SRAM_UB_N,
    output                        SRAM_LB_N
);

    localparam ST_IDLE   = 2'd0;
    localparam ST_ACCESS = 2'd1;
    localparam ST_DONE   = 2'd2;

    reg [1:0]                state;
    reg [3:0]                wait_count;
    reg [ADDRESS_WIDTH-1:0]  address_reg;
    reg [1:0]                byte_enable_reg;
    reg [DATA_WIDTH-1:0]     write_data_reg;
    reg                      read_reg;
    reg                      write_reg;

    wire request       = chipselect && (read || write);
    wire active_access = (state == ST_ACCESS);
    wire active_done   = (state == ST_DONE);
    wire sram_active   = active_access || active_done;
    wire read_access   = read_reg && sram_active;
    wire write_access  = write_reg && active_access;

    assign waitrequest = request && (state != ST_DONE);

    assign SRAM_ADDR = address_reg;
    assign SRAM_DQ   = write_access ? write_data_reg : {DATA_WIDTH{1'bz}};
    assign SRAM_CE_N = !sram_active;
    assign SRAM_WE_N = !(write_reg && active_access);
    assign SRAM_OE_N = !read_access;
    assign SRAM_UB_N = !(sram_active && byte_enable_reg[1]);
    assign SRAM_LB_N = !(sram_active && byte_enable_reg[0]);

    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            state           <= ST_IDLE;
            wait_count      <= 4'd0;
            address_reg     <= {ADDRESS_WIDTH{1'b0}};
            byte_enable_reg <= 2'b00;
            write_data_reg  <= {DATA_WIDTH{1'b0}};
            read_reg        <= 1'b0;
            write_reg       <= 1'b0;
            read_data       <= {DATA_WIDTH{1'b0}};
        end else begin
            case (state)
                ST_IDLE: begin
                    wait_count <= 4'd0;

                    if (request) begin
                        address_reg     <= address;
                        byte_enable_reg <= byte_enable;
                        write_data_reg  <= write_data;
                        read_reg        <= read;
                        write_reg       <= write;

                        if (byte_enable == 2'b00) begin
                            read_data <= {DATA_WIDTH{1'b0}};
                            state     <= ST_DONE;
                        end else begin
                            state <= ST_ACCESS;
                        end
                    end
                end

                ST_ACCESS: begin
                    if ((read_reg && (wait_count == READ_WAIT_CYCLES - 1'b1)) ||
                        (write_reg && (wait_count == WRITE_WAIT_CYCLES - 1'b1))) begin
                        if (read_reg) begin
                            read_data <= SRAM_DQ;
                        end
                        state <= ST_DONE;
                    end else begin
                        wait_count <= wait_count + 1'b1;
                    end
                end

                ST_DONE: begin
                    state     <= ST_IDLE;
                    read_reg  <= 1'b0;
                    write_reg <= 1'b0;
                end

                default: begin
                    state <= ST_IDLE;
                end
            endcase
        end
    end

endmodule
