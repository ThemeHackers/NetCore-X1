`include "netcore_pkg.vh"
module formal_stage1_acl (
    input wire                   clk,
    input wire                   rst_n,
    input wire                   in_valid,
    input wire [`PHV_PIPE_W-1:0] in_phv,
    input wire                   tcam_valid,
    input wire                   tcam_hit,
    input wire [1:0]             tcam_op,
    input wire [1:0]             tcam_offload
);
    wire                   out_valid;
    wire [`PHV_PIPE_W-1:0] out_phv;

    netcore_ma_stage1_acl #(.TCAM_LATENCY(5)) dut (
        .clk(clk),
        .rst_n(rst_n),
        .in_valid(in_valid),
        .in_phv(in_phv),
        .tcam_valid(tcam_valid),
        .tcam_hit(tcam_hit),
        .tcam_op(tcam_op),
        .tcam_offload(tcam_offload),
        .out_valid(out_valid),
        .out_phv(out_phv)
    );

    reg                   f_past_valid = 1'b0;
    reg [`PHV_PIPE_W-1:0] r_dly0;
    reg [`PHV_PIPE_W-1:0] r_dly1;
    reg [`PHV_PIPE_W-1:0] r_dly2;
    reg [`PHV_PIPE_W-1:0] r_dly3;
    reg                   r_w0;
    reg                   r_w1;
    reg                   r_w2;
    reg                   r_w3;
    reg                   r_out_valid;
    reg [`PHV_PIPE_W-1:0] r_out_phv;

    wire [`PHV_PIPE_W-1:0] r_tap = r_dly3;
    wire                   r_tap_v = r_w3;
    wire r_already_dropped = r_tap[`PHV_DROP] | r_tap[`PHV_PDROP] | !r_tap[`PHV_ISIPV4];
    wire r_ttl_expired = r_tap[`PHV_ISIPV4] && (r_tap[`PHV_TTL +: 8] <= 8'd1);
    wire r_drop = r_already_dropped || r_ttl_expired;

    always @(posedge clk) begin
        f_past_valid <= 1'b1;
        if (!f_past_valid) begin
            assume(!rst_n);
            r_dly0      <= {`PHV_PIPE_W{1'b0}};
            r_dly1      <= {`PHV_PIPE_W{1'b0}};
            r_dly2      <= {`PHV_PIPE_W{1'b0}};
            r_dly3      <= {`PHV_PIPE_W{1'b0}};
            r_w0        <= 1'b0;
            r_w1        <= 1'b0;
            r_w2        <= 1'b0;
            r_w3        <= 1'b0;
            r_out_valid <= 1'b0;
            r_out_phv   <= {`PHV_PIPE_W{1'b0}};
        end else begin
            assume(rst_n);
            r_dly0 <= in_phv;
            r_w0   <= in_valid;
            r_dly1 <= r_dly0;
            r_w1   <= r_w0;
            r_dly2 <= r_dly1;
            r_w2   <= r_w1;
            r_dly3 <= r_dly2;
            r_w3   <= r_w2;
            r_out_valid <= r_tap_v;
            r_out_phv   <= r_tap;
            if (r_tap_v) begin
                if (r_drop) begin
                    r_out_phv[`PHV_DROP]        <= 1'b1;
                    r_out_phv[`PHV_EGRESS +: 8] <= 8'd0;
                end else if (tcam_valid && tcam_hit && (tcam_op == `OP_DROP)) begin
                    r_out_phv[`PHV_DROP]        <= 1'b1;
                    r_out_phv[`PHV_EGRESS +: 8] <= 8'd0;
                end else if (tcam_valid && tcam_hit && (tcam_op == `OP_OFFLOAD)) begin
                    r_out_phv[`PHV_OFFLOAD +: 2] <= r_tap[`PHV_OFFLOAD +: 2] | tcam_offload;
                end
            end
            assert(out_valid == r_out_valid);
            if (out_valid)
                assert(out_phv == r_out_phv);
        end
    end
endmodule
