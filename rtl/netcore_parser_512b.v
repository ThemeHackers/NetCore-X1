`timescale 1ns/1ps
`include "netcore_pkg.vh"
module netcore_parser_512b (
    input  wire                  clk,
    input  wire                  rst_n,
    input  wire                  s_tvalid,
    input  wire [319:0]          s_hdr_data,
    input  wire [63:0]           s_tkeep,
    input  wire [6:0]            s_keep_cnt,
    input  wire                  s_tlast,
    input  wire [`BUF_PTR_W-1:0] s_pkt_ptr,
    input  wire                  s_beat_is_first,
    output reg                   phv_valid,
    output reg  [`PHV_W-1:0]     phv
);
    wire [62:0] tkeep_01     = (~s_tkeep[63:1]) & s_tkeep[62:0];
    wire        tkeep_contig = (tkeep_01 == 63'd0);

    wire [47:0] dmac_c      = s_hdr_data[319 -: 48];
    wire [47:0] smac_c      = s_hdr_data[271 -: 48];
    wire [15:0] outer_eth_c = s_hdr_data[223 -: 16];
    wire [15:0] inner_eth_c = s_hdr_data[191 -: 16];

    wire        is_untag_ipv4_c = (outer_eth_c == `ETHERTYPE_IPV4);
    wire        is_vlan_outer_c = (outer_eth_c == `ETHERTYPE_VLAN);
    wire        is_vlan_ipv4_c  = is_vlan_outer_c && (inner_eth_c == `ETHERTYPE_IPV4);
    wire        is_ipv4_c       = is_untag_ipv4_c || is_vlan_ipv4_c;

    wire [159:0] ipv4_hdr_c = is_vlan_ipv4_c ? s_hdr_data[175:16] : s_hdr_data[207:48];
    wire [15:0]  dport_c    = is_vlan_ipv4_c ? s_hdr_data[15:0]   : s_hdr_data[31:16];

    wire [7:0]  ver_ihl_c   = ipv4_hdr_c[159 -: 8];
    wire [15:0] totlen_c    = ipv4_hdr_c[143 -: 16];
    wire [12:0] frag_off_c  = ipv4_hdr_c[108 -: 13];
    wire [7:0]  ttl_c       = ipv4_hdr_c[95 -: 8];
    wire [7:0]  proto_c     = ipv4_hdr_c[87 -: 8];
    wire [15:0] csum_c      = ipv4_hdr_c[79 -: 16];
    wire [31:0] ipdst_c     = ipv4_hdr_c[31 -: 32];

    wire [16:0] ip_s01 = {1'b0, ipv4_hdr_c[159 -: 16]} + {1'b0, ipv4_hdr_c[143 -: 16]};
    wire [16:0] ip_s23 = {1'b0, ipv4_hdr_c[127 -: 16]} + {1'b0, ipv4_hdr_c[111 -: 16]};
    wire [16:0] ip_s45 = {1'b0, ipv4_hdr_c[95 -: 16]}  + {1'b0, ipv4_hdr_c[79 -: 16]};
    wire [16:0] ip_s67 = {1'b0, ipv4_hdr_c[63 -: 16]}  + {1'b0, ipv4_hdr_c[47 -: 16]};
    wire [16:0] ip_s89 = {1'b0, ipv4_hdr_c[31 -: 16]}  + {1'b0, ipv4_hdr_c[15 -: 16]};
    wire [17:0] ip_s03 = {1'b0, ip_s01} + {1'b0, ip_s23};
    wire [17:0] ip_s47 = {1'b0, ip_s45} + {1'b0, ip_s67};

    wire        ver_ihl_ok_c    = (ver_ihl_c[7:4] == 4'd4) && (ver_ihl_c[3:0] == 4'd5);
    wire        totlen_ok_c     = (totlen_c >= 16'd20);
    wire        frag_nonzero_c  = (frag_off_c != 13'd0);
    wire        is_tcp_udp_c    = (proto_c == `PROTO_TCP) || (proto_c == `PROTO_UDP);
    wire [16:0] l2_len_c        = is_vlan_ipv4_c ? 17'd18 : 17'd14;
    wire [16:0] frame_min_len_c = l2_len_c + {1'b0, totlen_c};
    wire        err_no_csum_c   = !tkeep_contig || !is_ipv4_c || !ver_ihl_ok_c || !totlen_ok_c;
    wire        accept_p0_c     = s_tvalid && s_beat_is_first;

    reg                  p0_valid_r;
    reg [47:0]           p0_dmac_r;
    reg [47:0]           p0_smac_r;
    reg [`BUF_PTR_W-1:0] p0_ptr_r;
    reg [31:0]           p0_ipdst_r;
    reg [7:0]            p0_ttl_r;
    reg [7:0]            p0_proto_r;
    reg [15:0]           p0_csum_r;
    reg [15:0]           p0_dport_r;
    reg                  p0_is_vlan_r;
    reg                  p0_is_tcp_udp_r;
    reg                  p0_frag_nz_r;
    reg                  p0_err_no_csum_r;
    reg [6:0]            p0_keep_cnt_r;
    reg                  p0_tlast_r;
    reg [16:0]           p0_frame_min_len_r;
    reg [17:0]           p0_s03_r;
    reg [17:0]           p0_s47_r;
    reg [16:0]           p0_s89_r;

    wire [17:0] s89_ext_c         = {1'b0, p0_s89_r};
    wire [17:0] csa_sum_c         = p0_s03_r ^ p0_s47_r ^ s89_ext_c;
    wire [18:0] csa_cry_c         = {(p0_s03_r & p0_s47_r) | (p0_s47_r & s89_ext_c) | (p0_s03_r & s89_ext_c), 1'b0};
    wire [19:0] ip_sum20_c        = {2'd0, csa_sum_c} + {1'b0, csa_cry_c};
    wire [16:0] ip_fold1_c        = {1'b0, ip_sum20_c[15:0]} + {13'd0, ip_sum20_c[19:16]};
    wire        ip_csum_ok        = (ip_fold1_c == 17'h0FFFF);
    wire [6:0]  p1_min_ipv4_len_c = p0_is_vlan_r ? 7'd38 : 7'd34;
    wire [6:0]  p1_min_l4_len_c   = p0_is_vlan_r ? 7'd42 : 7'd38;
    wire        p1_beat0_short_c  = !p0_tlast_r && (p0_keep_cnt_r != 7'd64);
    wire        p1_last_len_bad_c = p0_tlast_r && ((p0_keep_cnt_r < p1_min_ipv4_len_c) ||
                                                   ({10'd0, p0_keep_cnt_r} < p0_frame_min_len_r) ||
                                                   (p0_is_tcp_udp_r && !p0_frag_nz_r && (p0_keep_cnt_r < p1_min_l4_len_c)));
    wire        p1_drop_c         = p0_err_no_csum_r || p1_beat0_short_c || p1_last_len_bad_c || !ip_csum_ok;
    wire        p1_l4v_c          = !p1_drop_c && p0_is_tcp_udp_r && !p0_frag_nz_r;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            p0_valid_r         <= 1'b0;
            p0_dmac_r          <= 48'd0;
            p0_smac_r          <= 48'd0;
            p0_ptr_r           <= {`BUF_PTR_W{1'b0}};
            p0_ipdst_r         <= 32'd0;
            p0_ttl_r           <= 8'd0;
            p0_proto_r         <= 8'd0;
            p0_csum_r          <= 16'd0;
            p0_dport_r         <= 16'd0;
            p0_is_vlan_r       <= 1'b0;
            p0_is_tcp_udp_r    <= 1'b0;
            p0_frag_nz_r       <= 1'b0;
            p0_err_no_csum_r   <= 1'b1;
            p0_keep_cnt_r      <= 7'd0;
            p0_tlast_r         <= 1'b0;
            p0_frame_min_len_r <= 17'd0;
            p0_s03_r           <= 18'd0;
            p0_s47_r           <= 18'd0;
            p0_s89_r           <= 17'd0;
            phv_valid          <= 1'b0;
            phv                <= {`PHV_W{1'b0}};
        end else begin
            p0_valid_r <= accept_p0_c;
            if (accept_p0_c) begin
                p0_dmac_r          <= dmac_c;
                p0_smac_r          <= smac_c;
                p0_ptr_r           <= s_pkt_ptr;
                p0_ipdst_r         <= ipdst_c;
                p0_ttl_r           <= ttl_c;
                p0_proto_r         <= proto_c;
                p0_csum_r          <= csum_c;
                p0_dport_r         <= dport_c;
                p0_is_vlan_r       <= is_vlan_ipv4_c;
                p0_is_tcp_udp_r    <= is_tcp_udp_c;
                p0_frag_nz_r       <= frag_nonzero_c;
                p0_err_no_csum_r   <= err_no_csum_c;
                p0_keep_cnt_r      <= s_keep_cnt;
                p0_tlast_r         <= s_tlast;
                p0_frame_min_len_r <= frame_min_len_c;
                p0_s03_r           <= ip_s03;
                p0_s47_r           <= ip_s47;
                p0_s89_r           <= ip_s89;
            end

            if (p0_valid_r) begin
                phv_valid                   <= 1'b1;
                phv                         <= {`PHV_W{1'b0}};
                phv[`PHV_ISIPV4]            <= !p1_drop_c;
                phv[`PHV_PDROP]             <= p1_drop_c;
                phv[`PHV_DROP]              <= p1_drop_c;
                phv[`PHV_L4VALID]           <= p1_l4v_c;
                phv[`PHV_DMAC +: 48]        <= p0_dmac_r;
                phv[`PHV_SMAC +: 48]        <= p0_smac_r;
                phv[`PHV_PTR +: `BUF_PTR_W] <= p0_ptr_r;
                if (!p1_drop_c) begin
                    phv[`PHV_IPDST +: 32] <= p0_ipdst_r;
                    phv[`PHV_TTL +: 8]    <= p0_ttl_r;
                    phv[`PHV_PROTO +: 8]  <= p0_proto_r;
                    phv[`PHV_CSUM +: 16]  <= p0_csum_r;
                    phv[`PHV_VLAN]        <= p0_is_vlan_r;
                    if (p1_l4v_c)
                        phv[`PHV_DPORT +: 16] <= p0_dport_r;
                end
            end else begin
                phv_valid <= 1'b0;
            end
        end
    end
endmodule
