-- SVO - Simple Video Out FPGA Core
-- VHDL translation of the reference Verilog module by Clifford Wolf.
-- Original permissive license and copyright notice are retained below.
--
-- Timing defaults correspond to SVO_MODE="640x480" in svo_defines.vh.
-- For another SVO_MODE, set the active dimensions and porch/sync generics
-- to the corresponding values from svo_defines.vh.
--
-- The source SVO_FRAMERATE parameter does not participate in svo_enc logic;
-- frame rate is determined by the external pixel clock and timing totals.

-- Copyright (C) 2014 Clifford Wolf <clifford@clifford.at>
-- 
-- Permission to use, copy, modify, and/or distribute this software for any
-- purpose with or without fee is hereby granted, provided that the above
-- copyright notice and this permission notice appear in all copies.
--
-- THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
-- WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
-- MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
-- ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
-- WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
-- ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
-- OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity svo_enc is
    generic (
        G_BITS_PER_PIXEL  : positive := 24;
        G_XY_BITS         : positive := 14;
        G_HOR_PIXELS      : positive := 640;
        G_VER_PIXELS      : positive := 480;
        G_HOR_FRONT_PORCH : natural  := 24;
        G_HOR_SYNC        : positive := 56;
        G_HOR_BACK_PORCH  : natural  := 80;
        G_VER_FRONT_PORCH : natural  := 3;
        G_VER_SYNC        : positive := 4;
        G_VER_BACK_PORCH  : natural  := 13
    );
    port (
        clk             : in  std_logic;
        resetn          : in  std_logic;

        -- Input AXI stream; tuser(0) marks start of frame.
        in_axis_tvalid  : in  std_logic;
        in_axis_tready  : out std_logic;
        in_axis_tdata   : in  std_logic_vector(G_BITS_PER_PIXEL - 1 downto 0);
        in_axis_tuser   : in  std_logic_vector(0 downto 0);

        -- Output AXI stream:
        -- tuser(0)=start of frame, tuser(1)=hsync,
        -- tuser(2)=vsync, tuser(3)=blank.
        out_axis_tvalid : out std_logic;
        out_axis_tready : in  std_logic;
        out_axis_tdata  : out std_logic_vector(G_BITS_PER_PIXEL - 1 downto 0);
        out_axis_tuser  : out std_logic_vector(3 downto 0)
    );
end entity;

architecture rtl of svo_enc is
    constant C_HOR_TOTAL : positive :=
        G_HOR_FRONT_PORCH + G_HOR_SYNC + G_HOR_BACK_PORCH + G_HOR_PIXELS;
    constant C_VER_TOTAL : positive :=
        G_VER_FRONT_PORCH + G_VER_SYNC + G_VER_BACK_PORCH + G_VER_PIXELS;

    subtype ptr2_t is unsigned(1 downto 0);
    subtype ptr3_t is unsigned(2 downto 0);

    type ctrl_fifo_t is array (0 to 3) of std_logic_vector(3 downto 0);
    type pixel_fifo_t is array (0 to 7) of
        std_logic_vector(G_BITS_PER_PIXEL downto 0);
    type out_fifo_t is array (0 to 3) of
        std_logic_vector(G_BITS_PER_PIXEL + 3 downto 0);

    signal ctrl_fifo : ctrl_fifo_t;
    signal pixel_fifo : pixel_fifo_t;
    signal out_fifo : out_fifo_t;

    signal hcursor : unsigned(G_XY_BITS - 1 downto 0)
    signal vcursor : unsigned(G_XY_BITS - 1 downto 0) := (others => '0');

    signal ctrl_fifo_wraddr, ctrl_fifo_rdaddr : ptr2_t := (others => '0');
    signal pixel_fifo_wraddr, pixel_fifo_rdaddr : ptr3_t := (others => '0');
    signal out_fifo_wraddr, out_fifo_rdaddr : ptr2_t := (others => '0');

    signal ctrl_fifo_fill : ptr2_t;
    signal pixel_fifo_fill : ptr3_t;
    signal out_fifo_fill : ptr2_t;

    signal in_axis_tready_reg : std_logic
    signal out_axis_tvalid_reg : std_logic := '0';
    signal out_axis_tdata_reg : std_logic_vector(G_BITS_PER_PIXEL - 1 downto 0) :=
        (others => '0');
    signal out_axis_tuser_reg : std_logic_vector(3 downto 0) := (others => '0');

    signal wait_for_fifos : ptr2_t := (others => '0');

begin
    assert C_HOR_TOTAL <= 2 ** G_XY_BITS
        report "svo_enc: G_XY_BITS is too small for horizontal timing total"
        severity failure;
    assert C_VER_TOTAL <= 2 ** G_XY_BITS
        report "svo_enc: G_XY_BITS is too small for vertical timing total"
        severity failure;

    ctrl_fifo_fill  <= ctrl_fifo_wraddr - ctrl_fifo_rdaddr;
    pixel_fifo_fill <= pixel_fifo_wraddr - pixel_fifo_rdaddr;
    out_fifo_fill   <= out_fifo_wraddr - out_fifo_rdaddr;

    in_axis_tready  <= in_axis_tready_reg;
    out_axis_tvalid <= out_axis_tvalid_reg;
    out_axis_tdata  <= out_axis_tdata_reg;
    out_axis_tuser  <= out_axis_tuser_reg;

    -- Generate one control token for every pixel-clock position.
    -- The pointer arithmetic intentionally wraps modulo the FIFO depth,
    -- matching the original Verilog implementation.
    process(clk)
        variable h_next : unsigned(G_XY_BITS - 1 downto 0);
        variable v_next : unsigned(G_XY_BITS - 1 downto 0);
        variable blank_v : std_logic;
        variable hsync_v : std_logic;
        variable vsync_v : std_logic;
        variable sof_v : std_logic;
    begin
        if rising_edge(clk) then
            if resetn = '0' then
                ctrl_fifo_wraddr <= (others => '0');
                hcursor <= (others => '0');
                vcursor <= (others => '0');
            elsif ctrl_fifo_wraddr + to_unsigned(1, 2) /= ctrl_fifo_rdaddr then
                blank_v := '0';
                hsync_v := '0';
                vsync_v := '0';

                if hcursor < to_unsigned(G_HOR_FRONT_PORCH, G_XY_BITS) then
                    blank_v := '1';
                elsif hcursor < to_unsigned(G_HOR_FRONT_PORCH + G_HOR_SYNC, G_XY_BITS) then
                    blank_v := '1';
                    hsync_v := '1';
                elsif hcursor < to_unsigned(G_HOR_FRONT_PORCH + G_HOR_SYNC + G_HOR_BACK_PORCH, G_XY_BITS) then
                    blank_v := '1';
                end if;

                if vcursor < to_unsigned(G_VER_FRONT_PORCH, G_XY_BITS) then
                    blank_v := '1';
                elsif vcursor < to_unsigned(G_VER_FRONT_PORCH + G_VER_SYNC, G_XY_BITS) then
                    blank_v := '1';
                    vsync_v := '1';
                elsif vcursor < to_unsigned(G_VER_FRONT_PORCH + G_VER_SYNC + G_VER_BACK_PORCH, G_XY_BITS) then
                    blank_v := '1';
                end if;

                sof_v := '0';
                if hcursor = to_unsigned(0, G_XY_BITS) and
                   vcursor = to_unsigned(0, G_XY_BITS) then
                    sof_v := '1';
                end if;

                ctrl_fifo(to_integer(ctrl_fifo_wraddr)) <=
                    blank_v & vsync_v & hsync_v & sof_v;

                h_next := hcursor;
                v_next := vcursor;
                if hcursor = to_unsigned(C_HOR_TOTAL - 1, G_XY_BITS) then
                    h_next := (others => '0');
                    if vcursor = to_unsigned(C_VER_TOTAL - 1, G_XY_BITS) then
                        v_next := (others => '0');
                    else
                        v_next := vcursor + 1;
                    end if;
                else
                    h_next := hcursor + 1;
                end if;
                hcursor <= h_next;
                vcursor <= v_next;
                ctrl_fifo_wraddr <= ctrl_fifo_wraddr + 1;
            end if;
        end if;
    end process;

    -- Buffer incoming pixels and apply the original two-slot backpressure
    -- margin. The frame-start marker is stored alongside each pixel.
    process(clk)
    begin
        if rising_edge(clk) then
            if resetn = '0' then
                pixel_fifo_wraddr <= (others => '0');
                in_axis_tready_reg <= '0';
            else
                if in_axis_tvalid = '1' and in_axis_tready_reg = '1' then
                    pixel_fifo(to_integer(pixel_fifo_wraddr)) <=
                        in_axis_tuser(0) & in_axis_tdata;
                    pixel_fifo_wraddr <= pixel_fifo_wraddr + 1;
                end if;

                if (pixel_fifo_wraddr + to_unsigned(2, 3) /= pixel_fifo_rdaddr) and
                   (pixel_fifo_wraddr + to_unsigned(1, 3) /= pixel_fifo_rdaddr) then
                    in_axis_tready_reg <= '1';
                else
                    in_axis_tready_reg <= '0';
                end if;
            end if;
        end if;
    end process;

    -- Match pixel data to timing tokens. Drop input pixels until a frame
    -- start is aligned; blanking tokens consume no input pixel.
    process(clk)
        variable ctrl_v : std_logic_vector(3 downto 0);
        variable pixel_v : std_logic_vector(G_BITS_PER_PIXEL downto 0);
    begin
        if rising_edge(clk) then
            if resetn = '0' then
                ctrl_fifo_rdaddr <= (others => '0');
                pixel_fifo_rdaddr <= (others => '0');
                out_fifo_wraddr <= (others => '0');
            elsif ctrl_fifo_rdaddr /= ctrl_fifo_wraddr and
                  pixel_fifo_rdaddr /= pixel_fifo_wraddr and
                  out_fifo_wraddr + to_unsigned(1, 2) /= out_fifo_rdaddr then

                ctrl_v := ctrl_fifo(to_integer(ctrl_fifo_rdaddr));
                pixel_v := pixel_fifo(to_integer(pixel_fifo_rdaddr));

                if ctrl_v(0) = '1' and pixel_v(G_BITS_PER_PIXEL) = '0' then
                    -- Drop pixels until the incoming start-of-frame marker.
                    pixel_fifo_rdaddr <= pixel_fifo_rdaddr + 1;
                elsif ctrl_v(3) = '1' then
                    out_fifo(to_integer(out_fifo_wraddr)) <=
                        ctrl_v & std_logic_vector(to_unsigned(0, G_BITS_PER_PIXEL));
                    out_fifo_wraddr <= out_fifo_wraddr + 1;
                    ctrl_fifo_rdaddr <= ctrl_fifo_rdaddr + 1;
                else
                    out_fifo(to_integer(out_fifo_wraddr)) <=
                        ctrl_v & pixel_v(G_BITS_PER_PIXEL - 1 downto 0);
                    out_fifo_wraddr <= out_fifo_wraddr + 1;
                    ctrl_fifo_rdaddr <= ctrl_fifo_rdaddr + 1;
                    pixel_fifo_rdaddr <= pixel_fifo_rdaddr + 1;
                end if;
            end if;
        end if;
    end process;

    -- Drain the output FIFO only after the same prefill threshold used by
    -- the Verilog source. AXI output data is held when the sink is stalled.
    process(clk)
        variable next_rdaddr : ptr2_t;
    begin
        if rising_edge(clk) then
            if resetn = '0' then
                wait_for_fifos <= (others => '0');
                out_fifo_rdaddr <= (others => '0');
                out_axis_tvalid_reg <= '0';
                out_axis_tdata_reg <= (others => '0');
                out_axis_tuser_reg <= (others => '0');
            elsif wait_for_fifos < to_unsigned(3, 2) or out_fifo_fill = to_unsigned(0, 2) then
                if ctrl_fifo_fill < to_unsigned(3, 2) or
                   pixel_fifo_fill < to_unsigned(6, 3) or
                   out_fifo_fill < to_unsigned(3, 2) then
                    wait_for_fifos <= (others => '0');
                else
                    wait_for_fifos <= wait_for_fifos + 1;
                end if;
            else
                next_rdaddr := out_fifo_rdaddr;
                if out_axis_tvalid_reg = '1' and out_axis_tready = '1' then
                    next_rdaddr := next_rdaddr + 1;
                end if;

                if next_rdaddr /= out_fifo_wraddr then
                    out_axis_tvalid_reg <= '1';
                else
                    out_axis_tvalid_reg <= '0';
                end if;

                out_axis_tuser_reg <=
                    out_fifo(to_integer(next_rdaddr))(G_BITS_PER_PIXEL + 3 downto G_BITS_PER_PIXEL);
                out_axis_tdata_reg <=
                    out_fifo(to_integer(next_rdaddr))(G_BITS_PER_PIXEL - 1 downto 0);
                out_fifo_rdaddr <= next_rdaddr;
            end if;
        end if;
    end process;

end architecture;
