`timescale 1ns/1ps
// tcam_acl_lookup.v - Banked TCAM, 8 banks x 512 entries, 3-level pipelined priority tree.
// Key {dst_ip, dport, proto}; global index {bank, entry}, lowest wins. Two shadow sets:
// cfg writes name their set explicitly, swap_req flips the active set in one edge.
// Result is registered 3 cycles after the lookup cycle (L1/L2/L3).
`include "netcore_pkg.vh"
module tcam_acl_lookup #(
    parameter BANKS     = `TCAM_BANKS,     // 8
    parameter DEPTH     = `TCAM_DEPTH,     // 512 entries/bank
    parameter GRP_SIZE  = `TCAM_GRP_SIZE,  // 64
    parameter KEY_W     = `TCAM_KEY_W
) (
    input  wire                 clk,
    input  wire                 rst_n,

    // lookup interface (combinational key during lookup_valid cycle)
    input  wire                 lookup_valid,
    input  wire [KEY_W-1:0]     lookup_key,

    // registered result (valid 3 cycles after lookup_valid cycle)
    output reg                  hit_o,
    output reg  [1:0]           op_o,       // OP_PASS / OP_DROP / OP_OFFLOAD
    output reg  [1:0]           offload_o,  // mask to OR into offload_flags
    output reg  [11:0]          index_o,    // {bank,entry} global index
    output reg                  valid_o,

    // config write (1 entry/cycle, explicit shadow/bank/entry)
    input  wire                 cfg_we,
    input  wire                 cfg_shadow,
    input  wire [2:0]           cfg_bank,
    input  wire [8:0]           cfg_entry,
    input  wire [KEY_W-1:0]     cfg_key,
    input  wire [KEY_W-1:0]     cfg_mask,
    input  wire                 cfg_valid_i,
    input  wire [1:0]           cfg_op,
    input  wire [1:0]           cfg_offload,

    // atomic shadow swap (1-cycle pulse)
    input  wire                 swap_req,
    output wire                 active_shadow_o
);
    localparam GROUPS = DEPTH / GRP_SIZE;          // 8
    localparam TOTAL  = 2 * BANKS * DEPTH;         // 2 shadow sets

    reg [KEY_W-1:0] key_mem  [0:TOTAL-1];
    reg [KEY_W-1:0] mask_mem [0:TOTAL-1];
    reg             valid_mem[0:TOTAL-1];
    reg [1:0]       op_mem   [0:TOTAL-1];
    reg [1:0]       off_mem  [0:TOTAL-1];
    reg             active_shadow;

    assign active_shadow_o = active_shadow;

    // ---- L1 registers: per bank x group winner ----
    reg [BANKS*GROUPS-1:0]   l1_grp_hit;
    reg [BANKS*GROUPS*6-1:0] l1_grp_idx;
    reg                      l1_valid;
    reg                      l1_shadow;
    // ---- L2 registers: per bank winner ----
    reg [BANKS-1:0]          l2_bank_hit;
    reg [BANKS*9-1:0]        l2_bank_entry;
    reg                      l2_valid;
    reg                      l2_shadow;

    integer bi, gi, ei, b2, g2;
    // Upper bits of the physical index are always zero by construction.
    /* verilator lint_off UNUSEDSIGNAL */
    integer phys;         // physical entry index (0..2*BANKS*DEPTH-1)
    /* verilator lint_on UNUSEDSIGNAL */
    reg        found;
    reg [5:0]  found_off;
    reg [8:0]  cur_entry;
    reg [6:0]  tmp_bank_entry;

    // Blocking assignments below target only local search temporaries.
    /* verilator lint_off BLKSEQ */
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            active_shadow <= 1'b0;
            l1_grp_hit <= 0; l1_grp_idx <= 0; l1_valid <= 0; l1_shadow <= 0;
            l2_bank_hit <= 0; l2_bank_entry <= 0; l2_valid <= 0; l2_shadow <= 0;
            hit_o <= 0; op_o <= `OP_PASS; offload_o <= 0; index_o <= 0; valid_o <= 0;
        end else begin
            // ---------- L3: cross-bank lowest + action read (from L2) ----------
            valid_o <= l2_valid;
            hit_o <= 1'b0; op_o <= `OP_PASS; offload_o <= 2'b00; index_o <= 12'd0;
            found = 1'b0; found_off = 6'd0; cur_entry = 9'd0; tmp_bank_entry = 7'd0;
            for (b2 = 0; b2 < BANKS; b2 = b2 + 1) begin
                if (!found && l2_bank_hit[b2]) begin
                    found = 1'b1;
                    tmp_bank_entry = b2[6:0];
                    cur_entry = l2_bank_entry[b2*9 +: 9];
                end
            end
            if (l2_valid && found) begin
                hit_o    <= 1'b1;
                index_o  <= {tmp_bank_entry[2:0], cur_entry};
                phys = ((l2_shadow ? BANKS*DEPTH : 0) + tmp_bank_entry*DEPTH + {23'd0, cur_entry});
                op_o     <= op_mem[phys];
                offload_o<= off_mem[phys];
            end

            // ---------- L2: per-bank lowest group (from L1) ----------
            l2_valid  <= l1_valid;
            l2_shadow <= l1_shadow;
            l2_bank_hit <= {BANKS{1'b0}};
            l2_bank_entry <= {(BANKS*9){1'b0}};
            for (b2 = 0; b2 < BANKS; b2 = b2 + 1) begin
                found = 1'b0; found_off = 6'd0;
                for (g2 = 0; g2 < GROUPS; g2 = g2 + 1) begin
                    if (!found && l1_grp_hit[b2*GROUPS+g2]) begin
                        found = 1'b1;
                        found_off = l1_grp_idx[(b2*GROUPS+g2)*6 +: 6];
                        tmp_bank_entry = g2[6:0];
                    end
                end
                if (found) begin
                    l2_bank_hit[b2] <= 1'b1;
                    l2_bank_entry[b2*9 +: 9] <= {tmp_bank_entry[2:0], found_off};
                end
            end

            // ---------- L1: per-bank per-group 64->6 (from live inputs) ----------
            // Compare only on lookup_valid cycles; bubbles flow via l1_valid.
            l1_valid  <= lookup_valid;
            l1_shadow <= active_shadow;
            l1_grp_hit <= {(BANKS*GROUPS){1'b0}};
            l1_grp_idx <= {(BANKS*GROUPS*6){1'b0}};
            for (bi = 0; bi < BANKS; bi = bi + 1) begin
              if (lookup_valid) begin
                for (gi = 0; gi < GROUPS; gi = gi + 1) begin
                    found = 1'b0; found_off = 6'd0;
                    for (ei = 0; ei < GRP_SIZE; ei = ei + 1) begin
                        if (!found) begin
                            phys = ((active_shadow ? BANKS*DEPTH : 0) + bi*DEPTH + (gi*GRP_SIZE + ei));
                            if (valid_mem[phys] &&
                                ((key_mem[phys] & mask_mem[phys]) == (lookup_key & mask_mem[phys]))) begin
                                found = 1'b1;
                                found_off = ei[5:0];
                            end
                        end
                    end
                    if (found) begin
                        l1_grp_hit[bi*GROUPS+gi] <= 1'b1;
                        l1_grp_idx[(bi*GROUPS+gi)*6 +: 6] <= found_off;
                    end
                end
              end
            end

            // ---------- config write & atomic swap ----------
            if (cfg_we) begin
                phys = ((cfg_shadow ? BANKS*DEPTH : 0) +
                        cfg_bank*DEPTH + {23'd0, cfg_entry});
                key_mem[phys]   <= cfg_key;
                mask_mem[phys]  <= cfg_mask;
                valid_mem[phys] <= cfg_valid_i;
                op_mem[phys]    <= cfg_op;
                off_mem[phys]   <= cfg_offload;
            end
            if (swap_req)
                active_shadow <= ~active_shadow;
        end
    end

    integer mi;
    // simulation power-on state: all entries invalid
`ifndef SYNTHESIS
    initial begin
        for (mi = 0; mi < TOTAL; mi = mi + 1) begin
            valid_mem[mi] = 1'b0;
            key_mem[mi]   = {KEY_W{1'b0}};
            mask_mem[mi]  = {KEY_W{1'b0}};
            op_mem[mi]    = `OP_PASS;
            off_mem[mi]   = 2'b00;
        end
    end
`endif
endmodule
