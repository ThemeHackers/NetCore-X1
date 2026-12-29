`timescale 1ns/1ps
`include "netcore_pkg.vh"
module netcore_deparser_512b (
    input  wire                  clk,
    input  wire                  rst_n,
    input  wire                  in_valid,
    output wire                  in_ready,
    input  wire [`DESC_W-1:0]    in_desc,
    input  wire [`BUF_PTR_W-1:0] buf_head_ptr,
    input  wire [`BUF_LEN_W-1:0] buf_beats,
    input  wire [6:0]            buf_lastkeep,
    input  wire                  buf_head_valid,
    input  wire                  buf_head_committed,
    input  wire                  buf_head_err,
    input  wire [511:0]          buf_rd_data,
    input  wire                  buf_rd_valid,
    output wire                  buf_pop,
    output wire                  buf_free,
    output wire                  m_tvalid,
    input  wire                  m_tready,
    output wire [511:0]          m_tdata,
    output wire [63:0]           m_tkeep,
    output wire                  m_tlast,
    output reg                   drop_pulse,
    output reg                   abort_pulse,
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

    reg [2:0]            state;
    reg [`BUF_PTR_W-1:0] work_ptr;
    reg [47:0]           work_dmac;
    reg [47:0]           work_smac;
    reg [7:0]            work_ttl;
    reg [15:0]           work_csum;
    reg                  work_vlan;
    reg [511:0]          hdr_beat;
    reg [`BUF_LEN_W-1:0] total_beats;
    reg [6:0]            lastkeep;
    reg [`BUF_LEN_W-1:0] remain;
    reg                  is_drop;
    reg                  is_abort;

    wire [63:0] last_keep_mask;
    genvar gk;
    generate
        for (gk = 0; gk < 64; gk = gk + 1) begin : gen_keep_mask
            assign last_keep_mask[63-gk] = (lastkeep > gk[6:0]);
        end
    endgenerate

    wire [511:0] patched_beat0_c = {
        work_dmac,
        work_smac,
        buf_rd_data[415:336],
        work_ttl,
        buf_rd_data[327:320],
        work_csum,
        buf_rd_data[303:0]
    };

    wire [511:0] patched_beat0_vlan_c = {
        work_dmac,
        work_smac,
        buf_rd_data[415:304],
        work_ttl,
        buf_rd_data[295:288],
        work_csum,
        buf_rd_data[271:0]
    };

    wire wait_hit = (state == S_WAITBUF) && buf_head_valid && buf_head_committed &&
                    buf_rd_valid && (buf_head_ptr == work_ptr);

    assign in_ready = (state == S_IDLE);
    assign m_tvalid = (state == S_SEND0) ||
                      ((state == S_PAYLOAD) && buf_rd_valid && (remain != {`BUF_LEN_W{1'b0}}));
    assign m_tdata  = (state == S_PAYLOAD) ? buf_rd_data : hdr_beat;
    assign m_tlast  = (state == S_SEND0) ? (total_beats == {{(`BUF_LEN_W-1){1'b0}}, 1'b1}) :
                      (state == S_PAYLOAD) ? (remain == {{(`BUF_LEN_W-1){1'b0}}, 1'b1}) : 1'b0;
    assign m_tkeep  = (state == S_SEND0) ?
                        ((total_beats == {{(`BUF_LEN_W-1){1'b0}}, 1'b1}) ? last_keep_mask : {64{1'b1}}) :
                      (state == S_PAYLOAD) ?
                        ((remain == {{(`BUF_LEN_W-1){1'b0}}, 1'b1}) ? last_keep_mask : {64{1'b1}}) :
                        64'd0;
    assign buf_pop  = wait_hit ||
                      ((state == S_PAYLOAD) && m_tvalid && m_tready) ||
                      ((state == S_DISCARD) && buf_rd_valid && (remain != {`BUF_LEN_W{1'b0}}));
    assign buf_free = (state == S_FREE);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state        <= S_IDLE;
            work_ptr     <= {`BUF_PTR_W{1'b0}};
            work_dmac    <= 48'd0;
            work_smac    <= 48'd0;
            work_ttl     <= 8'd0;
            work_csum    <= 16'd0;
            work_vlan    <= 1'b0;
            hdr_beat     <= 512'd0;
            total_beats  <= {`BUF_LEN_W{1'b0}};
            lastkeep     <= 7'd0;
            remain       <= {`BUF_LEN_W{1'b0}};
            is_drop      <= 1'b0;
            is_abort     <= 1'b0;
            drop_pulse   <= 1'b0;
            abort_pulse  <= 1'b0;
            done_pulse   <= 1'b0;
            last_offload <= 2'd0;
            last_egress  <= 8'd0;
        end else begin
            drop_pulse  <= 1'b0;
            abort_pulse <= 1'b0;
            done_pulse  <= 1'b0;
            case (state)
                S_IDLE: begin
                    if (in_valid) begin
                        is_drop      <= in_desc[`DESC_DROP];
                        is_abort     <= 1'b0;
                        last_offload <= in_desc[`DESC_OFFLOAD +: 2];
                        last_egress  <= in_desc[`DESC_EGRESS +: 8];
                        work_ptr     <= in_desc[`DESC_PTR +: `BUF_PTR_W];
                        work_dmac    <= in_desc[`DESC_DMAC +: 48];
                        work_smac    <= in_desc[`DESC_SMAC +: 48];
                        work_ttl     <= in_desc[`DESC_TTL +: 8];
                        work_csum    <= in_desc[`DESC_CSUM +: 16];
                        work_vlan    <= in_desc[`DESC_VLAN];
                        state        <= S_WAITBUF;
                    end
                end
                S_WAITBUF: begin
                    if (wait_hit) begin
                        total_beats <= buf_beats;
                        lastkeep    <= buf_lastkeep;
                        remain      <= (buf_beats > {{(`BUF_LEN_W-1){1'b0}}, 1'b1}) ?
                                       (buf_beats - {{(`BUF_LEN_W-1){1'b0}}, 1'b1}) :
                                       {`BUF_LEN_W{1'b0}};
                        if (is_drop || buf_head_err) begin
                            is_drop      <= 1'b1;
                            is_abort     <= buf_head_err;
                            last_offload <= 2'd0;
                            last_egress  <= 8'd0;
                            state        <= (buf_beats > {{(`BUF_LEN_W-1){1'b0}}, 1'b1}) ? S_DISCARD : S_FREE;
                        end else begin
                            hdr_beat <= work_vlan ? patched_beat0_vlan_c : patched_beat0_c;
                            state    <= S_SEND0;
                        end
                    end
                end
                S_SEND0: begin
                    if (m_tready) begin
                        state <= (total_beats == {{(`BUF_LEN_W-1){1'b0}}, 1'b1}) ? S_FREE : S_PAYLOAD;
                    end
                end
                S_PAYLOAD: begin
                    if (m_tvalid && m_tready) begin
                        remain <= remain - {{(`BUF_LEN_W-1){1'b0}}, 1'b1};
                        if (remain == {{(`BUF_LEN_W-1){1'b0}}, 1'b1})
                            state <= S_FREE;
                    end
                end
                S_DISCARD: begin
                    if (buf_rd_valid && (remain != {`BUF_LEN_W{1'b0}})) begin
                        remain <= remain - {{(`BUF_LEN_W-1){1'b0}}, 1'b1};
                        if (remain == {{(`BUF_LEN_W-1){1'b0}}, 1'b1})
                            state <= S_FREE;
                    end else if (remain == {`BUF_LEN_W{1'b0}}) begin
                        state <= S_FREE;
                    end
                end
                S_FREE: begin
                    if (is_drop)
                        drop_pulse <= 1'b1;
                    if (is_abort)
                        abort_pulse <= 1'b1;
                    done_pulse <= 1'b1;
                    state      <= S_IDLE;
                end
                default: state <= S_IDLE;
            endcase
        end
    end
endmodule
