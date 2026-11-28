module video_top (
    input             I_clk,
    input             I_rst_n,
    output            O_led,

    inout             cam_sda,
    inout             cam_scl,
    input             cam_vsync,
    input             cam_hsync,
    input             cam_pclk,
    input      [7:0]  cam_pix_data,
    output            XCLK,

    output     [0:0]  O_hpram_ck,
    output     [0:0]  O_hpram_ck_n,
    output     [0:0]  O_hpram_cs_n,
    output     [0:0]  O_hpram_reset_n,
    inout      [7:0]  IO_hpram_dq,
    inout      [0:0]  IO_hpram_rwds,

    output            O_tmds_clk_p,
    output            O_tmds_clk_n,
    output     [2:0]  O_tmds_data_p,
    output     [2:0]  O_tmds_data_n
);
    // Clock generation and reset.
    wire memory_clk;
    wire mem_pll_lock;
    wire serial_clk;
    wire cam_xclk;
    wire tmds_pll_lock;
    wire sys_resetn;
    wire hdmi_rst_n;
    wire vfb_rst_n;
    wire init_calib;
    wire pix_clk;

    Reset_Sync u_reset_sync (
        .resetn    (sys_resetn),
        .ext_reset (I_rst_n & mem_pll_lock & tmds_pll_lock),
        .clk       (I_clk)
    );

    GW_PLLVR u_memory_pll (
        .clkout (memory_clk),
        .lock   (mem_pll_lock),
        .clkin  (I_clk)
    );

    GC0308_TMDS_PLLVR u_tmds_camera_pll (
        .clkout  (serial_clk),
        .clkoutd (cam_xclk),
        .lock    (tmds_pll_lock),
        .clkin   (I_clk)
    );

    assign hdmi_rst_n = sys_resetn & tmds_pll_lock;
    assign vfb_rst_n  = sys_resetn & init_calib;

    // GC0308 configuration and continuous DVP capture.
    wire [7:0]  cam_byte;
    wire        cam_byte_valid;
    wire        cam_frame_done;
    wire        cam_frame_error;
    wire        cam_config_done;
    wire        cam_config_pass;
    wire [9:0]  cam_line_count;
    wire [10:0] cam_line_byte_count;
    wire        cam_xclk_out;

    gc0308_camera_stream u_gc0308_camera (
        .clk24              (cam_xclk),
        .clkcam             (cam_xclk_out),
        .rst_n              (sys_resetn),
        .rst_trigger        (init_calib),
        .cam_sda            (cam_sda),
        .cam_scl            (cam_scl),
        .cam_pclk           (cam_pclk),
        .cam_vsync          (cam_vsync),
        .cam_hsync          (cam_hsync),
        .cam_pix_data       (cam_pix_data),
        .frame_byte_o       (cam_byte),
        .frame_byte_valid_o (cam_byte_valid),
        .frame_done_o       (cam_frame_done),
        .frame_error_o      (cam_frame_error),
        .config_done_o      (cam_config_done),
        .config_pass_o      (cam_config_pass),
        .line_count_o       (cam_line_count),
        .line_byte_count_o  (cam_line_byte_count)
    );

    assign XCLK = cam_xclk_out;

    wire        cam_pixel_clk;
    wire        cam_vs_n;
    wire        cam_de;
    wire [15:0] cam_rgb565;
    wire        byte_pair_error;
    wire        pixel_fifo_overflow;
    wire        pixel_fifo_underflow;

    gc0308_rgb565_to_vfb #(
        .LINE_BYTES     (1280),
        .FIFO_ADDR_BITS (3)
    ) u_gc0308_pixel_adapter (
        .rst_n           (sys_resetn),
        .vfb_ready       (vfb_rst_n),
        .cam_pclk        (cam_pclk),
        .cam_vsync       (cam_vsync),
        .cam_byte        (cam_byte),
        .cam_byte_valid  (cam_byte_valid),
        .line_byte_count (cam_line_byte_count),
        .cam_pixel_clk   (cam_pixel_clk),
        .cam_vs_n        (cam_vs_n),
        .cam_de          (cam_de),
        .cam_rgb565      (cam_rgb565),
        .byte_pair_error (byte_pair_error),
        .fifo_overflow   (pixel_fifo_overflow),
        .fifo_underflow  (pixel_fifo_underflow)
    );

    // Sipeed Video Frame Buffer and its matching burst-128 HyperRAM controller.
    wire        dma_clk;
    wire        cmd;
    wire        cmd_en;
    wire [21:0] addr;
    wire [31:0] wr_data;
    wire [3:0]  data_mask;
    wire        rd_data_valid;
    wire [31:0] rd_data;

    wire        vin_fifo_full;
    wire        vout_fifo_empty;
    wire        syn_off0_re;
    wire        syn_off0_vs;
    wire        syn_off0_hs;
    wire        out_de;
    wire        off0_syn_de;
    wire [15:0] off0_syn_data;

    Video_Frame_Buffer_Top u_video_frame_buffer (
        .I_rst_n             (vfb_rst_n),
        .I_dma_clk           (dma_clk),
        .I_wr_halt           (1'b0),
        .I_rd_halt           (1'b0),

        .I_vin0_clk          (cam_pixel_clk),
        .I_vin0_vs_n         (cam_vs_n),
        .I_vin0_de           (cam_de),
        .I_vin0_data         (cam_rgb565),
        .O_vin0_fifo_full    (vin_fifo_full),

        .I_vout0_clk         (pix_clk),
        .I_vout0_vs_n        (~syn_off0_vs),
        .I_vout0_de          (syn_off0_re),
        .O_vout0_den         (off0_syn_de),
        .O_vout0_data        (off0_syn_data),
        .O_vout0_fifo_empty  (vout_fifo_empty),

        .O_cmd               (cmd),
        .O_cmd_en            (cmd_en),
        .O_addr              (addr),
        .O_wr_data           (wr_data),
        .O_data_mask         (data_mask),
        .I_rd_data_valid     (rd_data_valid),
        .I_rd_data           (rd_data),
        .I_init_calib        (init_calib)
    );

    HyperRAM_Memory_Interface_Top u_hyperram (
        .clk             (I_clk),
        .memory_clk      (memory_clk),
        .pll_lock        (mem_pll_lock),
        .rst_n           (sys_resetn),
        .O_hpram_ck      (O_hpram_ck),
        .O_hpram_ck_n    (O_hpram_ck_n),
        .IO_hpram_rwds   (IO_hpram_rwds),
        .IO_hpram_dq     (IO_hpram_dq),
        .O_hpram_reset_n (O_hpram_reset_n),
        .O_hpram_cs_n    (O_hpram_cs_n),
        .wr_data         (wr_data),
        .rd_data         (rd_data),
        .rd_data_valid   (rd_data_valid),
        .addr            (addr),
        .cmd             (cmd),
        .cmd_en          (cmd_en),
        .clk_out         (dma_clk),
        .data_mask       (data_mask),
        .init_calib      (init_calib)
    );

    // 720p60 raster with a 640x480 read window.
    wire rgb_vs;
    wire rgb_hs;
    wire rgb_de;
    wire [23:0] rgb_data;

    syn_gen u_video_timing (
        .I_pxl_clk  (pix_clk),
        .I_rst_n    (hdmi_rst_n),
        .I_h_total  (16'd1650),
        .I_h_sync   (16'd40),
        .I_h_bporch (16'd220),
        .I_h_res    (16'd1280),
        .I_v_total  (16'd750),
        .I_v_sync   (16'd5),
        .I_v_bporch (16'd20),
        .I_v_res    (16'd720),
        .I_rd_hres  (16'd640),
        .I_rd_vres  (16'd480),
        .I_hs_pol   (1'b1),
        .I_vs_pol   (1'b1),
        .O_rden     (syn_off0_re),
        .O_de       (out_de),
        .O_hs       (syn_off0_hs),
        .O_vs       (syn_off0_vs)
    );

    reg frame_seen;
    reg vin_full_seen;
    reg vout_underflow_seen;
    reg frame_seen_meta_pix;
    reg frame_seen_sync_pix;

    always @(posedge cam_pclk or negedge sys_resetn) begin
        if (!sys_resetn)
            frame_seen <= 1'b0;
        else if (cam_frame_done)
            frame_seen <= 1'b1;
    end

    always @(posedge cam_pixel_clk or negedge sys_resetn) begin
        if (!sys_resetn)
            vin_full_seen <= 1'b0;
        else if (vin_fifo_full)
            vin_full_seen <= 1'b1;
    end

    always @(posedge pix_clk or negedge hdmi_rst_n) begin
        if (!hdmi_rst_n) begin
            frame_seen_meta_pix <= 1'b0;
            frame_seen_sync_pix <= 1'b0;
            vout_underflow_seen <= 1'b0;
        end else begin
            frame_seen_meta_pix <= frame_seen;
            frame_seen_sync_pix <= frame_seen_meta_pix;
            if (frame_seen_sync_pix && syn_off0_re && vout_fifo_empty)
                vout_underflow_seen <= 1'b1;
        end
    end

    assign rgb_data = (off0_syn_de && !vout_fifo_empty) ?
        {off0_syn_data[15:11], 3'b000,
         off0_syn_data[10:5],  2'b00,
         off0_syn_data[4:0],   3'b000} : 24'h000000;

    // Align sync/DE with the two-cycle Video Frame Buffer output path.
    reg [1:0] hs_delay;
    reg [1:0] vs_delay;
    reg [1:0] de_delay;

    always @(posedge pix_clk or negedge hdmi_rst_n) begin
        if (!hdmi_rst_n) begin
            hs_delay <= 2'b11;
            vs_delay <= 2'b11;
            de_delay <= 2'b00;
        end else begin
            hs_delay <= {hs_delay[0], syn_off0_hs};
            vs_delay <= {vs_delay[0], syn_off0_vs};
            de_delay <= {de_delay[0], out_de};
        end
    end

    assign rgb_hs = hs_delay[1];
    assign rgb_vs = vs_delay[1];
    assign rgb_de = de_delay[1];

    // HDMI/DVI TMDS clocks and serializer.
    CLKDIV u_hdmi_pixel_clk_div (
        .RESETN (hdmi_rst_n),
        .HCLKIN (serial_clk),
        .CLKOUT (pix_clk),
        .CALIB  (1'b1)
    );
    defparam u_hdmi_pixel_clk_div.DIV_MODE = "5";

    DVI_TX_Top u_dvi_tx (
        .I_rst_n       (hdmi_rst_n),
        .I_serial_clk  (serial_clk),
        .I_rgb_clk     (pix_clk),
        .I_rgb_vs      (rgb_vs),
        .I_rgb_hs      (rgb_hs),
        .I_rgb_de      (rgb_de),
        .I_rgb_r       (rgb_data[23:16]),
        .I_rgb_g       (rgb_data[15:8]),
        .I_rgb_b       (rgb_data[7:0]),
        .O_tmds_clk_p  (O_tmds_clk_p),
        .O_tmds_clk_n  (O_tmds_clk_n),
        .O_tmds_data_p (O_tmds_data_p),
        .O_tmds_data_n (O_tmds_data_n)
    );

    // Tang Nano 4K status LED is active-low: low means healthy/ready.
    assign O_led = ~(init_calib & cam_config_done & cam_config_pass &
                     frame_seen & ~cam_frame_error & ~byte_pair_error &
                     ~pixel_fifo_overflow & ~pixel_fifo_underflow &
                     ~vin_full_seen & ~vout_underflow_seen);

endmodule

module Reset_Sync (
    input  clk,
    input  ext_reset,
    output resetn
);
    reg [3:0] reset_cnt = 4'b0000;

    always @(posedge clk or negedge ext_reset) begin
        if (!ext_reset)
            reset_cnt <= 4'b0000;
        else
            reset_cnt <= reset_cnt + !resetn;
    end

    assign resetn = &reset_cnt;
endmodule
