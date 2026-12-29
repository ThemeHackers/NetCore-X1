`timescale 1ns/1ps
`include "netcore_pkg.vh"
module netcore_ma_stage2_lpm #(
    parameter LPM_LATENCY = 3
) (
    input  wire                  clk,
    input  wire                  rst_n,
    input  wire                  in_valid,
    input  wire [`PHV_W-1:0]     in_phv,
    input  wire                  lpm_valid,
    input  wire                  lpm_hit,
    input  wire [7:0]            lpm_egress,
    output reg                   out_valid,
    output reg                   out_l4_valid,
    output reg  [31:0]           out_ip_dst,
    output reg  [15:0]           out_dport,
    output reg  [`DESC_W-1:0]    out_desc
);
    function [15:0] oc_add;
        input [15:0] a;
        input [15:0] b;
        reg [16:0] s;
        begin
            s      = {1'b0, a} + {1'b0, b};
            s      = {1'b0, s[15:0]} + {16'd0, s[16]};
            s      = {1'b0, s[15:0]} + {16'd0, s[16]};
            oc_add = s[15:0];
        end
    endfunction

    function [15:0] rfc1624;
        input [15:0] hc;
        input [15:0] m_old;
        input [15:0] m_new;
        reg [15:0] s;
        begin
            s       = oc_add(~hc, ~m_old);
            s       = oc_add(s, m_new);
            rfc1624 = ~s;
        end
    endfunction

    reg [`PHV_W-1:0] dly0;
    reg [`PHV_W-1:0] dly1;
    reg [`PHV_W-1:0] dly2;
    reg              v0;
    reg              v1;
    reg              v2;

    wire [`PHV_W-1:0] tap   = (LPM_LATENCY <= 0) ? in_phv :
                              (LPM_LATENCY == 1) ? dly0 :
                              (LPM_LATENCY == 2) ? dly1 : dly2;
    wire              tap_v = (LPM_LATENCY <= 0) ? in_valid :
                              (LPM_LATENCY == 1) ? v0 :
                              (LPM_LATENCY == 2) ? v1 : v2;

    wire [7:0]  old_ttl         = tap[`PHV_TTL +: 8];
    wire        already_dropped = tap[`PHV_DROP] | tap[`PHV_PDROP] | !tap[`PHV_ISIPV4] | (old_ttl <= 8'd1);
    wire [7:0]  new_ttl         = old_ttl - 8'd1;
    wire [15:0] new_csum        = rfc1624(tap[`PHV_CSUM +: 16],
                                          {old_ttl, tap[`PHV_PROTO +: 8]},
                                          {new_ttl, tap[`PHV_PROTO +: 8]});
    wire        do_fwd          = !already_dropped && lpm_valid && lpm_hit;
    wire        do_drop         = already_dropped || (lpm_valid && !lpm_hit);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            dly0         <= {`PHV_W{1'b0}};
            dly1         <= {`PHV_W{1'b0}};
            dly2         <= {`PHV_W{1'b0}};
            v0           <= 1'b0;
            v1           <= 1'b0;
            v2           <= 1'b0;
            out_valid    <= 1'b0;
            out_l4_valid <= 1'b0;
            out_ip_dst   <= 32'd0;
            out_dport    <= 16'd0;
            out_desc     <= {`DESC_W{1'b0}};
        end else begin
            dly0         <= in_phv;
            v0           <= in_valid;
            dly1         <= dly0;
            v1           <= v0;
            dly2         <= dly1;
            v2           <= v1;
            out_valid    <= tap_v;
            out_l4_valid <= tap[`PHV_L4VALID];
            out_ip_dst   <= tap[`PHV_IPDST +: 32];
            out_dport    <= tap[`PHV_DPORT +: 16];
            out_desc     <= {
                tap[`PHV_VLAN],
                tap[`PHV_CSUM +: 16],
                old_ttl,
                tap[`PHV_SMAC +: 48],
                tap[`PHV_DMAC +: 48],
                tap[`PHV_PTR +: `BUF_PTR_W],
                tap[`PHV_EGRESS +: 8],
                tap[`PHV_OFFLOAD +: 2],
                tap[`PHV_DROP]
            };
            if (tap_v) begin
                if (do_drop) begin
                    out_desc[`DESC_DROP]        <= 1'b1;
                    out_desc[`DESC_EGRESS +: 8] <= 8'd0;
                end else if (do_fwd) begin
                    out_desc[`DESC_SMAC +: 48]  <= tap[`PHV_DMAC +: 48];
                    out_desc[`DESC_DMAC +: 48]  <= tap[`PHV_SMAC +: 48];
                    out_desc[`DESC_TTL +: 8]    <= new_ttl;
                    out_desc[`DESC_CSUM +: 16]  <= new_csum;
                    out_desc[`DESC_EGRESS +: 8] <= lpm_egress;
                end
            end
        end
    end
endmodule
