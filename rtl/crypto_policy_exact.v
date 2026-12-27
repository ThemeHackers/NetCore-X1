`timescale 1ns/1ps
`include "netcore_pkg.vh"
module crypto_policy_exact #(
    parameter IDX_W = `CRYPTO_IDX_W
) (
    input  wire             clk,
    input  wire             rst_n,
    input  wire             lookup_valid,
    input  wire [31:0]      lookup_ip,
    input  wire [15:0]      lookup_dport,
    input  wire             lookup_l4_valid,
    output reg              hit_o,
    output reg              valid_o,
    input  wire             cfg_we,
    input  wire [31:0]      cfg_ip,
    input  wire [15:0]      cfg_dport,
    input  wire [IDX_W-1:0] cfg_index,
    input  wire             cfg_valid_i
);
    localparam DEPTH = (1 << IDX_W);

    reg [DEPTH*32-1:0] ip_flat;
    reg [DEPTH*16-1:0] port_flat;
    reg [DEPTH-1:0]    vld_mem;

    integer ci;
    reg     found_c;
    always @* begin
        found_c = 1'b0;
        for (ci = 0; ci < DEPTH; ci = ci + 1) begin
            if (vld_mem[ci] &&
                (ip_flat[ci*32 +: 32] == lookup_ip) &&
                (port_flat[ci*16 +: 16] == lookup_dport))
                found_c = 1'b1;
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            hit_o     <= 1'b0;
            valid_o   <= 1'b0;
            vld_mem   <= {DEPTH{1'b0}};
            ip_flat   <= {(DEPTH*32){1'b0}};
            port_flat <= {(DEPTH*16){1'b0}};
        end else begin
            valid_o <= lookup_valid;
            hit_o   <= lookup_valid && lookup_l4_valid && found_c;
            if (cfg_we) begin
                ip_flat[cfg_index*32 +: 32]   <= cfg_ip;
                port_flat[cfg_index*16 +: 16] <= cfg_dport;
                vld_mem[cfg_index]            <= cfg_valid_i;
            end
        end
    end
endmodule
