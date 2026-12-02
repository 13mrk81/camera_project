// Tang Nano 4K DVI-compatible video on the HDMI connector.
// The Sipeed pinout uses Blue, Green, Red on data lanes 0, 1, 2.
module hdmi_phy (
    input wire pixel_clk,
    input wire serial_clk,
    input wire reset,
    input wire [9:0] blue,
    input wire [9:0] green,
    input wire [9:0] red,
    output wire tmds_clk_p, tmds_clk_n,
    output wire [2:0] tmds_data_p, tmds_data_n
);
    wire [2:0] serial_data;
    wire [29:0] symbols = {red, green, blue};

    genvar lane;
    generate for (lane = 0; lane < 3; lane = lane + 1) begin : data_lane
        OSER10 serializer (
            .Q(serial_data[lane]),
            .D0(symbols[10*lane]), .D1(symbols[10*lane+1]),
            .D2(symbols[10*lane+2]), .D3(symbols[10*lane+3]),
            .D4(symbols[10*lane+4]), .D5(symbols[10*lane+5]),
            .D6(symbols[10*lane+6]), .D7(symbols[10*lane+7]),
            .D8(symbols[10*lane+8]), .D9(symbols[10*lane+9]),
            .PCLK(pixel_clk), .FCLK(serial_clk), .RESET(reset)
        );
        TLVDS_OBUF data_buffer (
            .I(serial_data[lane]), .O(tmds_data_p[lane]), .OB(tmds_data_n[lane])
        );
    end endgenerate

    TLVDS_OBUF clock_buffer (.I(pixel_clk), .O(tmds_clk_p), .OB(tmds_clk_n));
endmodule
