`timescale 1ns/1ps
`include "netcore_pkg.vh"
module tcam_acl_lookup #(
    parameter KEY_W = `TCAM_KEY_W
) (
    input  wire                     clk,
    input  wire                     rst_n,
    input  wire                     lookup_valid,
    input  wire [KEY_W-1:0]         lookup_key,
    output reg                      hit_o,
    output reg  [1:0]               op_o,
    output reg  [1:0]               offload_o,
    output reg  [`TCAM_IDX_W-1:0]   index_o,
    output reg                      valid_o,
    input  wire                     cfg_we,
    input  wire                     cfg_shadow,
    input  wire [`TCAM_BANK_W-1:0]  cfg_bank,
    input  wire [`TCAM_ENTRY_W-1:0] cfg_entry,
    input  wire [KEY_W-1:0]         cfg_key,
    input  wire [KEY_W-1:0]         cfg_mask,
    input  wire                     cfg_valid_i,
    input  wire [1:0]               cfg_op,
    input  wire [1:0]               cfg_offload,
    input  wire                     swap_req,
    output wire                     active_shadow_o
);
    localparam BANKS  = `TCAM_BANKS;
    localparam DEPTH  = `TCAM_DEPTH;
    localparam GROUPS = `TCAM_GROUPS;
    localparam TOTAL  = 2 * BANKS * DEPTH;

    reg [KEY_W-1:0] key_mem   [0:TOTAL-1];
    reg [KEY_W-1:0] mask_mem  [0:TOTAL-1];
    reg [TOTAL-1:0] valid_mem;
    reg [1:0]       op_mem    [0:TOTAL-1];
    reg [1:0]       off_mem   [0:TOTAL-1];
    reg             active_shadow;

    assign active_shadow_o = active_shadow;

    wire                      s0_valid_0;
    wire [BANKS*GROUPS-1:0]   l1_hit_c;
    wire [BANKS*GROUPS*2-1:0] l1_idx_c;
    wire [BANKS*GROUPS*2-1:0] l1_op_c;
    wire [BANKS*GROUPS*2-1:0] l1_off_c;

    genvar gb, gg;
    generate
        for (gb = 0; gb < BANKS; gb = gb + 1) begin : gen_l1_bank
            reg [KEY_W-1:0] s0_key_r;
            reg             s0_valid_r;
            reg             s0_shadow_r;

            (* keep = 1 *) always @(posedge clk or negedge rst_n) begin
                if (!rst_n) begin
                    s0_key_r    <= {KEY_W{1'b0}};
                    s0_valid_r  <= 1'b0;
                    s0_shadow_r <= 1'b0;
                end else begin
                    s0_key_r    <= lookup_key;
                    s0_valid_r  <= lookup_valid;
                    s0_shadow_r <= active_shadow;
                end
            end

            if (gb == 0) begin : gen_s0_meta
                assign s0_valid_0 = s0_valid_r;
            end

            for (gg = 0; gg < GROUPS; gg = gg + 1) begin : gen_l1_grp
                wire [6:0] a0 = {s0_shadow_r, gb[1:0], gg[1:0], 2'd0};
                wire [6:0] a1 = {s0_shadow_r, gb[1:0], gg[1:0], 2'd1};
                wire [6:0] a2 = {s0_shadow_r, gb[1:0], gg[1:0], 2'd2};
                wire [6:0] a3 = {s0_shadow_r, gb[1:0], gg[1:0], 2'd3};

                wire m0 = s0_valid_r && valid_mem[a0] && (((key_mem[a0] ^ s0_key_r) & mask_mem[a0]) == {KEY_W{1'b0}});
                wire m1 = s0_valid_r && valid_mem[a1] && (((key_mem[a1] ^ s0_key_r) & mask_mem[a1]) == {KEY_W{1'b0}});
                wire m2 = s0_valid_r && valid_mem[a2] && (((key_mem[a2] ^ s0_key_r) & mask_mem[a2]) == {KEY_W{1'b0}});
                wire m3 = s0_valid_r && valid_mem[a3] && (((key_mem[a3] ^ s0_key_r) & mask_mem[a3]) == {KEY_W{1'b0}});

                wire [1:0] l1_slot = m0 ? 2'd0 :
                                     m1 ? 2'd1 :
                                     m2 ? 2'd2 : 2'd3;
                wire [6:0] l1_phys = {s0_shadow_r, gb[1:0], gg[1:0], l1_slot};

                assign l1_hit_c[gb*GROUPS+gg] = m0 | m1 | m2 | m3;
                assign l1_idx_c[(gb*GROUPS+gg)*2 +: 2] = l1_slot;
                assign l1_op_c[(gb*GROUPS+gg)*2 +: 2] = op_mem[l1_phys];
                assign l1_off_c[(gb*GROUPS+gg)*2 +: 2] = off_mem[l1_phys];
            end
        end
    endgenerate

    reg [BANKS*GROUPS-1:0]   l1_grp_hit;
    reg [BANKS*GROUPS*2-1:0] l1_grp_idx;
    reg [BANKS*GROUPS*2-1:0] l1_grp_op;
    reg [BANKS*GROUPS*2-1:0] l1_grp_off;
    reg                      l1_valid;

    wire [BANKS-1:0]   l2_hit_c;
    wire [BANKS*4-1:0] l2_entry_c;
    wire [BANKS*2-1:0] l2_op_c;
    wire [BANKS*2-1:0] l2_off_c;

    generate
        for (gb = 0; gb < BANKS; gb = gb + 1) begin : gen_l2_bank
            wire g0 = l1_grp_hit[gb*GROUPS+0];
            wire g1 = l1_grp_hit[gb*GROUPS+1];
            wire g2 = l1_grp_hit[gb*GROUPS+2];
            wire g3 = l1_grp_hit[gb*GROUPS+3];

            wire [1:0] o0 = l1_grp_idx[(gb*GROUPS+0)*2 +: 2];
            wire [1:0] o1 = l1_grp_idx[(gb*GROUPS+1)*2 +: 2];
            wire [1:0] o2 = l1_grp_idx[(gb*GROUPS+2)*2 +: 2];
            wire [1:0] o3 = l1_grp_idx[(gb*GROUPS+3)*2 +: 2];
            wire [1:0] p0 = l1_grp_op[(gb*GROUPS+0)*2 +: 2];
            wire [1:0] p1 = l1_grp_op[(gb*GROUPS+1)*2 +: 2];
            wire [1:0] p2 = l1_grp_op[(gb*GROUPS+2)*2 +: 2];
            wire [1:0] p3 = l1_grp_op[(gb*GROUPS+3)*2 +: 2];
            wire [1:0] f0 = l1_grp_off[(gb*GROUPS+0)*2 +: 2];
            wire [1:0] f1 = l1_grp_off[(gb*GROUPS+1)*2 +: 2];
            wire [1:0] f2 = l1_grp_off[(gb*GROUPS+2)*2 +: 2];
            wire [1:0] f3 = l1_grp_off[(gb*GROUPS+3)*2 +: 2];

            assign l2_hit_c[gb] = g0 | g1 | g2 | g3;
            assign l2_entry_c[gb*4 +: 4] = g0 ? {2'd0, o0} :
                                           g1 ? {2'd1, o1} :
                                           g2 ? {2'd2, o2} : {2'd3, o3};
            assign l2_op_c[gb*2 +: 2] = g0 ? p0 : g1 ? p1 : g2 ? p2 : p3;
            assign l2_off_c[gb*2 +: 2] = g0 ? f0 : g1 ? f1 : g2 ? f2 : f3;
        end
    endgenerate

    reg [BANKS-1:0]   l2_bank_hit;
    reg [BANKS*4-1:0] l2_bank_entry;
    reg [BANKS*2-1:0] l2_bank_op;
    reg [BANKS*2-1:0] l2_bank_off;
    reg               l2_valid;

    wire       l3_hit_c   = l2_bank_hit[0] | l2_bank_hit[1] | l2_bank_hit[2] | l2_bank_hit[3];
    wire [1:0] l3_bank_c  = l2_bank_hit[0] ? 2'd0 :
                            l2_bank_hit[1] ? 2'd1 :
                            l2_bank_hit[2] ? 2'd2 : 2'd3;
    wire [3:0] l3_entry_c = l2_bank_hit[0] ? l2_bank_entry[3:0] :
                            l2_bank_hit[1] ? l2_bank_entry[7:4] :
                            l2_bank_hit[2] ? l2_bank_entry[11:8] : l2_bank_entry[15:12];
    wire [1:0] l3_op_c    = l2_bank_hit[0] ? l2_bank_op[1:0] :
                            l2_bank_hit[1] ? l2_bank_op[3:2] :
                            l2_bank_hit[2] ? l2_bank_op[5:4] : l2_bank_op[7:6];
    wire [1:0] l3_off_c   = l2_bank_hit[0] ? l2_bank_off[1:0] :
                            l2_bank_hit[1] ? l2_bank_off[3:2] :
                            l2_bank_hit[2] ? l2_bank_off[5:4] : l2_bank_off[7:6];
    wire [6:0] cfg_phys_c = {cfg_shadow, cfg_bank, cfg_entry};

    integer ri;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            active_shadow <= 1'b0;
            valid_mem     <= {TOTAL{1'b0}};
            l1_grp_hit    <= {(BANKS*GROUPS){1'b0}};
            l1_grp_idx    <= {(BANKS*GROUPS*2){1'b0}};
            l1_grp_op     <= {(BANKS*GROUPS*2){1'b0}};
            l1_grp_off    <= {(BANKS*GROUPS*2){1'b0}};
            l1_valid      <= 1'b0;
            l2_bank_hit   <= {BANKS{1'b0}};
            l2_bank_entry <= {(BANKS*4){1'b0}};
            l2_bank_op    <= {(BANKS*2){1'b0}};
            l2_bank_off   <= {(BANKS*2){1'b0}};
            l2_valid      <= 1'b0;
            hit_o         <= 1'b0;
            op_o          <= `OP_PASS;
            offload_o     <= 2'b00;
            index_o       <= {`TCAM_IDX_W{1'b0}};
            valid_o       <= 1'b0;
        end else begin
            l1_valid   <= s0_valid_0;
            l1_grp_hit <= l1_hit_c;
            l1_grp_idx <= l1_idx_c;
            l1_grp_op  <= l1_op_c;
            l1_grp_off <= l1_off_c;

            l2_valid      <= l1_valid;
            l2_bank_hit   <= l2_hit_c;
            l2_bank_entry <= l2_entry_c;
            l2_bank_op    <= l2_op_c;
            l2_bank_off   <= l2_off_c;

            valid_o   <= l2_valid;
            hit_o     <= 1'b0;
            op_o      <= `OP_PASS;
            offload_o <= 2'b00;
            index_o   <= {`TCAM_IDX_W{1'b0}};
            if (l2_valid && l3_hit_c) begin
                hit_o     <= 1'b1;
                index_o   <= {l3_bank_c, l3_entry_c};
                op_o      <= l3_op_c;
                offload_o <= l3_off_c;
            end

            if (cfg_we) begin
                key_mem[cfg_phys_c]   <= cfg_key;
                mask_mem[cfg_phys_c]  <= cfg_mask;
                for (ri = 0; ri < TOTAL; ri = ri + 1) begin
                    if (cfg_phys_c == ri[6:0])
                        valid_mem[ri] <= cfg_valid_i;
                end
                op_mem[cfg_phys_c]    <= cfg_op;
                off_mem[cfg_phys_c]   <= cfg_offload;
            end
            if (swap_req)
                active_shadow <= ~active_shadow;
        end
    end
endmodule
