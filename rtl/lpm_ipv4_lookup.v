`timescale 1ns/1ps
// lpm_ipv4_lookup.v - IPv4 longest-prefix match. Longest plen wins, ties -> lowest index.
// Result registered 1 cycle after lookup. Behavioral model (see docs/architecture.md).
`include "netcore_pkg.vh"
module lpm_ipv4_lookup #(
    parameter DEPTH = 16
) (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        lookup_valid,
    input  wire [31:0] lookup_ip,
    output reg         hit_o,
    output reg  [7:0]  egress_o,
    output reg         valid_o,
    // config write
    input  wire        cfg_we,
    input  wire [31:0] cfg_prefix,
    input  wire [5:0]  cfg_plen,
    input  wire [7:0]  cfg_egress,
    input  wire [7:0]  cfg_index,     // up to 255 (DEPTH<=256)
    input  wire        cfg_valid_i
);
    reg [31:0] pref_mem [0:DEPTH-1];
    reg [5:0]  plen_mem [0:DEPTH-1];
    reg [7:0]  egr_mem  [0:DEPTH-1];
    reg        vld_mem  [0:DEPTH-1];

    integer i;
    reg        found;
    reg [5:0]  best_plen;
    reg [7:0]  best_egr;
    reg [31:0] mask;
`ifndef SYNTHESIS
    initial begin
        for (i = 0; i < DEPTH; i = i + 1) begin
            pref_mem[i] = 0; plen_mem[i] = 0; egr_mem[i] = 0; vld_mem[i] = 0;
        end
    end
`endif

    // Blocking assignments below target only local search temporaries.
    /* verilator lint_off BLKSEQ */
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            hit_o <= 0; egress_o <= 0; valid_o <= 0;
        end else begin
            valid_o <= lookup_valid;
            hit_o <= 1'b0; egress_o <= 8'd0;
            found = 1'b0; best_plen = 6'd0; best_egr = 8'd0;
            for (i = 0; i < DEPTH; i = i + 1) begin
                if (vld_mem[i]) begin
                    mask = (plen_mem[i] == 6'd0) ? 32'h0 :
                           (plen_mem[i] >= 6'd32) ? 32'hFFFF_FFFF :
                           (32'hFFFF_FFFF << (6'd32 - plen_mem[i]));
                    if ((lookup_ip & mask) == (pref_mem[i] & mask)) begin
                        if (!found || (plen_mem[i] > best_plen)) begin
                            found = 1'b1;
                            best_plen = plen_mem[i];
                            best_egr = egr_mem[i];
                        end
                        // equal plen: keep earlier (lowest index) winner
                    end
                end
            end
            if (lookup_valid && found) begin
                hit_o <= 1'b1;
                egress_o <= best_egr;
            end
            if (cfg_we && (cfg_index < DEPTH)) begin
                pref_mem[cfg_index[3:0]] <= cfg_prefix;
                plen_mem[cfg_index[3:0]] <= cfg_plen;
                egr_mem[cfg_index[3:0]] <= cfg_egress;
                vld_mem[cfg_index[3:0]] <= cfg_valid_i;
            end
        end
    end
endmodule
