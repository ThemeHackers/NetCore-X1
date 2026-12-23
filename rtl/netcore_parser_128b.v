`timescale 1ns/1ps
// netcore_parser_128b.v - Legacy v1 128-bit parser (reference only, not instantiated in top).
// Multi-beat FSM; truncated/non-IPv4 -> drop with PHV fields cleared. Byte 0 = MSB.
`include "netcore_pkg.vh"
module netcore_parser_128b (
    input  wire         clk,
    input  wire         rst_n,
    input  wire         s_tvalid,
    output wire         s_tready,
    input  wire [127:0] s_tdata,
    input  wire [15:0]  s_tkeep,
    input  wire         s_tlast,
    output reg          phv_valid,
    output reg  [`PHV_W-1:0] phv
);
    localparam S_HDR0 = 2'd0; // beats 0.. (first 16 bytes)
    localparam S_HDR1 = 2'd1; // next 16 bytes
    localparam S_SKIP = 2'd2; // discard rest of frame

    reg [1:0]   state;
    reg [127:0] hdr0, hdr1;
    reg [6:0]   bytes_seen;
    reg [15:0]  ethertype_q;
    reg [7:0]   beat_cnt;

    assign s_tready = (state != S_SKIP);

    function [7:0] gb128;
        input [127:0] d;
        input integer i;
        begin gb128 = d[127-8*i -: 8]; end
    endfunction
    function [6:0] keepcnt128;
        input [15:0] t;
        integer j;
        begin
            keepcnt128 = 7'd0;
            for (j = 0; j < 16; j = j + 1)
                if (t[15-j]) keepcnt128 = keepcnt128 + 7'd1;
        end
    endfunction

    // decoded header bytes (hdr0 = bytes 0..15, hdr1 = bytes 16..31, cur = current)
    wire [7:0] c_proto = gb128(hdr1, 7);   // byte 23
    wire       trunc_now = s_tlast && ((bytes_seen + keepcnt128(s_tkeep)) < 7'd34);
    wire        need_l4  = (c_proto == `PROTO_TCP) || (c_proto == `PROTO_UDP);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= S_HDR0; phv_valid <= 1'b0; bytes_seen <= 0;
            hdr0 <= 0; hdr1 <= 0; ethertype_q <= 0;
            beat_cnt <= 0; phv <= {`PHV_W{1'b0}};
        end else begin
            phv_valid <= 1'b0;
            if (s_tvalid && s_tready) begin
                if (state == S_HDR0) begin
                    hdr0 <= s_tdata;
                    ethertype_q <= {gb128(s_tdata,12), gb128(s_tdata,13)};
                    bytes_seen <= keepcnt128(s_tkeep);
                    if (s_tlast) begin
                        // frame ended inside beat 0: truncated if <34B
                        phv_valid <= 1'b1;
                        phv <= {`PHV_W{1'b0}};
                        phv[`PHV_VALID] <= 1'b1;
                        phv[`PHV_ETYPE +: 16] <= {gb128(s_tdata,12), gb128(s_tdata,13)};
                        phv[`PHV_PDROP] <= 1'b1;
                        phv[`PHV_DROP]  <= 1'b1;
                        state <= S_HDR0; bytes_seen <= 0; beat_cnt <= 0;
                    end else begin
                        state <= S_HDR1; beat_cnt <= beat_cnt + 8'd1;
                    end
                end else if (state == S_HDR1) begin
                    hdr1 <= s_tdata;
                    phv_valid <= 1'b1;
                    phv <= {`PHV_W{1'b0}};
                    phv[`PHV_VALID] <= 1'b1;
                    phv[`PHV_ETYPE +: 16] <= ethertype_q;
                    phv[`PHV_DMAC +: 48] <= {gb128(hdr0,0),gb128(hdr0,1),gb128(hdr0,2),gb128(hdr0,3),gb128(hdr0,4),gb128(hdr0,5)};
                    phv[`PHV_SMAC +: 48] <= {gb128(hdr0,6),gb128(hdr0,7),gb128(hdr0,8),gb128(hdr0,9),gb128(hdr0,10),gb128(hdr0,11)};
                    if (ethertype_q == `ETHERTYPE_IPV4 && !trunc_now) begin
                        phv[`PHV_ISIPV4] <= 1'b1;
                        phv[`PHV_TTL +: 8]   <= gb128(s_tdata,6);   // byte22
                        phv[`PHV_PROTO +: 8] <= gb128(s_tdata,7);   // byte23
                        phv[`PHV_CSUM +: 16] <= {gb128(s_tdata,8),gb128(s_tdata,9)}; // bytes24-25
                        phv[`PHV_IPSRC +: 32] <= {gb128(s_tdata,10),gb128(s_tdata,11),gb128(s_tdata,12),gb128(s_tdata,13)};
                        phv[`PHV_IPDST +: 32] <= {16'd0, gb128(s_tdata,14),gb128(s_tdata,15)}; // high half only (legacy limit)
                        // dst IP full value needs 2 more bytes (beat2); legacy
                        // parser continues in S_SKIP but records partial: dst
                        // high half only. Documented v1 limitation.
                        phv[`PHV_IPID +: 16] <= {gb128(s_tdata,2),gb128(s_tdata,3)};
                        if (trunc_now || (need_l4 && s_tlast && ((bytes_seen + keepcnt128(s_tkeep)) < 7'd36))) begin
                            phv[`PHV_PDROP] <= 1'b1;
                            phv[`PHV_DROP]  <= 1'b1;
                        end
                    end else begin
                        phv[`PHV_PDROP] <= 1'b1;
                        phv[`PHV_DROP]  <= 1'b1;
                    end
                    if (s_tlast) begin state <= S_HDR0; bytes_seen <= 0; beat_cnt <= 0; end
                    else state <= S_SKIP;
                end else begin // S_SKIP
                    if (s_tlast) begin
                        state <= S_HDR0; bytes_seen <= 0; beat_cnt <= 0;
                    end
                end
            end
        end
    end
endmodule
