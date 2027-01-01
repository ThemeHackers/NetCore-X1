`timescale 1ns/1ps
`include "netcore_pkg.vh"
module formal_lpm_mask (
    input wire        clk,
    input wire        rst_n,
    input wire        cfg_we,
    input wire [31:0] cfg_prefix,
    input wire [5:0]  cfg_plen,
    input wire [7:0]  cfg_egress,
    input wire [3:0]  cfg_index,
    input wire        cfg_valid_i,
    input wire        lookup_valid,
    input wire [31:0] lookup_ip
);
    wire       hit_o;
    wire [7:0] egress_o;
    wire       valid_o;

    lpm_ipv4_lookup #(.IDX_W(4)) u_dut (
        .clk(clk),
        .rst_n(rst_n),
        .lookup_valid(lookup_valid),
        .lookup_ip(lookup_ip),
        .hit_o(hit_o),
        .egress_o(egress_o),
        .valid_o(valid_o),
        .cfg_we(cfg_we),
        .cfg_prefix(cfg_prefix),
        .cfg_plen(cfg_plen),
        .cfg_egress(cfg_egress),
        .cfg_index(cfg_index),
        .cfg_valid_i(cfg_valid_i)
    );

    reg [31:0] ref_pref [0:15];
    reg [31:0] ref_mask [0:15];
    reg [5:0]  ref_plen [0:15];
    reg [7:0]  ref_egr  [0:15];
    reg [15:0] ref_vld;

    wire [31:0] ref_cfg_mask = cfg_plen[5] ? 32'hFFFF_FFFF : ~(32'hFFFF_FFFF >> cfg_plen[4:0]);

    wire [15:0] ref_match;
    genvar gi;
    generate
        for (gi = 0; gi < 16; gi = gi + 1) begin : gen_ref_match
            assign ref_match[gi] = ref_vld[gi] && ((lookup_ip & ref_mask[gi]) == ref_pref[gi]);
        end
    endgenerate

    reg       ref_hit_c;
    reg [7:0] ref_egr_c;
    reg [5:0] ref_best_plen;
    integer rk;
    always @* begin
        ref_hit_c     = 1'b0;
        ref_egr_c     = 8'd0;
        ref_best_plen = 6'd0;
        for (rk = 0; rk < 16; rk = rk + 1) begin
            if (ref_match[rk] && (!ref_hit_c || (ref_plen[rk] > ref_best_plen))) begin
                ref_hit_c     = 1'b1;
                ref_egr_c     = ref_egr[rk];
                ref_best_plen = ref_plen[rk];
            end
        end
    end

    reg f_past_valid = 1'b0;
    reg exp_valid_p1;
    reg exp_hit_p1;
    reg [7:0] exp_egr_p1;
    reg exp_valid_p2;
    reg exp_hit_p2;
    reg [7:0] exp_egr_p2;
    reg exp_valid_p3;
    reg exp_hit_p3;
    reg [7:0] exp_egr_p3;
    integer ri;

    always @(posedge clk) begin
        f_past_valid <= 1'b1;
        if (!f_past_valid)
            assume(!rst_n);
        else
            assume(rst_n);
        if (!rst_n) begin
            ref_vld      <= 16'd0;
            for (ri = 0; ri < 16; ri = ri + 1) begin
                ref_pref[ri] <= 32'd0;
                ref_mask[ri] <= 32'd0;
                ref_plen[ri] <= 6'd0;
                ref_egr[ri]  <= 8'd0;
            end
            exp_valid_p1 <= 1'b0;
            exp_hit_p1   <= 1'b0;
            exp_egr_p1   <= 8'd0;
            exp_valid_p2 <= 1'b0;
            exp_hit_p2   <= 1'b0;
            exp_egr_p2   <= 8'd0;
            exp_valid_p3 <= 1'b0;
            exp_hit_p3   <= 1'b0;
            exp_egr_p3   <= 8'd0;
        end else begin
            if (cfg_we) begin
                ref_pref[cfg_index] <= cfg_prefix & ref_cfg_mask;
                ref_mask[cfg_index] <= ref_cfg_mask;
                ref_plen[cfg_index] <= cfg_plen;
                ref_egr[cfg_index]  <= cfg_egress;
                ref_vld[cfg_index]  <= cfg_valid_i;
            end
            exp_valid_p1 <= lookup_valid;
            exp_hit_p1   <= lookup_valid && ref_hit_c;
            exp_egr_p1   <= (lookup_valid && ref_hit_c) ? ref_egr_c : 8'd0;
            exp_valid_p2 <= exp_valid_p1;
            exp_hit_p2   <= exp_hit_p1;
            exp_egr_p2   <= exp_egr_p1;
            exp_valid_p3 <= exp_valid_p2;
            exp_hit_p3   <= exp_hit_p2;
            exp_egr_p3   <= exp_egr_p2;
            if (f_past_valid) begin
                assert(valid_o == exp_valid_p3);
                if (valid_o) begin
                    assert(hit_o == exp_hit_p3);
                    assert(egress_o == exp_egr_p3);
                end
            end
        end
    end
endmodule
