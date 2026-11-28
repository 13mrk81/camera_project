/*
 * Pixel-stream input adapter for the SVO encoder and Tang Nano 4K TMDS PHY.
 *
 * RGB888 pixel stream -> SVO encoder -> TMDS encoder
 * -> OSER10 -> TLVDS_OBUF
 */

`timescale 1ns / 1ps
`include "svo_defines.vh"

module svo_stream_tx #(
    parameter SVO_MODE      = "640x480V",
    parameter SVO_FRAMERATE = 60
) (
    input  wire        clk_pixel,
    input  wire        clk_5x_pixel,
    input  wire        resetn,
    input  wire        pll_locked,

    input  wire        pixel_valid_i,
    output wire        pixel_ready_o,
    input  wire [23:0] pixel_data_i,
    input  wire        pixel_sof_i,

    output wire        O_tmds_clk_p,
    output wire        O_tmds_clk_n,
    output wire [2:0]  O_tmds_data_p,
    output wire [2:0]  O_tmds_data_n
);

    reg [3:0] resetn_pixel_q;
    reg [3:0] locked_pixel_q;

    always @(posedge clk_pixel or negedge resetn) begin
        if (!resetn) begin
            resetn_pixel_q <= 4'b0000;
            locked_pixel_q <= 4'b0000;
        end else begin
            resetn_pixel_q <= {resetn_pixel_q[2:0], 1'b1};
            locked_pixel_q <= {locked_pixel_q[2:0], pll_locked};
        end
    end

    wire video_resetn = resetn_pixel_q[3] & locked_pixel_q[3];

    wire enc_valid;
    wire [23:0] enc_data;
    wire [3:0] enc_user;

    svo_enc #(
        .SVO_MODE(SVO_MODE),
        .SVO_FRAMERATE(SVO_FRAMERATE),
        .SVO_BITS_PER_PIXEL(24),
        .SVO_BITS_PER_RED(8),
        .SVO_BITS_PER_GREEN(8),
        .SVO_BITS_PER_BLUE(8),
        .SVO_BITS_PER_ALPHA(0)
    ) u_svo_enc (
        .clk(clk_pixel),
        .resetn(video_resetn),

        .in_axis_tvalid(pixel_valid_i),
        .in_axis_tready(pixel_ready_o),
        .in_axis_tdata(pixel_data_i),
        .in_axis_tuser(pixel_sof_i),

        .out_axis_tvalid(enc_valid),
        .out_axis_tready(1'b1),
        .out_axis_tdata(enc_data),
        .out_axis_tuser(enc_user)
    );

    wire [2:0] tmds_serial;

    wire [2:0] tmds_d0, tmds_d1, tmds_d2, tmds_d3, tmds_d4;
    wire [2:0] tmds_d5, tmds_d6, tmds_d7, tmds_d8, tmds_d9;

    svo_tmds u_tmds_red (
        .clk(clk_pixel),
        .resetn(video_resetn),
        .de(!enc_user[3]),
        .ctrl(enc_user[2:1]),
        .din(enc_data[23:16]),
        .dout({
            tmds_d9[0], tmds_d8[0], tmds_d7[0],
            tmds_d6[0], tmds_d5[0], tmds_d4[0],
            tmds_d3[0], tmds_d2[0], tmds_d1[0],
            tmds_d0[0]
        })
    );

    svo_tmds u_tmds_green (
        .clk(clk_pixel),
        .resetn(video_resetn),
        .de(!enc_user[3]),
        .ctrl(2'b00),
        .din(enc_data[15:8]),
        .dout({
            tmds_d9[1], tmds_d8[1], tmds_d7[1],
            tmds_d6[1], tmds_d5[1], tmds_d4[1],
            tmds_d3[1], tmds_d2[1], tmds_d1[1],
            tmds_d0[1]
        })
    );

    svo_tmds u_tmds_blue (
        .clk(clk_pixel),
        .resetn(video_resetn),
        .de(!enc_user[3]),
        .ctrl(2'b00),
        .din(enc_data[7:0]),
        .dout({
            tmds_d9[2], tmds_d8[2], tmds_d7[2],
            tmds_d6[2], tmds_d5[2], tmds_d4[2],
            tmds_d3[2], tmds_d2[2], tmds_d1[2],
            tmds_d0[2]
        })
    );

    OSER10 u_tmds_serializer [2:0] (
        .Q(tmds_serial),

        .D0(tmds_d0),
        .D1(tmds_d1),
        .D2(tmds_d2),
        .D3(tmds_d3),
        .D4(tmds_d4),
        .D5(tmds_d5),
        .D6(tmds_d6),
        .D7(tmds_d7),
        .D8(tmds_d8),
        .D9(tmds_d9),

        .PCLK(clk_pixel),
        .FCLK(clk_5x_pixel),
        .RESET(!video_resetn)
    );

    /*
     * Tang Nano 4K uses TLVDS_OBUF.
     * Both differential outputs must reach top-level ports.
     */

    TLVDS_OBUF u_tmds_output [2:0] (
        .I(tmds_serial),
        .O(O_tmds_data_p),
        .OB(O_tmds_data_n)
    );

    TLVDS_OBUF u_tmds_clock (
        .I(clk_pixel),
        .O(O_tmds_clk_p),
        .OB(O_tmds_clk_n)
    );

endmodule