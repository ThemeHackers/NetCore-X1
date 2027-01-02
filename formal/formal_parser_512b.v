`include "netcore_pkg.vh"
module formal_parser_512b (
    input wire                  clk,
    input wire                  rst_n,
    input wire                  s_tvalid,
    input wire [319:0]          s_hdr_data,
    input wire [63:0]           s_tkeep,
    input wire [6:0]            s_keep_cnt,
    input wire                  s_tlast,
    input wire [`BUF_PTR_W-1:0] s_pkt_ptr,
    input wire                  s_beat_is_first
);
    wire              phv_valid;
    wire [`PHV_W-1:0] phv;

    netcore_parser_512b dut (
        .clk(clk),
        .rst_n(rst_n),
        .s_tvalid(s_tvalid),
        .s_hdr_data(s_hdr_data),
        .s_tkeep(s_tkeep),
        .s_keep_cnt(s_keep_cnt),
        .s_tlast(s_tlast),
        .s_pkt_ptr(s_pkt_ptr),
        .s_beat_is_first(s_beat_is_first),
        .phv_valid(phv_valid),
        .phv(phv)
    );

    wire        r_tkeep_contig = (((~s_tkeep[63:1]) & s_tkeep[62:0]) == 63'd0);
    wire [15:0] r_outer_eth    = s_hdr_data[223 -: 16];
    wire [15:0] r_inner_eth    = s_hdr_data[191 -: 16];
    wire        r_vlan_ipv4    = (r_outer_eth == `ETHERTYPE_VLAN) && (r_inner_eth == `ETHERTYPE_IPV4);
    wire        r_is_ipv4      = (r_outer_eth == `ETHERTYPE_IPV4) || r_vlan_ipv4;
    wire [159:0] r_ip          = r_vlan_ipv4 ? s_hdr_data[175:16] : s_hdr_data[207:48];
    wire [7:0]  r_ver_ihl      = r_ip[159 -: 8];
    wire [15:0] r_totlen       = r_ip[143 -: 16];
    wire [12:0] r_frag         = r_ip[108 -: 13];
    wire [7:0]  r_proto        = r_ip[87 -: 8];
    wire [17:0] r_s03          = ({2'd0, r_ip[159 -: 16]} + {2'd0, r_ip[143 -: 16]}) +
                                 ({2'd0, r_ip[127 -: 16]} + {2'd0, r_ip[111 -: 16]});
    wire [17:0] r_s47          = ({2'd0, r_ip[95 -: 16]}  + {2'd0, r_ip[79 -: 16]})  +
                                 ({2'd0, r_ip[63 -: 16]}  + {2'd0, r_ip[47 -: 16]});
    wire [16:0] r_s89          = {1'd0, r_ip[31 -: 16]}   + {1'd0, r_ip[15 -: 16]};
    wire [19:0] r_sum20        = ({2'd0, r_s03} + {2'd0, r_s47}) + {3'd0, r_s89};
    wire [16:0] r_fold1        = {1'b0, r_sum20[15:0]} + {13'd0, r_sum20[19:16]};
    wire        r_is_l4        = (r_proto == `PROTO_TCP) || (r_proto == `PROTO_UDP);
    wire [16:0] r_l2_len       = r_vlan_ipv4 ? 17'd18 : 17'd14;
    wire [6:0]  r_min_ip       = r_vlan_ipv4 ? 7'd38  : 7'd34;
    wire [6:0]  r_min_l4       = r_vlan_ipv4 ? 7'd42  : 7'd38;
    wire        r_len_bad      = s_tlast && ((s_keep_cnt < r_min_ip) ||
                                             (r_is_ipv4 && ({10'd0, s_keep_cnt} < (r_l2_len + {1'b0, r_totlen}))) ||
                                             (r_is_ipv4 && r_is_l4 && (r_frag == 13'd0) && (s_keep_cnt < r_min_l4)));
    wire        r_short        = !s_tlast && (s_keep_cnt != 7'd64);
    wire        r_ok           = r_tkeep_contig && !r_short && !r_len_bad && r_is_ipv4 &&
                                 (r_ver_ihl == 8'h45) && (r_totlen >= 16'd20) && (r_fold1 == 17'h0FFFF);
    wire        r_drop         = !r_ok;
    wire        r_l4v          = r_ok && r_is_l4 && (r_frag == 13'd0);
    wire        r_accept       = s_tvalid && s_beat_is_first;
    wire [47:0] r_dmac         = s_hdr_data[319 -: 48];
    wire [47:0] r_smac         = s_hdr_data[271 -: 48];
    wire [31:0] r_ipdst        = r_ip[31 -: 32];
    wire [7:0]  r_ttl          = r_ip[95 -: 8];
    wire [15:0] r_csum         = r_ip[79 -: 16];
    wire [15:0] r_dport        = r_vlan_ipv4 ? s_hdr_data[15:0] : s_hdr_data[31:16];

    reg        f_past_valid = 1'b0;
    reg [1:0]  vld_p;
    reg        p0_drop;
    reg        p0_vlan;
    reg        p0_l4v;
    reg [3:0]  p0_ptr;
    reg [47:0] p0_dmac;
    reg [47:0] p0_smac;
    reg [31:0] p0_ipdst;
    reg [7:0]  p0_ttl;
    reg [7:0]  p0_proto;
    reg [15:0] p0_csum;
    reg [15:0] p0_dport;
    reg        p1_drop;
    reg        p1_vlan;
    reg        p1_l4v;
    reg [3:0]  p1_ptr;
    reg [47:0] p1_dmac;
    reg [47:0] p1_smac;
    reg [31:0] p1_ipdst;
    reg [7:0]  p1_ttl;
    reg [7:0]  p1_proto;
    reg [15:0] p1_csum;
    reg [15:0] p1_dport;

    always @(posedge clk) begin
        f_past_valid <= 1'b1;
        if (!f_past_valid) begin
            vld_p    <= 2'd0;
            p0_drop  <= 1'b0;
            p0_vlan  <= 1'b0;
            p0_l4v   <= 1'b0;
            p0_ptr   <= 4'd0;
            p0_dmac  <= 48'd0;
            p0_smac  <= 48'd0;
            p0_ipdst <= 32'd0;
            p0_ttl   <= 8'd0;
            p0_proto <= 8'd0;
            p0_csum  <= 16'd0;
            p0_dport <= 16'd0;
            p1_drop  <= 1'b0;
            p1_vlan  <= 1'b0;
            p1_l4v   <= 1'b0;
            p1_ptr   <= 4'd0;
            p1_dmac  <= 48'd0;
            p1_smac  <= 48'd0;
            p1_ipdst <= 32'd0;
            p1_ttl   <= 8'd0;
            p1_proto <= 8'd0;
            p1_csum  <= 16'd0;
            p1_dport <= 16'd0;
        end else begin
            vld_p <= {vld_p[0], r_accept};
            if (r_accept) begin
                p0_drop  <= r_drop;
                p0_vlan  <= r_vlan_ipv4;
                p0_l4v   <= r_l4v;
                p0_ptr   <= s_pkt_ptr;
                p0_dmac  <= r_dmac;
                p0_smac  <= r_smac;
                p0_ipdst <= r_ipdst;
                p0_ttl   <= r_ttl;
                p0_proto <= r_proto;
                p0_csum  <= r_csum;
                p0_dport <= r_dport;
            end
            p1_drop  <= p0_drop;
            p1_vlan  <= p0_vlan;
            p1_l4v   <= p0_l4v;
            p1_ptr   <= p0_ptr;
            p1_dmac  <= p0_dmac;
            p1_smac  <= p0_smac;
            p1_ipdst <= p0_ipdst;
            p1_ttl   <= p0_ttl;
            p1_proto <= p0_proto;
            p1_csum  <= p0_csum;
            p1_dport <= p0_dport;
        end
    end

    always @* begin
        if (!f_past_valid) begin
            assume(!rst_n);
        end else begin
            assume(rst_n);
            assert(phv_valid == vld_p[1]);
            if (phv_valid) begin
                assert(phv[`PHV_DROP] == p1_drop);
                assert(phv[`PHV_PDROP] == p1_drop);
                assert(phv[`PHV_ISIPV4] == !p1_drop);
                assert(phv[`PHV_L4VALID] == p1_l4v);
                assert(phv[`PHV_PTR +: `BUF_PTR_W] == p1_ptr);
                assert(phv[`PHV_DMAC +: 48] == p1_dmac);
                assert(phv[`PHV_SMAC +: 48] == p1_smac);
                if (p1_drop) begin
                    assert(phv[`PHV_IPDST +: 32] == 32'd0);
                    assert(phv[`PHV_TTL +: 8] == 8'd0);
                    assert(phv[`PHV_PROTO +: 8] == 8'd0);
                    assert(phv[`PHV_CSUM +: 16] == 16'd0);
                    assert(phv[`PHV_DPORT +: 16] == 16'd0);
                    assert(phv[`PHV_L4VALID] == 1'b0);
                    assert(phv[`PHV_VLAN] == 1'b0);
                end else begin
                    assert(phv[`PHV_IPDST +: 32] == p1_ipdst);
                    assert(phv[`PHV_TTL +: 8] == p1_ttl);
                    assert(phv[`PHV_PROTO +: 8] == p1_proto);
                    assert(phv[`PHV_CSUM +: 16] == p1_csum);
                    assert(phv[`PHV_VLAN] == p1_vlan);
                    if (p1_l4v)
                        assert(phv[`PHV_DPORT +: 16] == p1_dport);
                    else
                        assert(phv[`PHV_DPORT +: 16] == 16'd0);
                end
            end
            cover(phv_valid && !phv[`PHV_DROP]);
            cover(phv_valid && phv[`PHV_DROP]);
            cover(phv_valid && !phv[`PHV_DROP] && phv[`PHV_VLAN]);
        end
    end
endmodule
