`timescale 1ns/1ps
module rst_sync #(
    parameter STAGES = 2
) (
    input  wire clk,
    input  wire rst_n_in,
    output wire rst_n_out
);
    reg [STAGES-1:0] sync_q;

    always @(posedge clk or negedge rst_n_in) begin
        if (!rst_n_in)
            sync_q <= {STAGES{1'b0}};
        else
            sync_q <= {sync_q[STAGES-2:0], 1'b1};
    end

    assign rst_n_out = sync_q[STAGES-1];
endmodule
