`timescale 1ns/1ps
// netcore_deparser_512b.v - Patch beat 0 (MAC/TTL/checksum from PHV), then emit
// stored payload beats on 512-bit AXI-Stream. Dropped packets are discarded,
// their payload beats popped and the slot freed; nothing is emitted.
`include "netcore_pkg.vh"
module netcore_deparser_512b (
    input  wire                  clk,
    input  wire                  rst_n,
    input  wire                  in_valid,
    output wire                  in_ready,   // high in S_IDLE (accepts descriptor)
    input  wire [`PHV_W-1:0]     in_phv,
    // packet buffer read/free side
    input  wire [7:0]            buf_head_ptr,
    input  wire [7:0]            buf_beats,
    input  wire [6:0]            buf_lastkeep,
    input  wire                  buf_head_valid,
    input  wire                  buf_head_committed,
    input  wire [511:0]          buf_rd_data,
    input  wire                  buf_rd_valid,
    output wire                  buf_pop,
    output wire                  buf_free,
    // AXI-Stream output (combinational from state registers)
    output wire                  m_tvalid,
    input  wire                  m_tready,
    output wire [511:0]          m_tdata,
    output wire [63:0]           m_tkeep,
    output wire                  m_tlast,
    // observability (verification hooks)
    output reg                   drop_pulse,
    output reg                   done_pulse,
    output reg  [1:0]            last_offload,
    output reg  [7:0]            last_egress
);
    localparam S_IDLE    = 3'd0;
    localparam S_WAITBUF = 3'd1;
    localparam S_SEND0   = 3'd2;
    localparam S_PAYLOAD = 3'd3;
    localparam S_DISCARD = 3'd4;
    localparam S_FREE    = 3'd5;

    reg [2:0]  state;
    reg [`PHV_W-1:0] work_phv;
    reg [511:0] hdr_beat;
    reg [7:0]  total_beats;
    reg [6:0]  lastkeep;
    reg [7:0]  remain;        // payload beats still to send/discard
    reg        is_drop;

    function [63:0] keep_mask;
        input [6:0] nbytes;
        integer j;
        begin
            keep_mask = 64'd0;
            for (j = 0; j < 64; j = j + 1)
                if (j < nbytes) keep_mask[63-j] = 1'b1;
        end
    endfunction

    // Only MAC/TTL/checksum fields of the input PHV are consumed here.
    /* verilator lint_off UNUSEDSIGNAL */
    function [511:0] patch_header;
        input [`PHV_W-1:0] p;
        reg [511:0] v;
        begin
            v = p[`PHV_BEAT0 +: 512];
            v[511 -: 48]  = p[`PHV_DMAC +: 48];   // bytes 0..5
            v[463 -: 48]  = p[`PHV_SMAC +: 48];   // bytes 6..11
            v[335 -: 8]   = p[`PHV_TTL +: 8];     // byte 22
            v[319 -: 16]  = p[`PHV_CSUM +: 16];   // bytes 24..25
            patch_header = v;
        end
    endfunction

    assign in_ready = (state == S_IDLE);

    // combinational AXI-Stream outputs from state
    assign m_tvalid = (state == S_SEND0) ||
                      ((state == S_PAYLOAD) && buf_rd_valid && (remain != 8'd0));
    assign m_tdata  = (state == S_PAYLOAD) ? buf_rd_data : hdr_beat;
    assign m_tlast  = (state == S_SEND0) ? (total_beats == 8'd1) :
                      (state == S_PAYLOAD) ? (remain == 8'd1) : 1'b0;
    assign m_tkeep  = (state == S_SEND0) ?
                        ((total_beats == 8'd1) ? keep_mask(lastkeep) : {64{1'b1}}) :
                      (state == S_PAYLOAD) ?
                        ((remain == 8'd1) ? keep_mask(lastkeep) : {64{1'b1}}) :
                        {64{1'b0}};
    assign buf_pop  = ((state == S_PAYLOAD) && m_tvalid && m_tready) ||
                      ((state == S_DISCARD) && buf_rd_valid && (remain != 8'd0));
    assign buf_free = (state == S_FREE);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= S_IDLE; work_phv <= 0; hdr_beat <= 0;
            total_beats <= 0; lastkeep <= 0; remain <= 0; is_drop <= 0;
            drop_pulse <= 0; done_pulse <= 0; last_offload <= 0; last_egress <= 0;
        end else begin
            drop_pulse <= 1'b0; done_pulse <= 1'b0;
            case (state)
                S_IDLE: begin
                    if (in_valid) begin
                        work_phv <= in_phv;
                        is_drop  <= in_phv[`PHV_DROP];
                        last_offload <= in_phv[`PHV_OFFLOAD +: 2];
                        last_egress  <= in_phv[`PHV_EGRESS +: 8];
                        state <= S_WAITBUF;
                    end
                end
                S_WAITBUF: begin
                    if (buf_head_valid && buf_head_committed &&
                        (buf_head_ptr == work_phv[`PHV_PTR +: 8])) begin
                        total_beats <= buf_beats;
                        lastkeep <= buf_lastkeep;
                        hdr_beat <= patch_header(work_phv);
                        remain <= (buf_beats > 8'd1) ? (buf_beats - 8'd1) : 8'd0;
                        if (is_drop) begin
                            state <= (buf_beats > 8'd1) ? S_DISCARD : S_FREE;
                        end else begin
                            state <= S_SEND0;
                        end
                    end
                end
                S_SEND0: begin
                    if (m_tready) begin
                        state <= (total_beats == 8'd1) ? S_FREE : S_PAYLOAD;
                    end
                end
                S_PAYLOAD: begin
                    if (m_tvalid && m_tready) begin
                        remain <= remain - 8'd1;
                        if (remain == 8'd1) state <= S_FREE;
                    end
                end
                S_DISCARD: begin
                    if (buf_rd_valid && (remain != 8'd0)) begin
                        remain <= remain - 8'd1;
                        if (remain == 8'd1) state <= S_FREE;
                    end else if (remain == 8'd0) begin
                        state <= S_FREE;
                    end
                end
                S_FREE: begin
                    if (is_drop) drop_pulse <= 1'b1;
                    done_pulse <= 1'b1;
                    state <= S_IDLE;
                end
                default: state <= S_IDLE;
            endcase
        end
    end
endmodule
