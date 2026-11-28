
/*
 *  SVO - Simple Video Out FPGA Core
 *
 *  Copyright (C) 2014  Clifford Wolf <clifford.at>
 *
 *  Permission to use, copy, modify, and/or distribute this software for any
 *  purpose with or without fee is hereby granted, provided that the above
 *  copyright notice and this permission notice appear in all copies.
 *
 *  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
 */

`timescale 1ns / 1ps
`include "svo_defines.vh"

module svo_tmds (
    input clk,
    input resetn,
    input de,
    input [1:0] ctrl,
    input [7:0] din,
    output reg [9:0] dout
);

    wire [7:0] D = din;

    function [3:0] N1;
        input [7:0] bits;
        integer i;
        begin
            N1 = 4'd0;
            for (i = 0; i < 8; i = i + 1)
                N1 = N1 + bits[i];
        end
    endfunction

    function [3:0] N0;
        input [7:0] bits;
        integer i;
        begin
            N0 = 4'd0;
            for (i = 0; i < 8; i = i + 1)
                N0 = N0 + !bits[i];
        end
    endfunction

    /*
     * Return a signed 8-bit difference between two unsigned
     * 4-bit population counts.
     *
     * Valid range: -8 ... +8
     */
    function signed [7:0] count_diff;
        input [3:0] a;
        input [3:0] b;

        reg signed [4:0] a_ext;
        reg signed [4:0] b_ext;
        reg signed [4:0] diff;

        begin
            a_ext = $signed({1'b0, a});
            b_ext = $signed({1'b0, b});

            diff = a_ext - b_ext;

            count_diff = {{3{diff[4]}}, diff};
        end
    endfunction

    reg [9:0] dout_buf2;
    reg [9:0] q_out;
    reg [9:0] q_out_next;

    reg [3:0] N0_q_m;
    reg [3:0] N1_q_m;

    reg signed [7:0] cnt;
    reg signed [7:0] cnt_next;
    reg signed [7:0] cnt_tmp;

    reg [8:0] q_m;

    always @(posedge clk) begin

        if (!resetn) begin
            cnt   <= 8'sd0;
            q_out <= 10'd0;
        end

        else if (!de) begin

            cnt <= 8'sd0;

            case (ctrl)
                2'b00: q_out <= 10'b1101010100;
                2'b01: q_out <= 10'b0010101011;
                2'b10: q_out <= 10'b0101010100;
                2'b11: q_out <= 10'b1010101011;
            endcase

        end

        else begin

            /*
             * Stage 1: Transition minimization
             */

            if ((N1(D) > 4'd4) ||
                ((N1(D) == 4'd4) && (D[0] == 1'b0))) begin

                q_m[0] = D[0];
                q_m[1] = q_m[0] ^~ D[1];
                q_m[2] = q_m[1] ^~ D[2];
                q_m[3] = q_m[2] ^~ D[3];
                q_m[4] = q_m[3] ^~ D[4];
                q_m[5] = q_m[4] ^~ D[5];
                q_m[6] = q_m[5] ^~ D[6];
                q_m[7] = q_m[6] ^~ D[7];
                q_m[8] = 1'b0;

            end

            else begin

                q_m[0] = D[0];
                q_m[1] = q_m[0] ^ D[1];
                q_m[2] = q_m[1] ^ D[2];
                q_m[3] = q_m[2] ^ D[3];
                q_m[4] = q_m[3] ^ D[4];
                q_m[5] = q_m[4] ^ D[5];
                q_m[6] = q_m[5] ^ D[6];
                q_m[7] = q_m[6] ^ D[7];
                q_m[8] = 1'b1;

            end

            /*
             * Stage 2: Count zeros and ones in q_m
             */

            N0_q_m = N0(q_m[7:0]);
            N1_q_m = N1(q_m[7:0]);

            /*
             * Stage 3: DC balance
             */

            if ((cnt == 8'sd0) ||
                (N1_q_m == N0_q_m)) begin

                q_out_next[9]   = ~q_m[8];
                q_out_next[8]   =  q_m[8];
                q_out_next[7:0] = q_m[8] ?
                                   q_m[7:0] :
                                   ~q_m[7:0];

                if (q_m[8] == 1'b0) begin
                    cnt_next = cnt + count_diff(N0_q_m, N1_q_m);
                end

                else begin
                    cnt_next = cnt + count_diff(N1_q_m, N0_q_m);
                end

            end

            else if (
                ((cnt > 8'sd0) && (N1_q_m > N0_q_m)) ||
                ((cnt < 8'sd0) && (N0_q_m > N1_q_m))
            ) begin

                q_out_next[9]   = 1'b1;
                q_out_next[8]   = q_m[8];
                q_out_next[7:0] = ~q_m[7:0];

                cnt_tmp = cnt + count_diff(N0_q_m, N1_q_m);

                if (q_m[8] == 1'b1)
                    cnt_next = cnt_tmp + 8'sd2;
                else
                    cnt_next = cnt_tmp;

            end

            else begin

                q_out_next[9]   = 1'b0;
                q_out_next[8]   = q_m[8];
                q_out_next[7:0] = q_m[7:0];

                cnt_tmp = cnt + count_diff(N1_q_m, N0_q_m);

                if (q_m[8] == 1'b1)
                    cnt_next = cnt_tmp;
                else
                    cnt_next = cnt_tmp - 8'sd2;

            end

            cnt   <= cnt_next;
            q_out <= q_out_next;

        end

        /*
         * Pipeline output stages
         */

        dout_buf2 <= q_out;
        dout      <= dout_buf2;

    end

endmodule