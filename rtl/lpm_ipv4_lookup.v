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

    reg [DEPTH*32-1:0] pref_flat;
    reg [DEPTH*6-1:0]  plen_flat;
    reg [DEPTH*8-1:0]  egr_flat;
    reg [DEPTH-1:0]    vld_mem;

    wire [DEPTH-1:0] match_vec;

    genvar gi, mb;
    generate
        for (gi = 0; gi < DEPTH; gi = gi + 1) begin : gen_lpm_entry
            wire [5:0]  e_plen = plen_flat[gi*6 +: 6];
            wire [31:0] e_pref = pref_flat[gi*32 +: 32];
            wire [31:0] e_mask;
            for (mb = 0; mb < 32; mb = mb + 1) begin : gen_mask_bit
                assign e_mask[31-mb] = (e_plen > mb[5:0]);
            end
            assign match_vec[gi] = vld_mem[gi] && ((lookup_ip & e_mask) == (e_pref & e_mask));
        end
    endgenerate

    integer   ci;
    reg       found_c;
    reg [5:0] best_plen_c;
    reg [7:0] best_egr_c;

    always @* begin
        found_c     = 1'b0;
        best_plen_c = 6'd0;
        best_egr_c  = 8'd0;
        for (ci = 0; ci < DEPTH; ci = ci + 1) begin
            if (match_vec[ci] && (!found_c || (plen_flat[ci*6 +: 6] > best_plen_c))) begin
                found_c     = 1'b1;
                best_plen_c = plen_flat[ci*6 +: 6];
                best_egr_c  = egr_flat[ci*8 +: 8];
            end
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            hit_o     <= 1'b0;
            egress_o  <= 8'd0;
            valid_o   <= 1'b0;
            vld_mem   <= {DEPTH{1'b0}};
            pref_flat <= {(DEPTH*32){1'b0}};
            plen_flat <= {(DEPTH*6){1'b0}};
            egr_flat  <= {(DEPTH*8){1'b0}};
        end else begin
            valid_o  <= lookup_valid;
            hit_o    <= lookup_valid && found_c;
            egress_o <= (lookup_valid && found_c) ? best_egr_c : 8'd0;
            if (cfg_we) begin
                pref_flat[cfg_index*32 +: 32] <= cfg_prefix;
                plen_flat[cfg_index*6 +: 6]   <= cfg_plen;
                egr_flat[cfg_index*8 +: 8]    <= cfg_egress;
                vld_mem[cfg_index]            <= cfg_valid_i;
            end
        end
    end
endmodule
