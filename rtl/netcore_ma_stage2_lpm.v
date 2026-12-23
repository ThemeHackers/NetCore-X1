`timescale 1ns/1ps
// netcore_ma_stage2_lpm.v - Stage 2: delay-matched to LPM result; on hit swap MACs,
// TTL-1, set egress, update checksum by RFC 1624. Miss or incoming drop -> drop, egress 0.
`include "netcore_pkg.vh"
module netcore_ma_stage2_lpm #(
    parameter LPM_LATENCY = 1
) (
    input  wire                  clk,
    input  wire                  rst_n,
    input  wire                  in_valid,
    input  wire [`PHV_W-1:0]     in_phv,
    input  wire                  lpm_valid,
    input  wire                  lpm_hit,
    input  wire [7:0]            lpm_egress,
    output reg                   out_valid,
    output reg  [`PHV_W-1:0]     out_phv
);
    // RFC1624 one's-complement add with end-around carry (16-bit)
    function [15:0] oc_add;
        input [15:0] a;
        input [15:0] b;
        reg [16:0] s;
        begin
            s = {1'b0, a} + {1'b0, b};
            s = s[15:0] + {15'd0, s[16]}; // end-around carry fold
            s = s[15:0] + {15'd0, s[16]};
            oc_add = s[15:0];
        end
    endfunction
    function [15:0] rfc1624;
        input [15:0] hc;
        input [15:0] m_old;
        input [15:0] m_new;
        reg [15:0] s;
        begin
            s = oc_add(~hc, ~m_old);
            s = oc_add(s, m_new);
            rfc1624 = ~s;
        end
    endfunction

    reg [`PHV_W-1:0] dly0, dly1;
    reg              v0, v1;
    // Tap aligns the PHV with the registered LPM result (LPM_LATENCY=1:
    // stage input -> output is 2 cycles incl. this output register).
    wire [`PHV_W-1:0] tap  = (LPM_LATENCY <= 0) ? in_phv :
                            (LPM_LATENCY == 1) ? dly0 : dly1;
    wire              tap_v = (LPM_LATENCY <= 0) ? in_valid :
                              (LPM_LATENCY == 1) ? v0 : v1;

    wire already_dropped = tap[`PHV_DROP] | tap[`PHV_PDROP] | !tap[`PHV_ISIPV4];
    wire [7:0]  old_ttl  = tap[`PHV_TTL +: 8];
    wire [7:0]  new_ttl  = old_ttl - 8'd1;
    wire [15:0] new_csum = rfc1624(tap[`PHV_CSUM +: 16],
                                   {old_ttl, tap[`PHV_PROTO +: 8]},
                                   {new_ttl, tap[`PHV_PROTO +: 8]});

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            dly0 <= 0; dly1 <= 0; v0 <= 0; v1 <= 0;
            out_valid <= 1'b0;
            out_phv <= {`PHV_W{1'b0}};
        end else begin
            dly0 <= in_phv; v0 <= in_valid;
            dly1 <= dly0;   v1 <= v0;
            out_valid <= tap_v;
            out_phv   <= tap;
            if (tap_v) begin
                if (already_dropped) begin
                    out_phv[`PHV_DROP] <= 1'b1;
                    out_phv[`PHV_EGRESS +: 8] <= 8'd0;
                end else if (lpm_valid && lpm_hit) begin
                    out_phv[`PHV_SMAC +: 48] <= tap[`PHV_DMAC +: 48];
                    out_phv[`PHV_DMAC +: 48] <= tap[`PHV_SMAC +: 48];
                    out_phv[`PHV_TTL +: 8]   <= new_ttl;
                    out_phv[`PHV_CSUM +: 16] <= new_csum;
                    out_phv[`PHV_EGRESS +: 8] <= lpm_egress;
                end else if (lpm_valid && !lpm_hit) begin
                    out_phv[`PHV_DROP] <= 1'b1;
                    out_phv[`PHV_EGRESS +: 8] <= 8'd0;
                end
            end
        end
    end
endmodule
