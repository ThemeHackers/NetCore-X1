`timescale 1ns/1ps
// crypto_policy_exact.v - Exact-match table {dst_ip, dport}. Result registered 1 cycle after lookup.
// The crypto offload bit is ORed in by the top-level Stage-3 register.
`include "netcore_pkg.vh"
module crypto_policy_exact #(
    parameter DEPTH = 16
) (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        lookup_valid,
    input  wire [31:0] lookup_ip,
    input  wire [15:0] lookup_dport,
    input  wire        lookup_l4_valid,
    output reg         hit_o,
    output reg         valid_o,
    input  wire        cfg_we,
    input  wire [31:0] cfg_ip,
    input  wire [15:0] cfg_dport,
    input  wire [7:0]  cfg_index,
    input  wire        cfg_valid_i
);
    reg [31:0] ip_mem   [0:DEPTH-1];
    reg [15:0] port_mem [0:DEPTH-1];
    reg        vld_mem  [0:DEPTH-1];
    integer i;
    reg found;
`ifndef SYNTHESIS
    initial begin
        for (i = 0; i < DEPTH; i = i + 1) begin
            ip_mem[i] = 0; port_mem[i] = 0; vld_mem[i] = 0;
        end
    end
`endif
    // Blocking assignments below target only local search temporaries.
    /* verilator lint_off BLKSEQ */
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            hit_o <= 0; valid_o <= 0;
        end else begin
            valid_o <= lookup_valid;
            hit_o <= 1'b0;
            found = 1'b0;
            for (i = 0; i < DEPTH; i = i + 1) begin
                if (vld_mem[i] && (ip_mem[i] == lookup_ip) &&
                    (port_mem[i] == lookup_dport))
                    found = 1'b1;
            end
            if (lookup_valid && lookup_l4_valid && found)
                hit_o <= 1'b1;
            if (cfg_we && (cfg_index < DEPTH)) begin
                ip_mem[cfg_index[3:0]]   <= cfg_ip;
                port_mem[cfg_index[3:0]] <= cfg_dport;
                vld_mem[cfg_index[3:0]]  <= cfg_valid_i;
            end
        end
    end
endmodule
