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

    reg [31:0]      ip_mem   [0:DEPTH-1];
    reg [15:0]      port_mem [0:DEPTH-1];
    reg [DEPTH-1:0] vld_mem;

    wire [DEPTH-1:0] match_vec;
    genvar gi;
    generate
        for (gi = 0; gi < DEPTH; gi = gi + 1) begin : gen_cry_entry
            assign match_vec[gi] = vld_mem[gi] &&
                                   (ip_mem[gi] == lookup_ip) &&
                                   (port_mem[gi] == lookup_dport);
        end
    endgenerate

    wire found_c = |match_vec;

    integer ri;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            hit_o   <= 1'b0;
            valid_o <= 1'b0;
            vld_mem <= {DEPTH{1'b0}};
            for (ri = 0; ri < DEPTH; ri = ri + 1) begin
                ip_mem[ri]   <= 32'd0;
                port_mem[ri] <= 16'd0;
            end
        end else begin
            valid_o <= lookup_valid;
            hit_o   <= lookup_valid && lookup_l4_valid && found_c;
            if (cfg_we) begin
                ip_mem[cfg_index]   <= cfg_ip;
                port_mem[cfg_index] <= cfg_dport;
                for (ri = 0; ri < DEPTH; ri = ri + 1) begin
                    if (cfg_index == ri[IDX_W-1:0])
                        vld_mem[ri] <= cfg_valid_i;
                end
            end
        end
    end
endmodule
