`timescale 1ns/1ps
`include "netcore_pkg.vh"
module formal_tcam_acl (
    input wire                     clk,
    input wire                     rst_n,
    input wire                     lookup_valid,
    input wire                     lookup_key,
    input wire                     cfg_we,
    input wire                     cfg_shadow,
    input wire [`TCAM_BANK_W-1:0]  cfg_bank,
    input wire [`TCAM_ENTRY_W-1:0] cfg_entry,
    input wire                     cfg_key,
    input wire                     cfg_mask,
    input wire                     cfg_valid_i,
    input wire [1:0]               cfg_op,
    input wire [1:0]               cfg_offload,
    input wire                     swap_req,
    input wire [6:0]               sym_a,
    input wire [6:0]               sym_b,
    input wire [6:0]               sym_c
);
    wire                   hit_o;
    wire [1:0]             op_o;
    wire [1:0]             offload_o;
    wire [`TCAM_IDX_W-1:0] index_o;
    wire                   valid_o;
    wire                   active_shadow_o;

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

    wire [6:0] cfg_phys = {cfg_shadow, cfg_bank, cfg_entry};

    reg       f_past_valid = 1'b0;
    reg [6:0] c_a;
    reg [6:0] c_b;
    reg [6:0] c_c;
    reg       ref_active;

    reg       a_vld, a_key, a_mask;
    reg [1:0] a_op, a_off;
    reg       b_vld, b_key, b_mask;
    reg [1:0] b_op, b_off;
    reg       c_vld, c_key, c_mask;
    reg [1:0] c_op, c_off;

    reg       r0_valid, r0_key, r0_shadow;
    reg       exp_v1, exp_hit1;
    reg [5:0] exp_idx1;
    reg [1:0] exp_op1, exp_off1;
    reg       exp_v2, exp_hit2;
    reg [5:0] exp_idx2;
    reg [1:0] exp_op2, exp_off2;
    reg       exp_v3, exp_hit3;
    reg [5:0] exp_idx3;
    reg [1:0] exp_op3, exp_off3;

    wire m_a = r0_valid && a_vld && (c_a[6] == r0_shadow) && (((a_key ^ r0_key) & a_mask) == 1'b0);
    wire m_b = r0_valid && b_vld && (c_b[6] == r0_shadow) && (((b_key ^ r0_key) & b_mask) == 1'b0);
    wire m_c = r0_valid && c_vld && (c_c[6] == r0_shadow) && (((c_key ^ r0_key) & c_mask) == 1'b0);

    reg       ref_hit_c;
    reg [5:0] ref_idx_c;
    reg [1:0] ref_op_c;
    reg [1:0] ref_off_c;
    always @* begin
        ref_hit_c = 1'b0;
        ref_idx_c = 6'd0;
        ref_op_c  = `OP_PASS;
        ref_off_c = 2'b00;
        if (m_a) begin
            ref_hit_c = 1'b1;
            ref_idx_c = c_a[5:0];
            ref_op_c  = a_op;
            ref_off_c = a_off;
        end
        if (m_b && (!ref_hit_c || (c_b[5:0] < ref_idx_c))) begin
            ref_hit_c = 1'b1;
            ref_idx_c = c_b[5:0];
            ref_op_c  = b_op;
            ref_off_c = b_off;
        end
        if (m_c && (!ref_hit_c || (c_c[5:0] < ref_idx_c))) begin
            ref_hit_c = 1'b1;
            ref_idx_c = c_c[5:0];
            ref_op_c  = c_op;
            ref_off_c = c_off;
        end
    end

    always @(posedge clk) begin
        f_past_valid <= 1'b1;
        if (!f_past_valid) begin
            c_a        <= sym_a;
            c_b        <= sym_b;
            c_c        <= sym_c;
            ref_active <= 1'b0;
            a_vld      <= 1'b0;
            a_key      <= 1'b0;
            a_mask     <= 1'b0;
            a_op       <= `OP_PASS;
            a_off      <= 2'b00;
            b_vld      <= 1'b0;
            b_key      <= 1'b0;
            b_mask     <= 1'b0;
            b_op       <= `OP_PASS;
            b_off      <= 2'b00;
            c_vld      <= 1'b0;
            c_key      <= 1'b0;
            c_mask     <= 1'b0;
            c_op       <= `OP_PASS;
            c_off      <= 2'b00;
            r0_valid   <= 1'b0;
            r0_key     <= 1'b0;
            r0_shadow  <= 1'b0;
            exp_v1     <= 1'b0;
            exp_hit1   <= 1'b0;
            exp_idx1   <= 6'd0;
            exp_op1    <= `OP_PASS;
            exp_off1   <= 2'b00;
            exp_v2     <= 1'b0;
            exp_hit2   <= 1'b0;
            exp_idx2   <= 6'd0;
            exp_op2    <= `OP_PASS;
            exp_off2   <= 2'b00;
            exp_v3     <= 1'b0;
            exp_hit3   <= 1'b0;
            exp_idx3   <= 6'd0;
            exp_op3    <= `OP_PASS;
            exp_off3   <= 2'b00;
        end else begin
            if (cfg_we && (cfg_phys == c_a)) begin
                a_vld  <= cfg_valid_i;
                a_key  <= cfg_key;
                a_mask <= cfg_mask;
                a_op   <= cfg_op;
                a_off  <= cfg_offload;
            end
            if (cfg_we && (cfg_phys == c_b)) begin
                b_vld  <= cfg_valid_i;
                b_key  <= cfg_key;
                b_mask <= cfg_mask;
                b_op   <= cfg_op;
                b_off  <= cfg_offload;
            end
            if (cfg_we && (cfg_phys == c_c)) begin
                c_vld  <= cfg_valid_i;
                c_key  <= cfg_key;
                c_mask <= cfg_mask;
                c_op   <= cfg_op;
                c_off  <= cfg_offload;
            end
            if (swap_req)
                ref_active <= ~ref_active;
            r0_valid  <= lookup_valid;
            r0_key    <= lookup_key;
            r0_shadow <= ref_active;
            exp_v1    <= r0_valid;
            exp_hit1  <= r0_valid && ref_hit_c;
            exp_idx1  <= (r0_valid && ref_hit_c) ? ref_idx_c : 6'd0;
            exp_op1   <= (r0_valid && ref_hit_c) ? ref_op_c : `OP_PASS;
            exp_off1  <= (r0_valid && ref_hit_c) ? ref_off_c : 2'b00;
            exp_v2    <= exp_v1;
            exp_hit2  <= exp_hit1;
            exp_idx2  <= exp_idx1;
            exp_op2   <= exp_op1;
            exp_off2  <= exp_off1;
            exp_v3    <= exp_v2;
            exp_hit3  <= exp_hit2;
            exp_idx3  <= exp_idx2;
            exp_op3   <= exp_op2;
            exp_off3  <= exp_off2;
        end
    end

    always @* begin
        if (!f_past_valid) begin
            assume(!rst_n);
        end else begin
            assume(rst_n);
            assume(!cfg_we || (cfg_phys == c_a) || (cfg_phys == c_b) || (cfg_phys == c_c));
            assert(active_shadow_o == ref_active);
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
