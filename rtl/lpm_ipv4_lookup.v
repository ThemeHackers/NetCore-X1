`timescale 1ns/1ps
`include "netcore_pkg.vh"
module lpm_ipv4_lookup #(
    parameter IDX_W = `LPM_IDX_W
) (
    input  wire             clk,
    input  wire             rst_n,
    input  wire             lookup_valid,
    input  wire [31:0]      lookup_ip,
    output reg              hit_o,
    output reg  [7:0]       egress_o,
    output reg              valid_o,
    input  wire             cfg_we,
    input  wire [31:0]      cfg_prefix,
    input  wire [5:0]       cfg_plen,
    input  wire [7:0]       cfg_egress,
    input  wire [IDX_W-1:0] cfg_index,
    input  wire             cfg_valid_i
);
    localparam DEPTH = (1 << IDX_W);

    reg [31:0]       pref_mem [0:DEPTH-1];
    reg [31:0]       mask_mem [0:DEPTH-1];
    reg [5:0]        plen_mem [0:DEPTH-1];
    reg [7:0]        egr_mem  [0:DEPTH-1];
    reg [DEPTH-1:0]  vld_mem;

    wire [31:0] cfg_mask_c = cfg_plen[5] ? 32'hFFFF_FFFF : ~(32'hFFFF_FFFF >> cfg_plen[4:0]);

    wire [DEPTH-1:0] match_vec;
    genvar gi;
    generate
        for (gi = 0; gi < DEPTH; gi = gi + 1) begin : gen_lpm_entry
            assign match_vec[gi] = vld_mem[gi] && ((lookup_ip & mask_mem[gi]) == pref_mem[gi]);
        end
    endgenerate

    wire [7:0]  l1_f;
    wire [47:0] l1_p;
    wire [63:0] l1_e;
    wire [3:0]  l2_f;
    wire [23:0] l2_p;
    wire [31:0] l2_e;
    wire [1:0]  l3_f;
    wire [11:0] l3_p;
    wire [15:0] l3_e;

    reg [7:0]  l1_f_r;
    reg [47:0] l1_p_r;
    reg [63:0] l1_e_r;
    reg        v1_r;

    reg [3:0]  l2_f_r;
    reg [23:0] l2_p_r;
    reg [31:0] l2_e_r;
    reg        v2_r;

    genvar gt;
    generate
        for (gt = 0; gt < 8; gt = gt + 1) begin : gen_l1
            wire       fa   = match_vec[gt*2];
            wire       fb   = match_vec[gt*2+1];
            wire [5:0] pa   = plen_mem[gt*2];
            wire [5:0] pb   = plen_mem[gt*2+1];
            wire [7:0] ea   = egr_mem[gt*2];
            wire [7:0] eb   = egr_mem[gt*2+1];
            wire       selb = fb && (!fa || (pb > pa));
            assign l1_f[gt]        = fa | fb;
            assign l1_p[gt*6 +: 6] = selb ? pb : pa;
            assign l1_e[gt*8 +: 8] = selb ? eb : ea;
        end
        for (gt = 0; gt < 4; gt = gt + 1) begin : gen_l2
            wire       fa   = l1_f_r[gt*2];
            wire       fb   = l1_f_r[gt*2+1];
            wire [5:0] pa   = l1_p_r[(gt*2)*6 +: 6];
            wire [5:0] pb   = l1_p_r[(gt*2+1)*6 +: 6];
            wire [7:0] ea   = l1_e_r[(gt*2)*8 +: 8];
            wire [7:0] eb   = l1_e_r[(gt*2+1)*8 +: 8];
            wire       selb = fb && (!fa || (pb > pa));
            assign l2_f[gt]        = fa | fb;
            assign l2_p[gt*6 +: 6] = selb ? pb : pa;
            assign l2_e[gt*8 +: 8] = selb ? eb : ea;
        end
        for (gt = 0; gt < 2; gt = gt + 1) begin : gen_l3
            wire       fa   = l2_f_r[gt*2];
            wire       fb   = l2_f_r[gt*2+1];
            wire [5:0] pa   = l2_p_r[(gt*2)*6 +: 6];
            wire [5:0] pb   = l2_p_r[(gt*2+1)*6 +: 6];
            wire [7:0] ea   = l2_e_r[(gt*2)*8 +: 8];
            wire [7:0] eb   = l2_e_r[(gt*2+1)*8 +: 8];
            wire       selb = fb && (!fa || (pb > pa));
            assign l3_f[gt]        = fa | fb;
            assign l3_p[gt*6 +: 6] = selb ? pb : pa;
            assign l3_e[gt*8 +: 8] = selb ? eb : ea;
        end
    endgenerate

    wire       sel_top    = l3_f[1] && (!l3_f[0] || (l3_p[11:6] > l3_p[5:0]));
    wire       found_c    = l3_f[0] | l3_f[1];
    wire [7:0] best_egr_c = sel_top ? l3_e[15:8] : l3_e[7:0];

    integer ri;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            v1_r     <= 1'b0;
            l1_f_r   <= 8'd0;
            l1_p_r   <= 48'd0;
            l1_e_r   <= 64'd0;
            v2_r     <= 1'b0;
            l2_f_r   <= 4'd0;
            l2_p_r   <= 24'd0;
            l2_e_r   <= 32'd0;
            hit_o    <= 1'b0;
            egress_o <= 8'd0;
            valid_o  <= 1'b0;
            vld_mem  <= {DEPTH{1'b0}};
            for (ri = 0; ri < DEPTH; ri = ri + 1) begin
                pref_mem[ri] <= 32'd0;
                mask_mem[ri] <= 32'd0;
                plen_mem[ri] <= 6'd0;
                egr_mem[ri]  <= 8'd0;
            end
        end else begin
            v1_r     <= lookup_valid;
            l1_f_r   <= lookup_valid ? l1_f : 8'd0;
            l1_p_r   <= lookup_valid ? l1_p : 48'd0;
            l1_e_r   <= lookup_valid ? l1_e : 64'd0;
            v2_r     <= v1_r;
            l2_f_r   <= v1_r ? l2_f : 4'd0;
            l2_p_r   <= v1_r ? l2_p : 24'd0;
            l2_e_r   <= v1_r ? l2_e : 32'd0;
            valid_o  <= v2_r;
            hit_o    <= v2_r && found_c;
            egress_o <= (v2_r && found_c) ? best_egr_c : 8'd0;
            if (cfg_we) begin
                pref_mem[cfg_index] <= cfg_prefix & cfg_mask_c;
                mask_mem[cfg_index] <= cfg_mask_c;
                plen_mem[cfg_index] <= cfg_plen;
                egr_mem[cfg_index]  <= cfg_egress;
                for (ri = 0; ri < DEPTH; ri = ri + 1) begin
                    if (cfg_index == ri[IDX_W-1:0])
                        vld_mem[ri] <= cfg_valid_i;
                end
            end
        end
    end
endmodule
