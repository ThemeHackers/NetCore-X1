`timescale 1ns/1ps
`include "netcore_pkg.vh"
module netcore_parser_512b (
    input  wire                  clk,
    input  wire                  rst_n,
    input  wire                  s_tvalid,
    input  wire [319:0]          s_hdr_data,
    input  wire [63:0]           s_tkeep,
    input  wire                  s_tlast,
    input  wire [`BUF_PTR_W-1:0] s_pkt_ptr,
    input  wire                  s_beat_is_first,
    output reg                   phv_valid,
    output reg  [`PHV_W-1:0]     phv
);
    wire [62:0] tkeep_01     = (~s_tkeep[63:1]) & s_tkeep[62:0];
    wire        tkeep_contig = (tkeep_01 == 63'd0);

    wire [63:0] pc1;
    wire [47:0] pc2;
    wire [31:0] pc3;
    wire [19:0] pc4;
    wire [11:0] pc5;
    genvar gp;
    generate
        for (gp = 0; gp < 32; gp = gp + 1) begin : gen_pc1
            assign pc1[gp*2 +: 2] = {1'b0, s_tkeep[gp*2]} + {1'b0, s_tkeep[gp*2+1]};
        end
        for (gp = 0; gp < 16; gp = gp + 1) begin : gen_pc2
            assign pc2[gp*3 +: 3] = {1'b0, pc1[(gp*2)*2 +: 2]} + {1'b0, pc1[(gp*2+1)*2 +: 2]};
        end
        for (gp = 0; gp < 8; gp = gp + 1) begin : gen_pc3
            assign pc3[gp*4 +: 4] = {1'b0, pc2[(gp*2)*3 +: 3]} + {1'b0, pc2[(gp*2+1)*3 +: 3]};
        end
        for (gp = 0; gp < 4; gp = gp + 1) begin : gen_pc4
            assign pc4[gp*5 +: 5] = {1'b0, pc3[(gp*2)*4 +: 4]} + {1'b0, pc3[(gp*2+1)*4 +: 4]};
        end
        for (gp = 0; gp < 2; gp = gp + 1) begin : gen_pc5
            assign pc5[gp*6 +: 6] = {1'b0, pc4[(gp*2)*5 +: 5]} + {1'b0, pc4[(gp*2+1)*5 +: 5]};
        end
    endgenerate
    wire [6:0] keep_cnt = {1'b0, pc5[5:0]} + {1'b0, pc5[11:6]};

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

    wire [16:0] ip_s01   = {1'b0, ipv4_hdr_c[159 -: 16]} + {1'b0, ipv4_hdr_c[143 -: 16]};
    wire [16:0] ip_s23   = {1'b0, ipv4_hdr_c[127 -: 16]} + {1'b0, ipv4_hdr_c[111 -: 16]};
    wire [16:0] ip_s45   = {1'b0, ipv4_hdr_c[95 -: 16]}  + {1'b0, ipv4_hdr_c[79 -: 16]};
    wire [16:0] ip_s67   = {1'b0, ipv4_hdr_c[63 -: 16]}  + {1'b0, ipv4_hdr_c[47 -: 16]};
    wire [16:0] ip_s89   = {1'b0, ipv4_hdr_c[31 -: 16]}  + {1'b0, ipv4_hdr_c[15 -: 16]};
    wire [17:0] ip_s03   = {1'b0, ip_s01} + {1'b0, ip_s23};
    wire [17:0] ip_s47   = {1'b0, ip_s45} + {1'b0, ip_s67};
    wire [18:0] ip_s07   = {1'b0, ip_s03} + {1'b0, ip_s47};
    wire [19:0] ip_sum20 = {1'b0, ip_s07} + {3'd0, ip_s89};
    wire [16:0] ip_fold1 = {1'b0, ip_sum20[15:0]} + {13'd0, ip_sum20[19:16]};
    wire [15:0] ip_fold2 = ip_fold1[15:0] + {15'd0, ip_fold1[16]};
    wire        ip_csum_ok_c = (ip_fold2 == 16'hFFFF);

    wire        ver_ihl_ok_c    = (ver_ihl_c[7:4] == 4'd4) && (ver_ihl_c[3:0] == 4'd5);
    wire        totlen_ok_c     = (totlen_c >= 16'd20);
    wire        frag_nonzero_c  = (frag_off_c != 13'd0);
    wire        is_tcp_udp_c    = (proto_c == `PROTO_TCP) || (proto_c == `PROTO_UDP);
    wire [16:0] l2_len_c        = is_vlan_ipv4_c ? 17'd18 : 17'd14;
    wire [6:0]  min_ipv4_len_c  = is_vlan_ipv4_c ? 7'd38  : 7'd34;
    wire [6:0]  min_l4_len_c    = is_vlan_ipv4_c ? 7'd42  : 7'd38;
    wire [16:0] frame_min_len_c = l2_len_c + {1'b0, totlen_c};
    wire        beat0_short_c   = !s_tlast && (keep_cnt != 7'd64);
    wire        last_len_bad_c  = s_tlast && ((keep_cnt < min_ipv4_len_c) ||
                                              (is_ipv4_c && ({10'd0, keep_cnt} < frame_min_len_c)) ||
                                              (is_ipv4_c && is_tcp_udp_c && !frag_nonzero_c && (keep_cnt < min_l4_len_c)));
    wire        ip_hdr_ok_c     = is_ipv4_c && ver_ihl_ok_c && totlen_ok_c && ip_csum_ok_c;
    wire        parse_drop_c    = !tkeep_contig || beat0_short_c || last_len_bad_c || !ip_hdr_ok_c;
    wire        l4_valid_c      = !parse_drop_c && is_tcp_udp_c && !frag_nonzero_c;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            phv_valid <= 1'b0;
            phv       <= {`PHV_W{1'b0}};
        end else if (s_tvalid && s_beat_is_first) begin
            phv_valid                   <= 1'b1;
            phv                         <= {`PHV_W{1'b0}};
            phv[`PHV_ISIPV4]            <= ip_hdr_ok_c;
            phv[`PHV_PDROP]             <= parse_drop_c;
            phv[`PHV_DROP]              <= parse_drop_c;
            phv[`PHV_L4VALID]           <= l4_valid_c;
            phv[`PHV_DMAC +: 48]        <= dmac_c;
            phv[`PHV_SMAC +: 48]        <= smac_c;
            phv[`PHV_PTR +: `BUF_PTR_W] <= s_pkt_ptr;
            if (!parse_drop_c) begin
                phv[`PHV_IPDST +: 32] <= ipdst_c;
                phv[`PHV_TTL +: 8]    <= ttl_c;
                phv[`PHV_PROTO +: 8]  <= proto_c;
                phv[`PHV_CSUM +: 16]  <= csum_c;
                phv[`PHV_VLAN]        <= is_vlan_ipv4_c;
                if (l4_valid_c)
                    phv[`PHV_DPORT +: 16] <= dport_c;
            end
        end else begin
            phv_valid <= 1'b0;
        end
    end
endmodule
