// tb_cdc_async_fifo.v - Async FIFO across two clock domains: order, full/empty, wrap.
`timescale 1ns/1ps
module tb_cdc_async_fifo;
    reg wr_clk = 0, rd_clk = 0;
    reg wr_rst_n = 0, rd_rst_n = 0;
    always #2 wr_clk = ~wr_clk;   // 250 MHz scaled (period 4)
    always #1 rd_clk = ~rd_clk;   // 500 MHz scaled (period 2, 2x write)

    reg        wr_en = 0, rd_en = 0;
    reg  [7:0] wr_data = 0;
    wire [7:0] rd_data;
    wire       wr_full, rd_empty;

    cdc_async_fifo #(.DATA_W(8), .ADDR_W(4)) dut (
        .wr_clk(wr_clk), .wr_rst_n(wr_rst_n), .wr_en(wr_en), .wr_data(wr_data),
        .wr_full(wr_full),
        .rd_clk(rd_clk), .rd_rst_n(rd_rst_n), .rd_en(rd_en),
        .rd_data(rd_data), .rd_empty(rd_empty));

    integer errors = 0;
    integer i;
    reg [7:0] expected [0:63];
    integer exp_head = 0, exp_tail = 0;

    task check;
        input cond; input [8*48-1:0] name;
        begin
            if (!cond) begin errors = errors + 1; $display("FAIL: %0s", name); end
            else $display("PASS: %0s", name);
        end
    endtask

    task wr1;
        input [7:0] v;
        begin
            @(negedge wr_clk); wr_data = v; wr_en = 1;
            @(posedge wr_clk); @(negedge wr_clk); wr_en = 0;
            expected[exp_tail] = v; exp_tail = exp_tail + 1;
        end
    endtask

    task rd1;
        output [7:0] v;
        begin
            @(negedge rd_clk); rd_en = 1;
            @(posedge rd_clk); #0; v = rd_data; // head word during read cycle
            @(negedge rd_clk); rd_en = 0;
        end
    endtask

    reg [7:0] got;
    initial begin
        // initial expression above would miss first word; use explicit sequence
        repeat (4) @(posedge rd_clk);
        wr_rst_n = 1; rd_rst_n = 1;
        repeat (4) @(posedge rd_clk);
        check(rd_empty === 1'b1, "C1 empty after reset");

        // write 10 words (faster reader drains concurrently sometimes)
        for (i = 0; i < 10; i = i + 1) wr1(i * 7 + 3);

        // drain all, verify order across clock domains
        exp_head = 0;
        begin : drain1
            integer guard; reg ok;
            ok = 1;
            for (guard = 0; guard < 200 && exp_head < 10; guard = guard + 1) begin
                @(negedge rd_clk);
                if (!rd_empty) begin
                    got = rd_data; rd_en = 1;
                    @(posedge rd_clk); @(negedge rd_clk); rd_en = 0;
                    if (got !== expected[exp_head]) begin ok = 0; $display("got %0d exp %0d", got, expected[exp_head]); end
                    exp_head = exp_head + 1;
                end
            end
            check(ok && exp_head == 10, "C2 10 words FIFO order across CDC");
        end
        repeat (6) @(posedge rd_clk);
        check(rd_empty === 1'b1, "C3 empty after drain");

        // fill to full (depth 16): write 16 without reading
        for (i = 0; i < 16; i = i + 1) wr1(8'hA0 + i);
        @(negedge wr_clk);
        check(wr_full === 1'b1, "C4 full asserted at depth 16");

        // drain 16 and verify (wrap-around of pointers exercised next)
        exp_head = 10;
        begin : drain2
            integer guard; reg ok;
            ok = 1;
            for (guard = 0; guard < 400 && exp_head < 26; guard = guard + 1) begin
                @(negedge rd_clk);
                if (!rd_empty) begin
                    got = rd_data; rd_en = 1;
                    @(posedge rd_clk); @(negedge rd_clk); rd_en = 0;
                    if (got !== expected[exp_head]) begin ok = 0; $display("got %0d exp %0d", got, expected[exp_head]); end
                    exp_head = exp_head + 1;
                end
            end
            check(ok && exp_head == 26, "C5 16 words drained in order after full");
        end

        // wrap-around: 20 more words in two bursts (depth=16, so drain between)
        for (i = 0; i < 10; i = i + 1) wr1(8'h10 + i);
        exp_head = 26;
        begin : drain3
            integer guard; reg ok;
            ok = 1;
            for (guard = 0; guard < 600 && exp_head < 36; guard = guard + 1) begin
                @(negedge rd_clk);
                if (!rd_empty) begin
                    got = rd_data; rd_en = 1;
                    @(posedge rd_clk); @(negedge rd_clk); rd_en = 0;
                    if (got !== expected[exp_head]) begin ok = 0; end
                    exp_head = exp_head + 1;
                end
            end
            check(ok && exp_head == 36, "C6a wrap-around burst1 10 words in order");
        end
        for (i = 0; i < 10; i = i + 1) wr1(8'h20 + i);
        begin : drain4
            integer guard; reg ok;
            ok = 1;
            for (guard = 0; guard < 600 && exp_head < 46; guard = guard + 1) begin
                @(negedge rd_clk);
                if (!rd_empty) begin
                    got = rd_data; rd_en = 1;
                    @(posedge rd_clk); @(negedge rd_clk); rd_en = 0;
                    if (got !== expected[exp_head]) begin ok = 0; end
                    exp_head = exp_head + 1;
                end
            end
            check(ok && exp_head == 46, "C6b wrap-around burst2 10 words in order");
        end

        if (errors == 0) $display("tb_cdc_async_fifo: ALL PASS");
        else $display("tb_cdc_async_fifo: %0d FAILURES", errors);
        if (errors != 0) $fatal(1, "tb_cdc FAILED");
        $finish;
    end
endmodule
