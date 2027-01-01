`timescale 1ns/1ps
`include "netcore_pkg.vh"
module formal_tcam_acl (
    input wire                    clk,
    input wire                    rst_n,
    input wire                    lookup_valid,
    input wire                    lookup_key,
    input wire                    cfg_we,
    input wire                    cfg_shadow,
    input wire [`TCAM_BANK_W-1:0] cfg_bank,
    input wire [`TCAM_ENTRY_W-1:0] cfg_entry,
    input wire                    cfg_key,
    input wire                    cfg_mask,
    input wire                    cfg_valid_i,
    input wire [1:0]              cfg_op,
    input wire [1:0]              cfg_offload,
    input wire                    swap_req
);
    wire                     hit_o;
    wire [1:0]               op_o;
    wire [1:0]               offload_o;
    wire [`TCAM_IDX_W-1:0]   index_o;
    wire                     valid_o;
    wire                     active_shadow_o;

    tcam_acl_lookup #(.KEY_W(1)) dut (
        .clk(clk),
        .rst_n(rst_n),
        .lookup_valid(lookup_valid),
        .lookup_key(lookup_key),
        .hit_o(hit_o),
        .op_o(op_o),
        .offload_o(offload_o),
        .index_o(index_o),
        .valid_o(valid_o),
        .cfg_we(cfg_we),
        .cfg_shadow(cfg_shadow),
        .cfg_bank(cfg_bank),
        .cfg_entry(cfg_entry),
        .cfg_key(cfg_key),
        .cfg_mask(cfg_mask),
        .cfg_valid_i(cfg_valid_i),
        .cfg_op(cfg_op),
        .cfg_offload(cfg_offload),
        .swap_req(swap_req),
        .active_shadow_o(active_shadow_o)
    );

    reg ref_key  [0:127];
    reg ref_mask [0:127];
    reg [1:0] ref_op   [0:127];
    reg [1:0] ref_off  [0:127];
    reg [127:0] ref_vld;

    reg         ref_active;
    reg         r0_valid;
    reg         r0_key;
    reg         r0_shadow;

    wire [6:0] cfg_phys = {cfg_shadow, cfg_bank, cfg_entry};

    wire [127:0] ref_match;
    genvar gi;
    generate
        for (gi = 0; gi < 128; gi = gi + 1) begin : gen_ref_match
            assign ref_match[gi] = r0_valid && (gi[6] == r0_shadow) && ref_vld[gi] &&
                                   (((ref_key[gi] ^ r0_key) & ref_mask[gi]) == 1'b0);
        end
    endgenerate

    reg [31:0] rg_hit;
    reg [63:0] rg_slot;
    reg [63:0] rg_op;
    reg [63:0] rg_off;
    integer gr;
    always @* begin
        for (gr = 0; gr < 32; gr = gr + 1) begin
            rg_hit[gr] = |ref_match[gr*4 +: 4];
            if (ref_match[gr*4]) begin
                rg_slot[gr*2 +: 2] = 2'd0;
                rg_op[gr*2 +: 2]   = ref_op[gr*4];
                rg_off[gr*2 +: 2]  = ref_off[gr*4];
            end else if (ref_match[gr*4+1]) begin
                rg_slot[gr*2 +: 2] = 2'd1;
                rg_op[gr*2 +: 2]   = ref_op[gr*4+1];
                rg_off[gr*2 +: 2]  = ref_off[gr*4+1];
            end else if (ref_match[gr*4+2]) begin
                rg_slot[gr*2 +: 2] = 2'd2;
                rg_op[gr*2 +: 2]   = ref_op[gr*4+2];
                rg_off[gr*2 +: 2]  = ref_off[gr*4+2];
            end else begin
                rg_slot[gr*2 +: 2] = 2'd3;
                rg_op[gr*2 +: 2]   = ref_op[gr*4+3];
                rg_off[gr*2 +: 2]  = ref_off[gr*4+3];
            end
        end
    end

    reg [3:0] rb_hit;
    reg [7:0] rb_grp;
    reg [7:0] rb_slot;
    reg [7:0] rb_op;
    reg [7:0] rb_off;
    integer bk;
    always @* begin
        for (bk = 0; bk < 4; bk = bk + 1) begin
            rb_hit[bk] = 1'b0;
            rb_grp[bk*2 +: 2]  = 2'd0;
            rb_slot[bk*2 +: 2] = 2'd0;
            rb_op[bk*2 +: 2]   = `OP_PASS;
            rb_off[bk*2 +: 2]  = 2'b00;
            if (rg_hit[bk*4]) begin
                rb_hit[bk] = 1'b1;
                rb_grp[bk*2 +: 2]  = 2'd0;
                rb_slot[bk*2 +: 2] = rg_slot[(bk*4)*2 +: 2];
                rb_op[bk*2 +: 2]   = rg_op[(bk*4)*2 +: 2];
                rb_off[bk*2 +: 2]  = rg_off[(bk*4)*2 +: 2];
            end else if (rg_hit[bk*4+1]) begin
                rb_hit[bk] = 1'b1;
                rb_grp[bk*2 +: 2]  = 2'd1;
                rb_slot[bk*2 +: 2] = rg_slot[(bk*4+1)*2 +: 2];
                rb_op[bk*2 +: 2]   = rg_op[(bk*4+1)*2 +: 2];
                rb_off[bk*2 +: 2]  = rg_off[(bk*4+1)*2 +: 2];
            end else if (rg_hit[bk*4+2]) begin
                rb_hit[bk] = 1'b1;
                rb_grp[bk*2 +: 2]  = 2'd2;
                rb_slot[bk*2 +: 2] = rg_slot[(bk*4+2)*2 +: 2];
                rb_op[bk*2 +: 2]   = rg_op[(bk*4+2)*2 +: 2];
                rb_off[bk*2 +: 2]  = rg_off[(bk*4+2)*2 +: 2];
            end else if (rg_hit[bk*4+3]) begin
                rb_hit[bk] = 1'b1;
                rb_grp[bk*2 +: 2]  = 2'd3;
                rb_slot[bk*2 +: 2] = rg_slot[(bk*4+3)*2 +: 2];
                rb_op[bk*2 +: 2]   = rg_op[(bk*4+3)*2 +: 2];
                rb_off[bk*2 +: 2]  = rg_off[(bk*4+3)*2 +: 2];
            end else if (rg_hit[16+bk*4]) begin
                rb_hit[bk] = 1'b1;
                rb_grp[bk*2 +: 2]  = 2'd0;
                rb_slot[bk*2 +: 2] = rg_slot[(16+bk*4)*2 +: 2];
                rb_op[bk*2 +: 2]   = rg_op[(16+bk*4)*2 +: 2];
                rb_off[bk*2 +: 2]  = rg_off[(16+bk*4)*2 +: 2];
            end else if (rg_hit[16+bk*4+1]) begin
                rb_hit[bk] = 1'b1;
                rb_grp[bk*2 +: 2]  = 2'd1;
                rb_slot[bk*2 +: 2] = rg_slot[(16+bk*4+1)*2 +: 2];
                rb_op[bk*2 +: 2]   = rg_op[(16+bk*4+1)*2 +: 2];
                rb_off[bk*2 +: 2]  = rg_off[(16+bk*4+1)*2 +: 2];
            end else if (rg_hit[16+bk*4+2]) begin
                rb_hit[bk] = 1'b1;
                rb_grp[bk*2 +: 2]  = 2'd2;
                rb_slot[bk*2 +: 2] = rg_slot[(16+bk*4+2)*2 +: 2];
                rb_op[bk*2 +: 2]   = rg_op[(16+bk*4+2)*2 +: 2];
                rb_off[bk*2 +: 2]  = rg_off[(16+bk*4+2)*2 +: 2];
            end else if (rg_hit[16+bk*4+3]) begin
                rb_hit[bk] = 1'b1;
                rb_grp[bk*2 +: 2]  = 2'd3;
                rb_slot[bk*2 +: 2] = rg_slot[(16+bk*4+3)*2 +: 2];
                rb_op[bk*2 +: 2]   = rg_op[(16+bk*4+3)*2 +: 2];
                rb_off[bk*2 +: 2]  = rg_off[(16+bk*4+3)*2 +: 2];
            end
        end
    end

    reg       ref_hit_c;
    reg [5:0] ref_idx_c;
    reg [1:0] ref_op_c;
    reg [1:0] ref_off_c;
    always @* begin
        ref_hit_c = 1'b0;
        ref_idx_c = 6'd0;
        ref_op_c  = `OP_PASS;
        ref_off_c = 2'b00;
        if (rb_hit[0]) begin
            ref_hit_c = 1'b1;
            ref_idx_c = {2'd0, rb_grp[1:0], rb_slot[1:0]};
            ref_op_c  = rb_op[1:0];
            ref_off_c = rb_off[1:0];
        end else if (rb_hit[1]) begin
            ref_hit_c = 1'b1;
            ref_idx_c = {2'd1, rb_grp[3:2], rb_slot[3:2]};
            ref_op_c  = rb_op[3:2];
            ref_off_c = rb_off[3:2];
        end else if (rb_hit[2]) begin
            ref_hit_c = 1'b1;
            ref_idx_c = {2'd2, rb_grp[5:4], rb_slot[5:4]};
            ref_op_c  = rb_op[5:4];
            ref_off_c = rb_off[5:4];
        end else if (rb_hit[3]) begin
            ref_hit_c = 1'b1;
            ref_idx_c = {2'd3, rb_grp[7:6], rb_slot[7:6]};
            ref_op_c  = rb_op[7:6];
            ref_off_c = rb_off[7:6];
        end
    end

    reg f_past_valid = 1'b0;
    reg exp_v1;
    reg exp_hit1;
    reg [5:0] exp_idx1;
    reg [1:0] exp_op1;
    reg [1:0] exp_off1;
    reg exp_v2;
    reg exp_hit2;
    reg [5:0] exp_idx2;
    reg [1:0] exp_op2;
    reg [1:0] exp_off2;
    reg exp_v3;
    reg exp_hit3;
    reg [5:0] exp_idx3;
    reg [1:0] exp_op3;
    reg [1:0] exp_off3;
    integer ri;

    always @(posedge clk) begin
        f_past_valid <= 1'b1;
        if (!f_past_valid) begin
            assume(!rst_n);
            ref_active <= 1'b0;
            ref_vld    <= 128'd0;
            for (ri = 0; ri < 128; ri = ri + 1) begin
                ref_key[ri]  <= 1'b0;
                ref_mask[ri] <= 1'b0;
                ref_op[ri]   <= `OP_PASS;
                ref_off[ri]  <= 2'b00;
            end
            r0_valid  <= 1'b0;
            r0_key    <= 1'b0;
            r0_shadow <= 1'b0;
            exp_v1    <= 1'b0;
            exp_hit1  <= 1'b0;
            exp_idx1  <= 6'd0;
            exp_op1   <= `OP_PASS;
            exp_off1  <= 2'b00;
            exp_v2    <= 1'b0;
            exp_hit2  <= 1'b0;
            exp_idx2  <= 6'd0;
            exp_op2   <= `OP_PASS;
            exp_off2  <= 2'b00;
            exp_v3    <= 1'b0;
            exp_hit3  <= 1'b0;
            exp_idx3  <= 6'd0;
            exp_op3   <= `OP_PASS;
            exp_off3  <= 2'b00;
        end else begin
            assume(rst_n);
            assert(active_shadow_o == ref_active);
            if (cfg_we) begin
                ref_key[cfg_phys]  <= cfg_key;
                ref_mask[cfg_phys] <= cfg_mask;
                ref_vld[cfg_phys]  <= cfg_valid_i;
                ref_op[cfg_phys]   <= cfg_op;
                ref_off[cfg_phys]  <= cfg_offload;
            end
            if (swap_req)
                ref_active <= ~ref_active;
            r0_valid  <= lookup_valid;
            r0_key    <= lookup_key;
            r0_shadow <= ref_active;
            exp_v1   <= r0_valid;
            exp_hit1 <= r0_valid && ref_hit_c;
            exp_idx1 <= (r0_valid && ref_hit_c) ? ref_idx_c : 6'd0;
            exp_op1  <= (r0_valid && ref_hit_c) ? ref_op_c : `OP_PASS;
            exp_off1 <= (r0_valid && ref_hit_c) ? ref_off_c : 2'b00;
            exp_v2   <= exp_v1;
            exp_hit2 <= exp_hit1;
            exp_idx2 <= exp_idx1;
            exp_op2  <= exp_op1;
            exp_off2 <= exp_off1;
            exp_v3   <= exp_v2;
            exp_hit3 <= exp_hit2;
            exp_idx3 <= exp_idx2;
            exp_op3  <= exp_op2;
            exp_off3 <= exp_off2;
            assert(valid_o == exp_v3);
            if (valid_o) begin
                assert(hit_o == exp_hit3);
                assert(index_o == exp_idx3);
                assert(op_o == exp_op3);
                assert(offload_o == exp_off3);
            end
            cover(valid_o && hit_o && (op_o == `OP_DROP) && (index_o != 6'd0));
            cover(valid_o && !hit_o);
            cover(valid_o && hit_o && (offload_o == 2'b10));
            cover(active_shadow_o == 1'b1);
        end
    end
endmodule
