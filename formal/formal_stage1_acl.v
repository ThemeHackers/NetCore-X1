`include "netcore_pkg.vh"
module formal_stage1_acl (
    input wire              clk,
    input wire              rst_n,
    input wire              in_valid,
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

    wire in_bad = in_phv[`PHV_DROP] | in_phv[`PHV_PDROP] | !in_phv[`PHV_ISIPV4] | (in_phv[`PHV_TTL +: 8] <= 8'd1);

    reg       f_past_valid = 1'b0;
    reg [4:0] bad_pipe;
    reg [4:0] vld_pipe;
    reg [1:0] off_p0, off_p1, off_p2, off_p3, off_p4;

    always @(posedge clk) begin
        f_past_valid <= 1'b1;
        if (!f_past_valid) begin
            assume(!rst_n);
            bad_pipe <= 5'd0;
            vld_pipe <= 5'd0;
            off_p0   <= 2'd0;
            off_p1   <= 2'd0;
            off_p2   <= 2'd0;
            off_p3   <= 2'd0;
            off_p4   <= 2'd0;
        end else begin
            assume(rst_n);
            bad_pipe <= {bad_pipe[3:0], in_bad};
            vld_pipe <= {vld_pipe[3:0], in_valid};
            off_p0   <= in_phv[`PHV_OFFLOAD +: 2];
            off_p1   <= off_p0;
            off_p2   <= off_p1;
            off_p3   <= off_p2;
            off_p4   <= off_p3;

            assert(out_valid == vld_pipe[4]);
            if (out_valid) begin
                assert((out_phv[`PHV_OFFLOAD +: 2] & off_p4) == off_p4);
                if (bad_pipe[4]) begin
                    assert(out_phv[`PHV_DROP] == 1'b1);
                    assert(out_phv[`PHV_EGRESS +: 8] == 8'd0);
                    assert(out_phv[`PHV_OFFLOAD +: 2] == off_p4);
                end else if ($past(tcam_valid) && $past(tcam_hit) && ($past(tcam_op) == `OP_DROP)) begin
                    assert(out_phv[`PHV_DROP] == 1'b1);
                    assert(out_phv[`PHV_EGRESS +: 8] == 8'd0);
                end
            end
        end
    end
endmodule
