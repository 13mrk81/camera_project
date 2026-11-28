// GC0308 RGB565 byte stream to Gowin Video Frame Buffer input.
//
// The GC0308 DVP bus emits one byte per cam_pclk. Two bytes form one RGB565
// pixel. A small dual-clock FIFO decouples byte-pair phase from the free-running
// cam_pclk/2 pixel clock. FIFO entries carry both VSYNC transition markers and
// end-of-line markers, so frame sync and continuous DE remain aligned with
// the delayed pixel stream.
module gc0308_rgb565_to_vfb #(
    parameter integer LINE_BYTES = 1280,
    parameter integer FIFO_ADDR_BITS = 3
) (
    input              rst_n,
    input              vfb_ready,
    input              cam_pclk,
    input              cam_vsync,
    input      [7:0]   cam_byte,
    input              cam_byte_valid,
    input      [10:0]  line_byte_count,

    output             cam_pixel_clk,
    output             cam_vs_n,
    output             cam_de,
    output     [15:0]  cam_rgb565,
    output reg         byte_pair_error,
    output reg         fifo_overflow,
    output reg         fifo_underflow
);
    localparam integer PTR_BITS = FIFO_ADDR_BITS + 1;
    localparam integer FIFO_DEPTH = (1 << FIFO_ADDR_BITS);

    // FIFO word: {is_control, control_vs_level, end_of_line, RGB565[15:0]}.
    reg [18:0] fifo_mem [0:FIFO_DEPTH-1];

    reg [PTR_BITS-1:0] wr_bin;
    reg [PTR_BITS-1:0] wr_gray;
    reg [PTR_BITS-1:0] rd_bin;
    reg [PTR_BITS-1:0] rd_gray;

    reg [PTR_BITS-1:0] rd_gray_sync1;
    reg [PTR_BITS-1:0] rd_gray_sync2;
    reg [PTR_BITS-1:0] wr_gray_sync1;
    reg [PTR_BITS-1:0] wr_gray_sync2;

    reg [7:0] first_byte;
    reg       byte_phase;
    reg       cam_vsync_prev;

    reg       vfb_ready_meta;
    reg       vfb_ready_sync;
    reg       line_active;
    reg       cam_vs_n_reg;

    wire [PTR_BITS-1:0] wr_bin_next = wr_bin + 1'b1;
    wire [PTR_BITS-1:0] wr_gray_next = (wr_bin_next >> 1) ^ wr_bin_next;
    wire [PTR_BITS-1:0] rd_bin_next = rd_bin + 1'b1;
    wire [PTR_BITS-1:0] rd_gray_next = (rd_bin_next >> 1) ^ rd_bin_next;

    wire fifo_full = (wr_gray ==
        {~rd_gray_sync2[PTR_BITS-1:PTR_BITS-2],
          rd_gray_sync2[PTR_BITS-3:0]});
    wire fifo_empty = (rd_gray == wr_gray_sync2);
    wire [18:0] fifo_head = fifo_mem[rd_bin[FIFO_ADDR_BITS-1:0]];

    CLKDIV u_cam_pixel_clk_div (
        .RESETN (rst_n),
        .HCLKIN (cam_pclk),
        .CLKOUT (cam_pixel_clk),
        .CALIB  (1'b1)
    );
    defparam u_cam_pixel_clk_div.DIV_MODE = "2";

    assign cam_vs_n = cam_vs_n_reg;
    assign cam_rgb565 = fifo_head[15:0];
    assign cam_de = line_active && !fifo_empty && !fifo_head[18];

    // Write side. Camera data/valid are registered on PCLK rising edges, so
    // pair the bytes on the falling edge. VSYNC transitions are inserted into
    // the same FIFO as control words, preserving their phase relative to data.
    always @(negedge cam_pclk or negedge rst_n) begin
        if (!rst_n) begin
            wr_bin          <= {PTR_BITS{1'b0}};
            wr_gray         <= {PTR_BITS{1'b0}};
            rd_gray_sync1   <= {PTR_BITS{1'b0}};
            rd_gray_sync2   <= {PTR_BITS{1'b0}};
            first_byte      <= 8'h00;
            byte_phase      <= 1'b0;
            cam_vsync_prev  <= 1'b0;
            byte_pair_error <= 1'b0;
            fifo_overflow   <= 1'b0;
        end else begin
            rd_gray_sync1 <= rd_gray;
            rd_gray_sync2 <= rd_gray_sync1;

            if (cam_vsync != cam_vsync_prev) begin
                cam_vsync_prev <= cam_vsync;
                byte_phase <= 1'b0;
                if (byte_phase || cam_byte_valid)
                    byte_pair_error <= 1'b1;

                if (!fifo_full) begin
                    fifo_mem[wr_bin[FIFO_ADDR_BITS-1:0]] <=
                        {1'b1, cam_vsync, 1'b0, 16'h0000};
                    wr_bin  <= wr_bin_next;
                    wr_gray <= wr_gray_next;
                end else begin
                    fifo_overflow <= 1'b1;
                end
            end else if (cam_byte_valid) begin
                if (!byte_phase) begin
                    first_byte <= cam_byte;
                    byte_phase <= 1'b1;
                end else begin
                    byte_phase <= 1'b0;
                    if (!fifo_full) begin
                        fifo_mem[wr_bin[FIFO_ADDR_BITS-1:0]] <=
                            {1'b0, 1'b0, line_byte_count == LINE_BYTES,
                             first_byte, cam_byte};
                        wr_bin  <= wr_bin_next;
                        wr_gray <= wr_gray_next;
                    end else begin
                        fifo_overflow <= 1'b1;
                    end
                end
            end else begin
                if (byte_phase)
                    byte_pair_error <= 1'b1;
                byte_phase <= 1'b0;
            end
        end
    end

    // Read side. Control markers update VS_N in the same buffered sequence as
    // the pixels. Pixel words are FWFT: VFB samples the current head before the
    // pointer advances on the same pixel-clock edge.
    always @(posedge cam_pixel_clk or negedge rst_n) begin
        if (!rst_n) begin
            wr_gray_sync1 <= {PTR_BITS{1'b0}};
            wr_gray_sync2 <= {PTR_BITS{1'b0}};
            rd_bin        <= {PTR_BITS{1'b0}};
            rd_gray       <= {PTR_BITS{1'b0}};
            vfb_ready_meta <= 1'b0;
            vfb_ready_sync <= 1'b0;
            line_active   <= 1'b0;
            cam_vs_n_reg  <= 1'b0;
            fifo_underflow <= 1'b0;
        end else begin
            wr_gray_sync1 <= wr_gray;
            wr_gray_sync2 <= wr_gray_sync1;
            vfb_ready_meta <= vfb_ready;
            vfb_ready_sync <= vfb_ready_meta;

            if (!vfb_ready_sync) begin
                line_active <= 1'b0;
            end else if (!fifo_empty) begin
                if (fifo_head[18]) begin
                    cam_vs_n_reg <= fifo_head[17];
                    rd_bin  <= rd_bin_next;
                    rd_gray <= rd_gray_next;
                end else if (!line_active) begin
                    line_active <= 1'b1;
                end else begin
                    rd_bin  <= rd_bin_next;
                    rd_gray <= rd_gray_next;
                    if (fifo_head[16])
                        line_active <= 1'b0;
                end
            end else if (line_active) begin
                fifo_underflow <= 1'b1;
                line_active <= 1'b0;
            end
        end
    end
endmodule
