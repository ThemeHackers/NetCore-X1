`timescale 1ns/1ps
`include "netcore_pkg.vh"
module netcore_parser_512b (
    input  wire                  clk,
    input  wire                  rst_n,
    input  wire                  s_tvalid,
    input  wire [287:0]          s_hdr_data,
    input  wire [63:0]           s_tkeep,
    input  wire                  s_tlast,
    input  wire [`BUF_PTR_W-1:0] s_pkt_ptr,
    input  wire                  s_beat_is_first,
    output reg                   phv_valid,
    output reg  [`PHV_W-1:0]     phv
);
    integer k;
    reg [6:0] keep_cnt;
    reg       seen_zero;
    reg       tkeep_contig;

    always @* begin
        keep_cnt     = 7'd0;
        seen_zero    = 1'b0;
        tkeep_contig = 1'b1;
        for (k = 0; k < 64; k = k + 1) begin
            if (s_tkeep[63-k]) begin
                keep_cnt = keep_cnt + 7'd1;
                if (seen_zero)
                    tkeep_contig = 1'b0;
            end else begin
                seen_zero = 1'b1;
            end
        end
    end

    wire [47:0] dmac_c      = s_hdr_data[287 -: 48];
    wire [47:0] smac_c      = s_hdr_data[239 -: 48];
    wire [15:0] ethertype_c = s_hdr_data[191 -: 16];
    wire [7:0]  ver_ihl_c   = s_hdr_data[175 -: 8];
    wire [15:0] totlen_c    = s_hdr_data[159 -: 16];
    wire [12:0] frag_off_c  = s_hdr_data[124 -: 13];
    wire [7:0]  ttl_c       = s_hdr_data[111 -: 8];
    wire [7:0]  proto_c     = s_hdr_data[103 -: 8];
    wire [15:0] csum_c      = s_hdr_data[95 -: 16];
    wire [31:0] ipdst_c     = s_hdr_data[47 -: 32];
    wire [15:0] dport_c     = s_hdr_data[15 -: 16];

    wire [19:0] ip_sum20 = {4'd0, s_hdr_data[175 -: 16]} +
                           {4'd0, s_hdr_data[159 -: 16]} +
                           {4'd0, s_hdr_data[143 -: 16]} +
                           {4'd0, s_hdr_data[127 -: 16]} +
                           {4'd0, s_hdr_data[111 -: 16]} +
                           {4'd0, s_hdr_data[95 -: 16]}  +
                           {4'd0, s_hdr_data[79 -: 16]}  +
                           {4'd0, s_hdr_data[63 -: 16]}  +
                           {4'd0, s_hdr_data[47 -: 16]}  +
                           {4'd0, s_hdr_data[31 -: 16]};
    wire [16:0] ip_fold1 = {1'b0, ip_sum20[15:0]} + {13'd0, ip_sum20[19:16]};
    wire [15:0] ip_fold2 = ip_fold1[15:0] + {15'd0, ip_fold1[16]};
    wire        ip_csum_ok_c = (ip_fold2 == 16'hFFFF);

    wire        is_ipv4_c       = (ethertype_c == `ETHERTYPE_IPV4);
    wire        ver_ihl_ok_c    = (ver_ihl_c[7:4] == 4'd4) && (ver_ihl_c[3:0] == 4'd5);
    wire        totlen_ok_c     = (totlen_c >= 16'd20);
    wire        frag_nonzero_c  = (frag_off_c != 13'd0);
    wire        is_tcp_udp_c    = (proto_c == `PROTO_TCP) || (proto_c == `PROTO_UDP);
    wire [16:0] frame_min_len_c = 17'd14 + {1'b0, totlen_c};
    wire        beat0_short_c   = !s_tlast && (keep_cnt != 7'd64);
    wire        last_len_bad_c  = s_tlast && ((keep_cnt < 7'd34) ||
                                              (is_ipv4_c && ({10'd0, keep_cnt} < frame_min_len_c)) ||
                                              (is_ipv4_c && is_tcp_udp_c && !frag_nonzero_c && (keep_cnt < 7'd38)));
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
                if (l4_valid_c)
                    phv[`PHV_DPORT +: 16] <= dport_c;
            end
        end else begin
            phv_valid <= 1'b0;
        end
    end
endmodule
