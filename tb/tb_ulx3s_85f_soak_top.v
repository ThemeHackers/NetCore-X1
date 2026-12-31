`timescale 1ns/1ps
module tb_ulx3s_85f_soak_top;
    localparam integer UART_BIT_CYCLES = 3;
    localparam integer UART_DIV = UART_BIT_CYCLES + 1;
    localparam integer BIT_NS = UART_DIV * 20;
    localparam [25:0] STATUS_DIV = 26'd12000;

    reg clk = 1'b0;
    always #10 clk = ~clk;

    reg btn_n = 1'b0;
    wire [7:0] led;
    wire ftdi_rxd;

    ulx3s_85f_soak_top #(
        .PLL_SIM(1),
        .STATUS_DIV_MAX(STATUS_DIV),
        .UART_BIT_CYCLES(UART_BIT_CYCLES[15:0])
    ) dut (
        .clk_25mhz(clk),
        .btn_n(btn_n),
        .led(led),
        .ftdi_rxd(ftdi_rxd)
    );

    integer errors = 0;
    reg [7:0] msg [0:84];
    integer i;
    integer j;
    reg [7:0] rxbyte;
    reg [31:0] got_rx;
    reg [31:0] got_tx;
    reg [31:0] got_drop;
    reg [31:0] got_abort;
    reg [31:0] got_crc;
    reg [31:0] got_sig;
    integer lit_ok;
    integer inv_ok;

    task check;
        input cond;
        input [8*72-1:0] name;
        begin
            if (!cond) begin
                errors = errors + 1;
                $display("FAIL: %0s", name);
            end else begin
                $display("PASS: %0s", name);
            end
        end
    endtask

    function [3:0] hexval;
        input [7:0] c;
        begin
            if (c >= 8'h30 && c <= 8'h39)
                hexval = c[3:0];
            else
                hexval = c[3:0] + 4'd9;
        end
    endfunction

    initial begin
        repeat (8) @(posedge clk);
        btn_n = 1'b1;

        @(negedge ftdi_rxd);
        for (i = 0; i < 85; i = i + 1) begin
            if (i > 0)
                @(negedge ftdi_rxd);
            #(BIT_NS + BIT_NS / 2);
            rxbyte = 8'd0;
            for (j = 0; j < 8; j = j + 1) begin
                rxbyte[j] = ftdi_rxd;
                #(BIT_NS);
            end
            msg[i] = rxbyte;
        end

        lit_ok = (msg[0] == 8'h53) && (msg[1] == 8'h4F) && (msg[2] == 8'h41) && (msg[3] == 8'h4B) &&
                 (msg[4] == 8'h20) && (msg[5] == 8'h72) && (msg[6] == 8'h78) && (msg[7] == 8'h3D) &&
                 (msg[16] == 8'h20) && (msg[17] == 8'h74) && (msg[18] == 8'h78) && (msg[19] == 8'h3D) &&
                 (msg[28] == 8'h20) && (msg[29] == 8'h64) && (msg[30] == 8'h72) && (msg[31] == 8'h6F) &&
                 (msg[32] == 8'h70) && (msg[33] == 8'h3D) &&
                 (msg[42] == 8'h20) && (msg[43] == 8'h61) && (msg[44] == 8'h62) && (msg[45] == 8'h6F) &&
                 (msg[46] == 8'h72) && (msg[47] == 8'h74) && (msg[48] == 8'h3D) &&
                 (msg[57] == 8'h20) && (msg[58] == 8'h63) && (msg[59] == 8'h72) && (msg[60] == 8'h63) &&
                 (msg[61] == 8'h3D) &&
                 (msg[70] == 8'h20) && (msg[71] == 8'h73) && (msg[72] == 8'h69) && (msg[73] == 8'h67) &&
                 (msg[74] == 8'h3D) &&
                 (msg[83] == 8'h0D) && (msg[84] == 8'h0A);
        check(lit_ok == 1, "SOAK UART message literal format and CRLF");

        got_rx = 32'd0;
        got_tx = 32'd0;
        got_drop = 32'd0;
        got_abort = 32'd0;
        got_crc = 32'd0;
        got_sig = 32'd0;
        for (i = 0; i < 8; i = i + 1) begin
            got_rx = {got_rx[27:0], hexval(msg[8 + i])};
            got_tx = {got_tx[27:0], hexval(msg[20 + i])};
            got_drop = {got_drop[27:0], hexval(msg[34 + i])};
            got_abort = {got_abort[27:0], hexval(msg[49 + i])};
            got_crc = {got_crc[27:0], hexval(msg[62 + i])};
            got_sig = {got_sig[27:0], hexval(msg[75 + i])};
        end

        check(got_rx == dut.snap_rx, "SOAK UART rx matches snapshot counter");
        check(got_tx == dut.snap_tx, "SOAK UART tx matches snapshot counter");
        check(got_drop == dut.snap_drop, "SOAK UART drop matches snapshot counter");
        check(got_abort == dut.snap_abort, "SOAK UART abort matches snapshot counter");
        check(got_crc == dut.snap_crc, "SOAK UART crc matches snapshot counter");
        check(got_sig == dut.snap_sig, "SOAK UART sig matches snapshot value");

        inv_ok = (dut.snap_rx > 32'd0) && (dut.snap_tx > 32'd0) &&
                 (dut.snap_drop > 32'd0) && (dut.snap_abort > 32'd0) &&
                 (dut.snap_crc > 32'd0) && (dut.snap_sig != 32'd0) &&
                 (dut.snap_drop <= (dut.snap_crc + dut.snap_abort)) &&
                 (dut.snap_rx >= (dut.snap_tx + dut.snap_drop)) &&
                 ((dut.snap_rx - dut.snap_tx - dut.snap_drop) <= 32'd16);
        check(inv_ok == 1, "SOAK counters active and consistent at snapshot");
        check(dut.rx_cnt > dut.snap_rx, "SOAK message uses frozen snapshot while traffic continues");
        check(led[1] == 1'b1 && led[5] == 1'b1 && led[6] == 1'b1 && led[7] == 1'b1,
              "SOAK LEDs show locked and drop/abort/crc seen");

        $display("SOAK snapshot rx=%0d tx=%0d drop=%0d abort=%0d crc=%0d sig=%08h",
                 dut.snap_rx, dut.snap_tx, dut.snap_drop, dut.snap_abort, dut.snap_crc, dut.snap_sig);
        $display("SOAK live     rx=%0d tx=%0d drop=%0d abort=%0d crc=%0d sig=%08h",
                 dut.rx_cnt, dut.tx_cnt, dut.drop_cnt, dut.abort_cnt, dut.crc_cnt, dut.tx_sig);
        if (errors == 0)
            $display("tb_ulx3s_85f_soak_top: ALL PASS");
        else begin
            $display("tb_ulx3s_85f_soak_top: %0d FAILURES", errors);
            $fatal(1, "tb_ulx3s_85f_soak_top FAILED");
        end
        $finish;
    end
endmodule
