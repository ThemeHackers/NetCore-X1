`include "netcore_pkg.vh"
module formal_stage2_lpm (
    input wire              clk,
    input wire              rst_n,
    input wire              in_valid,
    input wire [`PHV_W-1:0] in_phv,
    input wire              lpm_valid,
    input wire              lpm_hit,
    input wire [7:0]        lpm_egress
);
    wire               out_valid;
    wire               out_l4_valid;
    wire [31:0]        out_ip_dst;
    wire [15:0]        out_dport;
    wire [`DESC_W-1:0] out_desc;

    netcore_ma_stage2_lpm #(.LPM_LATENCY(3)) dut (
        .clk(clk),
        .rst_n(rst_n),
        .in_valid(in_valid),
        .in_phv(in_phv),
        .lpm_valid(lpm_valid),
        .lpm_hit(lpm_hit),
        .lpm_egress(lpm_egress),
        .out_valid(out_valid),
        .out_l4_valid(out_l4_valid),
        .out_ip_dst(out_ip_dst),
        .out_dport(out_dport),
        .out_desc(out_desc)
    );

    wire [7:0] in_ttl = in_phv[`PHV_TTL +: 8];
    wire       in_bad = in_phv[`PHV_DROP] | in_phv[`PHV_PDROP] | !in_phv[`PHV_ISIPV4] | (in_ttl <= 8'd1);

    reg        f_past_valid = 1'b0;
    reg [3:0]  bad_pipe;
    reg [3:0]  vld_pipe;
    reg [3:0]  vlan_pipe;
    reg [7:0]  ttl_p0, ttl_p1, ttl_p2, ttl_p3;
    reg [47:0] dmac_p0, dmac_p1, dmac_p2, dmac_p3;
    reg [47:0] smac_p0, smac_p1, smac_p2, smac_p3;

    always @(posedge clk) begin
        f_past_valid <= 1'b1;
        if (!f_past_valid) begin
            assume(!rst_n);
            bad_pipe  <= 4'd0;
            vld_pipe  <= 4'd0;
            vlan_pipe <= 4'd0;
            ttl_p0    <= 8'd0;
            ttl_p1    <= 8'd0;
            ttl_p2    <= 8'd0;
            ttl_p3    <= 8'd0;
            dmac_p0   <= 48'd0;
            dmac_p1   <= 48'd0;
            dmac_p2   <= 48'd0;
            dmac_p3   <= 48'd0;
            smac_p0   <= 48'd0;
            smac_p1   <= 48'd0;
            smac_p2   <= 48'd0;
            smac_p3   <= 48'd0;
        end else begin
            assume(rst_n);
            bad_pipe  <= {bad_pipe[2:0], in_bad};
            vld_pipe  <= {vld_pipe[2:0], in_valid};
            vlan_pipe <= {vlan_pipe[2:0], in_phv[`PHV_VLAN]};
            ttl_p0    <= in_ttl;
            ttl_p1    <= ttl_p0;
            ttl_p2    <= ttl_p1;
            ttl_p3    <= ttl_p2;
            dmac_p0   <= in_phv[`PHV_DMAC +: 48];
            dmac_p1   <= dmac_p0;
            dmac_p2   <= dmac_p1;
            dmac_p3   <= dmac_p2;
            smac_p0   <= in_phv[`PHV_SMAC +: 48];
            smac_p1   <= smac_p0;
            smac_p2   <= smac_p1;
            smac_p3   <= smac_p2;

            assert(out_valid == vld_pipe[3]);
            if (out_valid) begin
                assert(out_desc[`DESC_VLAN] == vlan_pipe[3]);
                if (bad_pipe[3]) begin
                    assert(out_desc[`DESC_DROP] == 1'b1);
                    assert(out_desc[`DESC_EGRESS +: 8] == 8'd0);
                    assert(out_desc[`DESC_DMAC +: 48] == dmac_p3);
                    assert(out_desc[`DESC_SMAC +: 48] == smac_p3);
                    assert(out_desc[`DESC_TTL +: 8] == ttl_p3);
                end else if ($past(lpm_valid) && !$past(lpm_hit)) begin
                    assert(out_desc[`DESC_DROP] == 1'b1);
                    assert(out_desc[`DESC_EGRESS +: 8] == 8'd0);
                end else if ($past(lpm_valid) && $past(lpm_hit)) begin
                    assert(out_desc[`DESC_DROP] == 1'b0);
                    assert(out_desc[`DESC_TTL +: 8] == (ttl_p3 - 8'd1));
                    assert(out_desc[`DESC_DMAC +: 48] == smac_p3);
                    assert(out_desc[`DESC_SMAC +: 48] == dmac_p3);
                    assert(out_desc[`DESC_EGRESS +: 8] == $past(lpm_egress));
                end
            end
        end
    end
endmodule
