`include "netcore_pkg.vh"
module formal_cdc_fifo (
    input wire       wr_clk,
    input wire       rd_clk,
    input wire       rst_n,
    input wire       wr_en,
    input wire [7:0] wr_data,
    input wire       rd_en
);
    wire       wr_full;
    wire [7:0] rd_data;
    wire       rd_empty;

    cdc_async_fifo #(.DATA_W(8), .ADDR_W(3)) dut (
        .wr_clk(wr_clk),
        .wr_rst_n(rst_n),
        .wr_en(wr_en),
        .wr_data(wr_data),
        .wr_full(wr_full),
        .rd_clk(rd_clk),
        .rd_rst_n(rst_n),
        .rd_en(rd_en),
        .rd_data(rd_data),
        .rd_empty(rd_empty)
    );

    localparam DEPTH = 8;

    reg f_past_valid = 1'b0;
    always @($global_clock) begin
        f_past_valid <= 1'b1;
        if (!f_past_valid)
            assume(!rst_n);
        else
            assume(rst_n);
    end

    reg [7:0] gold [0:DEPTH-1];
    reg [7:0] wr_seq;
    reg [7:0] rd_seq;

    always @(posedge wr_clk or negedge rst_n) begin
        if (!rst_n) begin
            wr_seq <= 8'd0;
        end else begin
            assert((wr_seq - rd_seq) <= 8'd8);
            if (wr_en && !wr_full) begin
                gold[wr_seq[2:0]] <= wr_data;
                wr_seq <= wr_seq + 8'd1;
            end
        end
    end

    always @(posedge rd_clk or negedge rst_n) begin
        if (!rst_n) begin
            rd_seq <= 8'd0;
        end else begin
            assert((wr_seq - rd_seq) <= 8'd8);
            if (!rd_empty)
                assert(wr_seq != rd_seq);
            if (rd_en && !rd_empty) begin
                assert(rd_seq != wr_seq);
                assert(rd_data == gold[rd_seq[2:0]]);
                rd_seq <= rd_seq + 8'd1;
            end
        end
    end
endmodule
