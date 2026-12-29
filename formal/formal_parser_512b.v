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
    wire [19:0] r_sum20        = {4'd0, r_ip[159 -: 16]} + {4'd0, r_ip[143 -: 16]} +
                                 {4'd0, r_ip[127 -: 16]} + {4'd0, r_ip[111 -: 16]} +
                                 {4'd0, r_ip[95 -: 16]}  + {4'd0, r_ip[79 -: 16]}  +
                                 {4'd0, r_ip[63 -: 16]}  + {4'd0, r_ip[47 -: 16]}  +
                                 {4'd0, r_ip[31 -: 16]}  + {4'd0, r_ip[15 -: 16]};
    wire [16:0] r_fold1        = {1'b0, r_sum20[15:0]} + {13'd0, r_sum20[19:16]};
    wire [15:0] r_fold2        = r_fold1[15:0] + {15'd0, r_fold1[16]};
    wire        r_is_l4        = (r_proto == `PROTO_TCP) || (r_proto == `PROTO_UDP);
    wire [16:0] r_l2_len       = r_vlan_ipv4 ? 17'd18 : 17'd14;
    wire [6:0]  r_min_ip       = r_vlan_ipv4 ? 7'd38  : 7'd34;
    wire [6:0]  r_min_l4       = r_vlan_ipv4 ? 7'd42  : 7'd38;
    wire        r_len_bad      = s_tlast && ((s_keep_cnt < r_min_ip) ||
                                             (r_is_ipv4 && ({10'd0, s_keep_cnt} < (r_l2_len + {1'b0, r_totlen}))) ||
                                             (r_is_ipv4 && r_is_l4 && (r_frag == 13'd0) && (s_keep_cnt < r_min_l4)));
    wire        r_short        = !s_tlast && (s_keep_cnt != 7'd64);
    wire        r_ok           = r_tkeep_contig && !r_short && !r_len_bad && r_is_ipv4 &&
                                 (r_ver_ihl == 8'h45) && (r_totlen >= 16'd20) && (r_fold2 == 16'hFFFF);
    wire        r_drop         = !r_ok;
    wire        r_l4v          = r_ok && r_is_l4 && (r_frag == 13'd0);
    wire        r_accept       = s_tvalid && s_beat_is_first;

    reg        f_past_valid = 1'b0;
    reg [1:0]  vld_p;
    reg [1:0]  drop_p;
    reg [1:0]  vlan_p;
    reg [1:0]  l4v_p;
    reg [3:0]  ptr_p0, ptr_p1;

    always @(posedge clk) begin
        f_past_valid <= 1'b1;
        if (!f_past_valid) begin
            assume(!rst_n);
            vld_p  <= 2'd0;
            drop_p <= 2'd0;
            vlan_p <= 2'd0;
            l4v_p  <= 2'd0;
            ptr_p0 <= 4'd0;
            ptr_p1 <= 4'd0;
        end else begin
            assume(rst_n);
            vld_p  <= {vld_p[0], r_accept};
            drop_p <= {drop_p[0], r_drop};
            vlan_p <= {vlan_p[0], r_vlan_ipv4};
            l4v_p  <= {l4v_p[0], r_l4v};
            ptr_p0 <= s_pkt_ptr;
            ptr_p1 <= ptr_p0;

            assert(phv_valid == vld_p[1]);
            if (phv_valid) begin
                assert(phv[`PHV_DROP] == drop_p[1]);
                assert(phv[`PHV_PDROP] == drop_p[1]);
                assert(phv[`PHV_ISIPV4] == !drop_p[1]);
                assert(phv[`PHV_L4VALID] == l4v_p[1]);
                assert(phv[`PHV_PTR +: `BUF_PTR_W] == ptr_p1);
                if (drop_p[1]) begin
                    assert(phv[`PHV_IPDST +: 32] == 32'd0);
                    assert(phv[`PHV_TTL +: 8] == 8'd0);
                    assert(phv[`PHV_PROTO +: 8] == 8'd0);
                    assert(phv[`PHV_CSUM +: 16] == 16'd0);
                    assert(phv[`PHV_DPORT +: 16] == 16'd0);
                    assert(phv[`PHV_L4VALID] == 1'b0);
                    assert(phv[`PHV_VLAN] == 1'b0);
                end else begin
                    assert(phv[`PHV_VLAN] == vlan_p[1]);
                    if (!l4v_p[1])
                        assert(phv[`PHV_DPORT +: 16] == 16'd0);
                end
            end
        end
    end
endmodule
