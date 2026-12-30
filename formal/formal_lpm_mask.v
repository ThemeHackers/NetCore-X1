`timescale 1ns/1ps
`include "netcore_pkg.vh"
module formal_lpm_mask (
    input wire        clk,
    input wire        cfg_we,
    input wire [31:0] cfg_prefix,
    input wire [5:0]  cfg_plen,
    input wire [7:0]  cfg_egress,
    input wire [3:0]  cfg_index,
    input wire        cfg_valid_i,
    input wire        lookup_valid,
    input wire [31:0] lookup_ip
);
    reg [2:0] cyc = 3'd0;
    wire rst_n = (cyc >= 3'd1);

    wire       hit_o;
    wire [7:0] egress_o;
    wire       valid_o;

    lpm_ipv4_lookup #(.IDX_W(4)) u_dut (
        .clk(clk),
        .rst_n(rst_n),
        .lookup_valid(lookup_valid && (cyc == 3'd3)),
        .lookup_ip(lookup_ip),
        .hit_o(hit_o),
        .egress_o(egress_o),
        .valid_o(valid_o),
        .cfg_we(cfg_we && ((cyc == 3'd1) || (cyc == 3'd2))),
        .cfg_prefix(cfg_prefix),
        .cfg_plen(cfg_plen),
        .cfg_egress(cfg_egress),
        .cfg_index(cfg_index),
        .cfg_valid_i(cfg_valid_i)
    );

    reg [31:0] ref_pref_0;
    reg [31:0] ref_mask_0;
    reg [7:0]  ref_egr_0;
    reg        ref_vld_0;
    reg [31:0] ref_pref_1;
    reg [31:0] ref_mask_1;
    reg [7:0]  ref_egr_1;
    reg        ref_vld_1;
    reg [5:0]  ref_plen_0;
    reg [5:0]  ref_plen_1;
    reg        exp_valid_p1;
    reg        exp_hit_p1;
    reg [7:0]  exp_egr_p1;
    reg        exp_valid_p2;
    reg        exp_hit_p2;
    reg [7:0]  exp_egr_p2;
    reg        exp_valid_p3;
    reg        exp_hit_p3;
    reg [7:0]  exp_egr_p3;

    wire [31:0] ref_cfg_mask;
    genvar gb;
    generate
        for (gb = 0; gb < 32; gb = gb + 1) begin : gen_ref_mask
            assign ref_cfg_mask[31-gb] = (cfg_plen > gb[5:0]);
        end
    endgenerate

    wire m0_c = ref_vld_0 && ((lookup_ip & ref_mask_0) == ref_pref_0);
    wire m1_c = ref_vld_1 && ((lookup_ip & ref_mask_1) == ref_pref_1);
    wire sel1_c = m1_c && (!m0_c || (ref_plen_1 > ref_plen_0));
    wire ref_hit_c = m0_c | m1_c;
    wire [7:0] ref_egr_c = sel1_c ? ref_egr_1 : ref_egr_0;

    always @(posedge clk) begin
        if (cyc < 3'd7)
            cyc <= cyc + 3'd1;

        if (!rst_n) begin
            ref_vld_0    <= 1'b0;
            ref_pref_0   <= 32'd0;
            ref_mask_0   <= 32'd0;
            ref_plen_0   <= 6'd0;
            ref_egr_0    <= 8'd0;
            ref_vld_1    <= 1'b0;
            ref_pref_1   <= 32'd0;
            ref_mask_1   <= 32'd0;
            ref_plen_1   <= 6'd0;
            ref_egr_1    <= 8'd0;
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
            assume(cfg_index <= 4'd1);
            if (cfg_we && ((cyc == 3'd1) || (cyc == 3'd2))) begin
                if (cfg_index == 4'd0) begin
                    ref_pref_0 <= cfg_prefix & ref_cfg_mask;
                    ref_mask_0 <= ref_cfg_mask;
                    ref_plen_0 <= cfg_plen;
                    ref_egr_0  <= cfg_egress;
                    ref_vld_0  <= cfg_valid_i;
                end else begin
                    ref_pref_1 <= cfg_prefix & ref_cfg_mask;
                    ref_mask_1 <= ref_cfg_mask;
                    ref_plen_1 <= cfg_plen;
                    ref_egr_1  <= cfg_egress;
                    ref_vld_1  <= cfg_valid_i;
                end
            end

            exp_valid_p1 <= lookup_valid && (cyc == 3'd3);
            exp_hit_p1   <= lookup_valid && (cyc == 3'd3) && ref_hit_c;
            exp_egr_p1   <= (lookup_valid && (cyc == 3'd3) && ref_hit_c) ? ref_egr_c : 8'd0;
            exp_valid_p2 <= exp_valid_p1;
            exp_hit_p2   <= exp_hit_p1;
            exp_egr_p2   <= exp_egr_p1;
            exp_valid_p3 <= exp_valid_p2;
            exp_hit_p3   <= exp_hit_p2;
            exp_egr_p3   <= exp_egr_p2;

            if (cyc >= 3'd2) begin
                assert(valid_o == exp_valid_p3);
                if (valid_o) begin
                    assert(hit_o == exp_hit_p3);
                    assert(egress_o == exp_egr_p3);
                end
            end
        end
    end
endmodule
