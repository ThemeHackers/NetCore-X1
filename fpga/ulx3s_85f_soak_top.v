`timescale 1ns/1ps
`include "netcore_pkg.vh"
module ulx3s_85f_soak_top #(
    parameter PLL_SIM = 0,
    parameter [25:0] STATUS_DIV_MAX = 26'd49_999_999,
    parameter [15:0] UART_BIT_CYCLES = 16'd433
) (
    input  wire       clk_25mhz,
    input  wire       btn_n,
    output wire [7:0] led,
    output wire       ftdi_rxd
);
    wire clk_100;
    wire clk_50;
    wire pll_locked;

    generate
        if (PLL_SIM) begin : gen_sim_pll
            assign clk_100 = clk_25mhz;
            assign clk_50  = clk_25mhz;
            assign pll_locked = 1'b1;
        end else begin : gen_hw_pll
            ulx3s_pll u_pll (
                .reset(~btn_n),
                .clk_25mhz(clk_25mhz),
                .clk_100(clk_100),
                .clk_50(clk_50),
                .locked(pll_locked)
            );
        end
    endgenerate

    wire core_rst_n = btn_n & pll_locked;

    localparam [`CMD_W-1:0] LPM_CMD =
        {`CMD_KIND_LPM, 1'b1, 32'h0A000000, 6'd24, 8'd7, 4'd0, 73'd0};

    reg                  cdc_wr_en = 1'b0;
    reg  [`CMD_W-1:0]    cdc_wr_data = {`CMD_W{1'b0}};
    wire                 cdc_wr_full;
    reg  [2:0]           cfg_st = 3'd0;
    reg                  init_done = 1'b0;

    always @(posedge clk_100 or negedge core_rst_n) begin
        if (!core_rst_n) begin
            cfg_st      <= 3'd0;
            cdc_wr_en   <= 1'b0;
            cdc_wr_data <= {`CMD_W{1'b0}};
            init_done   <= 1'b0;
        end else begin
            case (cfg_st)
                3'd0: begin
                    cdc_wr_en <= 1'b0;
                    cfg_st    <= 3'd1;
                end
                3'd1: begin
                    if (!cdc_wr_full) begin
                        cdc_wr_data <= LPM_CMD;
                        cdc_wr_en   <= 1'b1;
                        cfg_st      <= 3'd2;
                    end
                end
                3'd2: begin
                    cdc_wr_en <= 1'b0;
                    cfg_st    <= 3'd3;
                end
                3'd3: begin
                    init_done <= 1'b1;
                    cfg_st    <= 3'd4;
                end
                default: begin
                    cdc_wr_en <= 1'b0;
                end
            endcase
        end
    end

    reg [1:0] init_sync;
    always @(posedge clk_50 or negedge core_rst_n) begin
        if (!core_rst_n)
            init_sync <= 2'b00;
        else
            init_sync <= {init_sync[0], init_done};
    end

    wire init_done_50 = init_sync[1];

    function [511:0] mk_frame;
        input [31:0] lfsr;
        input        bad;
        reg   [511:0] f;
        reg   [15:0]  cs;
        begin
            cs = bad ? (16'h148D ^ 16'h0001) : 16'h148D;
            f = 512'd0;
            f[511 -: 48] = 48'h001122334455;
            f[463 -: 48] = 48'h66778899AABB;
            f[415 -: 16] = `ETHERTYPE_IPV4;
            f[399 -: 8]  = 8'h45;
            f[383 -: 16] = 16'd50;
            f[367 -: 16] = 16'h1234;
            f[351 -: 16] = 16'h4000;
            f[335 -: 8]  = 8'd64;
            f[327 -: 8]  = `PROTO_TCP;
            f[319 -: 16] = cs;
            f[303 -: 32] = 32'h0A000001;
            f[271 -: 32] = 32'h0A000005;
            f[239:0]     = {lfsr, lfsr, lfsr, lfsr, lfsr, lfsr, lfsr, lfsr[31:16]};
            mk_frame = f;
        end
    endfunction

    reg                 s_tvalid_r = 1'b0;
    reg                 s_tlast_r = 1'b1;
    reg                 s_tuser_r = 1'b0;
    reg  [511:0]        s_data_r = 512'd0;
    reg  [7:0]          start_cnt = 8'd0;
    reg  [31:0]         lfsr = 32'hACE1_1234;
    reg  [15:0]         pkt_idx = 16'd0;
    reg                 cur_bad = 1'b0;
    wire                s_tready;
    wire [63:0]         s_keep = {64{1'b1}};
    wire                m_tvalid;
    wire [511:0]        m_tdata;
    wire [63:0]         m_tkeep;
    wire                m_tlast;
    wire                dbg_drop;
    wire                dbg_abort;
    wire                dbg_done;
    wire [1:0]          dbg_off;
    wire [7:0]          dbg_egr;
    wire                active_shadow;
    wire [`TCAM_IDX_W-1:0] dbg_tcam_idx;
    wire [31:0]         csr_rdata;
    wire [31:0]         lfsr_next = {lfsr[30:0], lfsr[31] ^ lfsr[21] ^ lfsr[1] ^ lfsr[0]};
    wire [15:0]         pkt_next = pkt_idx + 16'd1;
    wire                next_bad = (pkt_next[5:0] == 6'h3F);
    wire                next_abort = (pkt_next[7:0] == 8'h80);

    netcore_x1_top u_top (
        .clk(clk_50),
        .rst_n(core_rst_n),
        .cfg_clk(clk_100),
        .cfg_rst_n(core_rst_n),
        .cdc_wr_en(cdc_wr_en),
        .cdc_wr_data(cdc_wr_data),
        .cdc_wr_full(cdc_wr_full),
        .s_tvalid(s_tvalid_r),
        .s_tready(s_tready),
        .s_tdata(s_data_r),
        .s_tkeep(s_keep),
        .s_tlast(s_tlast_r),
        .s_tuser(s_tuser_r),
        .m_tvalid(m_tvalid),
        .m_tready(1'b1),
        .m_tdata(m_tdata),
        .m_tkeep(m_tkeep),
        .m_tlast(m_tlast),
        .csr_addr(3'd0),
        .csr_clr(1'b0),
        .csr_rdata(csr_rdata),
        .dbg_drop_pulse(dbg_drop),
        .dbg_abort_pulse(dbg_abort),
        .dbg_done_pulse(dbg_done),
        .dbg_offload(dbg_off),
        .dbg_egress(dbg_egr),
        .dbg_active_shadow(active_shadow),
        .dbg_tcam_idx(dbg_tcam_idx)
    );

    always @(posedge clk_50 or negedge core_rst_n) begin
        if (!core_rst_n) begin
            s_tvalid_r <= 1'b0;
            s_tlast_r  <= 1'b1;
            s_tuser_r  <= 1'b0;
            s_data_r   <= 512'd0;
            start_cnt  <= 8'd0;
            lfsr       <= 32'hACE1_1234;
            pkt_idx    <= 16'd0;
            cur_bad    <= 1'b0;
        end else if (!init_done_50) begin
            s_tvalid_r <= 1'b0;
            start_cnt  <= 8'd0;
        end else if (start_cnt != 8'hFF) begin
            s_tvalid_r <= 1'b0;
            start_cnt  <= start_cnt + 8'd1;
        end else if (!s_tvalid_r) begin
            lfsr       <= lfsr_next;
            s_data_r   <= mk_frame(lfsr_next, 1'b0);
            s_tuser_r  <= 1'b0;
            s_tlast_r  <= 1'b1;
            cur_bad    <= 1'b0;
            pkt_idx    <= 16'd0;
            s_tvalid_r <= 1'b1;
        end else if (s_tready) begin
            lfsr       <= lfsr_next;
            pkt_idx    <= pkt_next;
            s_data_r   <= mk_frame(lfsr_next, next_bad);
            s_tuser_r  <= next_abort;
            s_tlast_r  <= 1'b1;
            cur_bad    <= next_bad;
        end
    end

    wire [31:0] m_fold = m_tdata[31:0] ^ m_tdata[63:32] ^ m_tdata[95:64] ^ m_tdata[127:96] ^
                         m_tdata[159:128] ^ m_tdata[191:160] ^ m_tdata[223:192] ^ m_tdata[255:224] ^
                         m_tdata[287:256] ^ m_tdata[319:288] ^ m_tdata[351:320] ^ m_tdata[383:352] ^
                         m_tdata[415:384] ^ m_tdata[447:416] ^ m_tdata[479:448] ^ m_tdata[511:480] ^
                         m_tkeep[31:0] ^ m_tkeep[63:32];

    reg [31:0] rx_cnt = 32'd0;
    reg [31:0] tx_cnt = 32'd0;
    reg [31:0] drop_cnt = 32'd0;
    reg [31:0] abort_cnt = 32'd0;
    reg [31:0] crc_cnt = 32'd0;
    reg [31:0] tx_sig = 32'd0;
    reg [31:0] snap_rx = 32'd0;
    reg [31:0] snap_tx = 32'd0;
    reg [31:0] snap_drop = 32'd0;
    reg [31:0] snap_abort = 32'd0;
    reg [31:0] snap_crc = 32'd0;
    reg [31:0] snap_sig = 32'd0;

    always @(posedge clk_50 or negedge core_rst_n) begin
        if (!core_rst_n) begin
            rx_cnt    <= 32'd0;
            tx_cnt    <= 32'd0;
            drop_cnt  <= 32'd0;
            abort_cnt <= 32'd0;
            crc_cnt   <= 32'd0;
            tx_sig    <= 32'd0;
        end else begin
            if (s_tvalid_r && s_tready)
                rx_cnt <= rx_cnt + 32'd1;
            if (s_tvalid_r && s_tready && cur_bad)
                crc_cnt <= crc_cnt + 32'd1;
            if (m_tvalid && m_tlast)
                tx_cnt <= tx_cnt + 32'd1;
            if (dbg_drop)
                drop_cnt <= drop_cnt + 32'd1;
            if (dbg_abort)
                abort_cnt <= abort_cnt + 32'd1;
            if (m_tvalid)
                tx_sig <= tx_sig ^ m_fold ^ {24'd0, dbg_egr} ^ {30'd0, dbg_off} ^
                          {26'd0, dbg_tcam_idx} ^ {30'd0, dbg_done, active_shadow};
        end
    end

    function [7:0] hex_char;
        input [3:0] n;
        begin
            if (n < 4'd10)
                hex_char = 8'd48 + {4'd0, n};
            else
                hex_char = 8'd55 + {4'd0, n};
        end
    endfunction

    function [7:0] hex_at;
        input [31:0] v;
        input [2:0]  pos;
        reg   [3:0]  nib;
        begin
            case (pos)
                3'd0: nib = v[31:28];
                3'd1: nib = v[27:24];
                3'd2: nib = v[23:20];
                3'd3: nib = v[19:16];
                3'd4: nib = v[15:12];
                3'd5: nib = v[11:8];
                3'd6: nib = v[7:4];
                default: nib = v[3:0];
            endcase
            hex_at = hex_char(nib);
        end
    endfunction

    function [7:0] msg_byte;
        input [6:0] idx;
        reg   [6:0] off;
        begin
            off = 7'd0;
            case (idx)
                7'd0:  msg_byte = "S";
                7'd1:  msg_byte = "O";
                7'd2:  msg_byte = "A";
                7'd3:  msg_byte = "K";
                7'd4:  msg_byte = " ";
                7'd5:  msg_byte = "r";
                7'd6:  msg_byte = "x";
                7'd7:  msg_byte = "=";
                7'd8, 7'd9, 7'd10, 7'd11, 7'd12, 7'd13, 7'd14, 7'd15: begin
                    off = idx - 7'd8;
                    msg_byte = hex_at(snap_rx, off[2:0]);
                end
                7'd16: msg_byte = " ";
                7'd17: msg_byte = "t";
                7'd18: msg_byte = "x";
                7'd19: msg_byte = "=";
                7'd20, 7'd21, 7'd22, 7'd23, 7'd24, 7'd25, 7'd26, 7'd27: begin
                    off = idx - 7'd20;
                    msg_byte = hex_at(snap_tx, off[2:0]);
                end
                7'd28: msg_byte = " ";
                7'd29: msg_byte = "d";
                7'd30: msg_byte = "r";
                7'd31: msg_byte = "o";
                7'd32: msg_byte = "p";
                7'd33: msg_byte = "=";
                7'd34, 7'd35, 7'd36, 7'd37, 7'd38, 7'd39, 7'd40, 7'd41: begin
                    off = idx - 7'd34;
                    msg_byte = hex_at(snap_drop, off[2:0]);
                end
                7'd42: msg_byte = " ";
                7'd43: msg_byte = "a";
                7'd44: msg_byte = "b";
                7'd45: msg_byte = "o";
                7'd46: msg_byte = "r";
                7'd47: msg_byte = "t";
                7'd48: msg_byte = "=";
                7'd49, 7'd50, 7'd51, 7'd52, 7'd53, 7'd54, 7'd55, 7'd56: begin
                    off = idx - 7'd49;
                    msg_byte = hex_at(snap_abort, off[2:0]);
                end
                7'd57: msg_byte = " ";
                7'd58: msg_byte = "c";
                7'd59: msg_byte = "r";
                7'd60: msg_byte = "c";
                7'd61: msg_byte = "=";
                7'd62, 7'd63, 7'd64, 7'd65, 7'd66, 7'd67, 7'd68, 7'd69: begin
                    off = idx - 7'd62;
                    msg_byte = hex_at(snap_crc, off[2:0]);
                end
                7'd70: msg_byte = " ";
                7'd71: msg_byte = "s";
                7'd72: msg_byte = "i";
                7'd73: msg_byte = "g";
                7'd74: msg_byte = "=";
                7'd75, 7'd76, 7'd77, 7'd78, 7'd79, 7'd80, 7'd81, 7'd82: begin
                    off = idx - 7'd75;
                    msg_byte = hex_at(snap_sig, off[2:0]);
                end
                7'd83: msg_byte = 8'h0D;
                default: msg_byte = 8'h0A;
            endcase
        end
    endfunction

    reg        uart_start = 1'b0;
    reg  [7:0] uart_data = 8'd0;
    wire       uart_busy;
    wire       uart_txd;

    reg  [1:0]  ustate = 2'd0;
    reg  [6:0]  msg_idx = 7'd0;
    reg  [25:0] status_div = 26'd0;
    wire [25:0] status_next = status_div + 26'd1;

    always @(posedge clk_50 or negedge core_rst_n) begin
        if (!core_rst_n) begin
            uart_start <= 1'b0;
            uart_data  <= 8'd0;
            ustate     <= 2'd0;
            msg_idx    <= 7'd0;
            status_div <= 26'd0;
            snap_rx    <= 32'd0;
            snap_tx    <= 32'd0;
            snap_drop  <= 32'd0;
            snap_abort <= 32'd0;
            snap_crc   <= 32'd0;
            snap_sig   <= 32'd0;
        end else begin
            status_div <= (status_div == STATUS_DIV_MAX) ? 26'd0 : status_next;
            case (ustate)
                2'd0: begin
                    uart_start <= 1'b0;
                    if (status_div == STATUS_DIV_MAX) begin
                        snap_rx    <= rx_cnt;
                        snap_tx    <= tx_cnt;
                        snap_drop  <= drop_cnt;
                        snap_abort <= abort_cnt;
                        snap_crc   <= crc_cnt;
                        snap_sig   <= tx_sig;
                        msg_idx    <= 7'd0;
                        ustate     <= 2'd1;
                    end
                end
                2'd1: begin
                    if (!uart_busy) begin
                        uart_data  <= msg_byte(msg_idx);
                        uart_start <= 1'b1;
                        ustate     <= 2'd2;
                    end
                end
                2'd2: begin
                    if (uart_start)
                        uart_start <= 1'b0;
                    else if (!uart_busy) begin
                        if (msg_idx == 7'd84) begin
                            ustate <= 2'd0;
                        end else begin
                            msg_idx <= msg_idx + 7'd1;
                            ustate  <= 2'd1;
                        end
                    end
                end
                default: ustate <= 2'd0;
            endcase
        end
    end

    soak_uart_tx #(
        .BIT_CYCLES(UART_BIT_CYCLES)
    ) u_uart (
        .clk(clk_50),
        .rst_n(core_rst_n),
        .start(uart_start),
        .data(uart_data),
        .busy(uart_busy),
        .txd(uart_txd)
    );

    assign ftdi_rxd = uart_txd;

    reg [24:0] hb = 25'd0;
    always @(posedge clk_50 or negedge core_rst_n) begin
        if (!core_rst_n)
            hb <= 25'd0;
        else
            hb <= hb + 25'd1;
    end

    reg crc_seen = 1'b0;
    reg drop_seen = 1'b0;
    reg abort_seen = 1'b0;
    always @(posedge clk_50 or negedge core_rst_n) begin
        if (!core_rst_n) begin
            crc_seen   <= 1'b0;
            drop_seen  <= 1'b0;
            abort_seen <= 1'b0;
        end else begin
            if (s_tvalid_r && s_tready && cur_bad)
                crc_seen <= 1'b1;
            if (dbg_drop)
                drop_seen <= 1'b1;
            if (dbg_abort)
                abort_seen <= 1'b1;
        end
    end

    assign led[0] = hb[24];
    assign led[1] = pll_locked;
    assign led[2] = s_tready;
    assign led[3] = m_tvalid;
    assign led[4] = uart_busy;
    assign led[5] = drop_seen;
    assign led[6] = abort_seen;
    assign led[7] = crc_seen;
endmodule

module soak_uart_tx #(
    parameter [15:0] BIT_CYCLES = 16'd433
) (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       start,
    input  wire [7:0] data,
    output reg        busy,
    output reg        txd
);
    reg [15:0] baud_cnt;
    reg [3:0]  bit_idx;
    reg [9:0]  shreg;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            busy     <= 1'b0;
            txd      <= 1'b1;
            baud_cnt <= 16'd0;
            bit_idx  <= 4'd0;
            shreg    <= 10'h3FF;
        end else if (!busy) begin
            txd <= 1'b1;
            if (start) begin
                shreg    <= {1'b1, data, 1'b0};
                busy     <= 1'b1;
                baud_cnt <= 16'd0;
                bit_idx  <= 4'd0;
                txd      <= 1'b0;
            end
        end else begin
            if (baud_cnt == BIT_CYCLES) begin
                baud_cnt <= 16'd0;
                if (bit_idx == 4'd9) begin
                    busy <= 1'b0;
                    txd  <= 1'b1;
                end else begin
                    bit_idx <= bit_idx + 4'd1;
                    shreg   <= {1'b1, shreg[9:1]};
                    txd     <= shreg[1];
                end
            end else begin
                baud_cnt <= baud_cnt + 16'd1;
            end
        end
    end
endmodule
