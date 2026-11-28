`timescale 1ns/1ps
module tb_gc0308_rgb565_to_vfb;
    reg rst_n = 1'b0;
    reg vfb_ready = 1'b0;
    reg cam_pclk = 1'b0;
    reg cam_vsync = 1'b0;
    reg [7:0] cam_byte = 8'h00;
    reg cam_byte_valid = 1'b0;
    reg [10:0] line_byte_count = 11'd0;

    wire cam_pixel_clk, cam_vs_n, cam_de;
    wire [15:0] cam_rgb565;
    wire byte_pair_error, fifo_overflow, fifo_underflow;

    integer observed = 0;
    integer line_done = 0;
    integer monitor_active = 0;
    integer line_id = 0;
    integer i;
    reg [15:0] expected_pixel;

    always #20.833 cam_pclk = ~cam_pclk;

    gc0308_rgb565_to_vfb #(
        .LINE_BYTES(1280),
        .FIFO_ADDR_BITS(3)
    ) dut (
        .rst_n(rst_n),
        .vfb_ready(vfb_ready),
        .cam_pclk(cam_pclk),
        .cam_vsync(cam_vsync),
        .cam_byte(cam_byte),
        .cam_byte_valid(cam_byte_valid),
        .line_byte_count(line_byte_count),
        .cam_pixel_clk(cam_pixel_clk),
        .cam_vs_n(cam_vs_n),
        .cam_de(cam_de),
        .cam_rgb565(cam_rgb565),
        .byte_pair_error(byte_pair_error),
        .fifo_overflow(fifo_overflow),
        .fifo_underflow(fifo_underflow)
    );

    function [15:0] pattern;
        input integer index;
        begin pattern = 16'hA500 ^ index; end
    endfunction

    always @(posedge cam_pixel_clk) begin
        if (!rst_n) begin
            observed = 0;
            line_done = 0;
            monitor_active = 0;
        end else if (cam_de) begin
            if (cam_vs_n !== 1'b1) begin
                $display("FAIL: VS_N not high during active pixel data");
                $fatal(1);
            end
            expected_pixel = pattern(line_id * 640 + observed);
            if (cam_rgb565 !== expected_pixel) begin
                $display("FAIL line %0d pixel %0d: got %h expected %h",
                         line_id, observed, cam_rgb565, expected_pixel);
                $fatal(1);
            end
            observed = observed + 1;
            monitor_active = 1;
            if (observed > 640) begin
                $display("FAIL: more than 640 DE samples in line");
                $fatal(1);
            end
        end else if (monitor_active) begin
            if (observed != 640) begin
                $display("FAIL: DE gap after %0d pixels in line %0d", observed, line_id);
                $fatal(1);
            end
            monitor_active = 0;
            observed = 0;
            line_done = line_done + 1;
        end
    end

    task send_line;
        input integer id;
        input integer blank_cycles;
        integer n;
        reg [15:0] p;
        begin
            line_id = id;
            repeat (blank_cycles) @(posedge cam_pclk);
            for (n = 0; n < 640; n = n + 1) begin
                p = pattern(id * 640 + n);
                @(posedge cam_pclk);
                #1;
                cam_byte_valid = 1'b1;
                cam_byte = p[15:8];
                line_byte_count = (n * 2) + 1;

                @(posedge cam_pclk);
                #1;
                cam_byte_valid = 1'b1;
                cam_byte = p[7:0];
                line_byte_count = (n * 2) + 2;
            end
            @(posedge cam_pclk);
            #1;
            cam_byte_valid = 1'b0;
            line_byte_count = 11'd0;
            repeat (12) @(posedge cam_pclk);
        end
    endtask

    initial begin
        repeat (5) @(posedge cam_pclk);
        #2 rst_n = 1'b1;
        repeat (5) @(posedge cam_pclk);
        #1 vfb_ready = 1'b1;

        // VSYNC is low during sync and high through the active frame.
        cam_vsync = 1'b1;
        repeat (8) @(posedge cam_pclk);

        // Different blanking lengths change line-start phase relative to PCLK/2.
        send_line(0, 3);
        send_line(1, 4);

        cam_vsync = 1'b0;
        repeat (12) @(posedge cam_pclk);

        if (line_done != 2) begin
            $display("FAIL: completed %0d lines, expected 2", line_done);
            $fatal(1);
        end
        if (byte_pair_error || fifo_overflow || fifo_underflow) begin
            $display("FAIL flags: pair=%b overflow=%b underflow=%b",
                     byte_pair_error, fifo_overflow, fifo_underflow);
            $fatal(1);
        end
        if (cam_vs_n !== 1'b0) begin
            $display("FAIL: VS_N did not follow the buffered falling edge");
            $fatal(1);
        end
        $display("PASS: two 640-pixel lines, continuous DE, RGB565 order and buffered VSYNC");
        $finish;
    end
endmodule
