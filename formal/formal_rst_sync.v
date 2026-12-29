module formal_rst_sync (
    input wire clk,
    input wire rst_n_in
);
    wire rst_n_out;

    rst_sync #(.STAGES(2)) dut (
        .clk(clk),
        .rst_n_in(rst_n_in),
        .rst_n_out(rst_n_out)
    );

    reg       f_past_valid = 1'b0;
    reg [1:0] f_in_hist    = 2'b00;

    always @(posedge clk) begin
        f_past_valid <= 1'b1;
        if (!f_past_valid) begin
            assume(!rst_n_in);
            f_in_hist <= 2'b00;
        end else begin
            f_in_hist <= {f_in_hist[0], rst_n_in};
            if (!rst_n_in) begin
                assert(rst_n_out == 1'b0);
            end else if (!f_in_hist[0] || !f_in_hist[1]) begin
                assert(rst_n_out == 1'b0);
            end else begin
                assert(rst_n_out == 1'b1);
            end
        end
    end
endmodule
