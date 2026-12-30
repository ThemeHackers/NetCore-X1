`timescale 1ns/1ps
`include "netcore_pkg.vh"
module netcore_ma_stage1_acl #(
    parameter TCAM_LATENCY = `TCAM_LATENCY
) (
    input  wire              clk,
    input  wire              rst_n,
    input  wire              in_valid,
    input  wire [`PHV_PIPE_W-1:0] in_phv,
    input  wire              tcam_valid,
    input  wire              tcam_hit,
    input  wire [1:0]        tcam_op,
    input  wire [1:0]        tcam_offload,
    output reg               out_valid,
    output reg  [`PHV_PIPE_W-1:0] out_phv
);
    reg [`PHV_PIPE_W-1:0] dly0;
    reg [`PHV_PIPE_W-1:0] dly1;
    reg [`PHV_PIPE_W-1:0] dly2;
    reg [`PHV_PIPE_W-1:0] dly3;
    reg              w0;
    reg              w1;
    reg              w2;
    reg              w3;

    wire [`PHV_PIPE_W-1:0] tap = (TCAM_LATENCY <= 1) ? in_phv :
                            (TCAM_LATENCY == 2) ? dly0 :
                            (TCAM_LATENCY == 3) ? dly1 :
                            (TCAM_LATENCY == 4) ? dly2 : dly3;
    wire tap_v = (TCAM_LATENCY <= 1) ? in_valid :
                 (TCAM_LATENCY == 2) ? w0 :
                 (TCAM_LATENCY == 3) ? w1 :
                 (TCAM_LATENCY == 4) ? w2 : w3;

    wire already_dropped = tap[`PHV_DROP] | tap[`PHV_PDROP] | !tap[`PHV_ISIPV4];
    wire ttl_expired     = tap[`PHV_ISIPV4] && (tap[`PHV_TTL +: 8] <= 8'd1);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            dly0      <= {`PHV_PIPE_W{1'b0}};
            dly1      <= {`PHV_PIPE_W{1'b0}};
            dly2      <= {`PHV_PIPE_W{1'b0}};
            dly3      <= {`PHV_PIPE_W{1'b0}};
            w0        <= 1'b0;
            w1        <= 1'b0;
            w2        <= 1'b0;
            w3        <= 1'b0;
            out_valid <= 1'b0;
            out_phv   <= {`PHV_PIPE_W{1'b0}};
        end else begin
            dly0      <= in_phv;
            w0        <= in_valid;
            dly1      <= dly0;
            w1        <= w0;
            dly2      <= dly1;
            w2        <= w1;
            dly3      <= dly2;
            w3        <= w2;
            out_valid <= tap_v;
            out_phv   <= tap;
            if (tap_v) begin
                if (already_dropped || ttl_expired) begin
                    out_phv[`PHV_DROP]        <= 1'b1;
                    out_phv[`PHV_EGRESS +: 8] <= 8'd0;
                end else if (tcam_valid && tcam_hit && (tcam_op == `OP_DROP)) begin
                    out_phv[`PHV_DROP]        <= 1'b1;
                    out_phv[`PHV_EGRESS +: 8] <= 8'd0;
                end else if (tcam_valid && tcam_hit && (tcam_op == `OP_OFFLOAD)) begin
                    out_phv[`PHV_OFFLOAD +: 2] <= tap[`PHV_OFFLOAD +: 2] | tcam_offload;
                end
            end
        end
    end
endmodule
