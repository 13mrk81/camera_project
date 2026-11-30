library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- ============================================================================
-- Module : test3_synthetic_frame_source
--
-- Purpose:
--   Generate a deterministic synthetic frame stream using clk24.
--
-- Pattern:
--   word[n] = 0xA5000000 XOR n
--   Each 32-bit word is serialized into four consecutive bytes, MSB first.
--
-- Operation:
--   - A rising edge on start_i starts the frame scheduler.
--   - The first frame starts immediately if capture is enabled and buffer
--     is not full.
--   - Subsequent frame attempts occur every G_FRAME_PERIOD_CYCLES.
--   - If buffer_full_i becomes active during a frame, the entire remaining
--     part of that frame is discarded.
--   - Frame position counting continues until the end of the frame.
--   - A new frame starts only if capture_enable_i = '1' and
--     buffer_full_i = '0' at the next frame boundary.
--
-- Sync outputs:
--   - hsync_o: one-cycle pulse at the beginning of each active line.
--   - vsync_o: one-cycle pulse at the beginning of each frame.
--
-- NOTE:
--   These are frame/line timing markers, not complete HDMI sync waveforms.
-- ============================================================================

entity test3_synthetic_frame_source is

    generic (
        G_FRAME_WIDTH         : positive := 640;
        G_FRAME_HEIGHT        : positive := 480;
        G_FRAME_PERIOD_CYCLES : positive := 800000
    );

    port (
        clk24             : in  std_logic;
        rst_n             : in  std_logic;

        -- Initial trigger
        start_i           : in  std_logic;

        -- Buffer and capture control
        buffer_full_i     : in  std_logic;
        capture_enable_i  : in  std_logic;

        -- Synthetic data
        synthetic_byte_o  : out std_logic_vector(7 downto 0);
        synthetic_valid_o : out std_logic;

        -- Frame and line synchronization
        hsync_o           : out std_logic;
        vsync_o           : out std_logic;

        -- Frame status
        frame_done_o      : out std_logic;
        frame_error_o     : out std_logic;

        -- Current byte position inside the frame
        byte_index_o      : out std_logic_vector(31 downto 0)
    );

end entity test3_synthetic_frame_source;


architecture rtl of test3_synthetic_frame_source is

    --------------------------------------------------------------------------
    -- Frame geometry
    --------------------------------------------------------------------------

    constant C_BYTES_PER_PIXEL : positive := 2;

    constant C_BYTES_PER_LINE : positive :=
        G_FRAME_WIDTH * C_BYTES_PER_PIXEL;

    constant C_TOTAL_BYTES : positive :=
        G_FRAME_WIDTH * G_FRAME_HEIGHT * C_BYTES_PER_PIXEL;


    --------------------------------------------------------------------------
    -- Source control
    --------------------------------------------------------------------------

    signal scheduler_enabled : std_logic := '0';
    signal source_active     : std_logic := '0';

    signal byte_index : unsigned(31 downto 0) :=
        (others => '0');

    signal frame_period_count :
        natural range 0 to G_FRAME_PERIOD_CYCLES - 1 := 0;


    --------------------------------------------------------------------------
    -- Start edge detection
    --------------------------------------------------------------------------

    signal start_d : std_logic := '0';


    --------------------------------------------------------------------------
    -- Frame status
    --------------------------------------------------------------------------

    signal frame_error_reg : std_logic := '0';


    --------------------------------------------------------------------------
    -- Registered outputs
    --------------------------------------------------------------------------

    signal synthetic_byte_reg : std_logic_vector(7 downto 0) :=
        (others => '0');

    signal synthetic_valid_reg : std_logic := '0';

    signal hsync_reg : std_logic := '0';
    signal vsync_reg : std_logic := '0';

    signal frame_done_reg : std_logic := '0';


    --------------------------------------------------------------------------
    -- Deterministic pattern generator
    --
    -- word_index = byte_index / 4
    -- word_value = 0xA5000000 XOR word_index
    --
    -- Byte order: MSB first
    --------------------------------------------------------------------------

    function pattern_byte(
        index : unsigned(31 downto 0)
    ) return std_logic_vector is

        variable word_index : unsigned(31 downto 0);
        variable word_value : std_logic_vector(31 downto 0);

    begin

        word_index := shift_right(index, 2);

        word_value :=
            x"A5000000" xor std_logic_vector(word_index);

        case index(1 downto 0) is

            when "00" =>
                return word_value(31 downto 24);

            when "01" =>
                return word_value(23 downto 16);

            when "10" =>
                return word_value(15 downto 8);

            when others =>
                return word_value(7 downto 0);

        end case;

    end function;


begin

    --------------------------------------------------------------------------
    -- Configuration checks
    --------------------------------------------------------------------------

    assert G_FRAME_PERIOD_CYCLES >= C_TOTAL_BYTES
        report "Frame period is shorter than the active frame generation time."
        severity failure;


    --------------------------------------------------------------------------
    -- Synthetic frame generator and scheduler
    --------------------------------------------------------------------------

    process(clk24, rst_n)
    begin

        if rst_n = '0' then

            scheduler_enabled <= '0';
            source_active     <= '0';

            byte_index         <= (others => '0');
            frame_period_count <= 0;

            start_d            <= '0';

            frame_error_reg    <= '0';

            synthetic_byte_reg  <= (others => '0');
            synthetic_valid_reg <= '0';

            hsync_reg      <= '0';
            vsync_reg      <= '0';
            frame_done_reg <= '0';


        elsif rising_edge(clk24) then

            --------------------------------------------------------------
            -- Default pulse values
            --------------------------------------------------------------

            synthetic_valid_reg <= '0';

            hsync_reg      <= '0';
            vsync_reg      <= '0';
            frame_done_reg <= '0';

            start_d <= start_i;


            --------------------------------------------------------------
            -- Initial trigger
            --------------------------------------------------------------

            if start_i = '1' and start_d = '0' then

                if scheduler_enabled = '0' then

                    scheduler_enabled <= '1';

                    frame_period_count <= 0;

                    ------------------------------------------------------
                    -- Start first frame immediately if resources permit.
                    ------------------------------------------------------

                    if capture_enable_i = '1' and
                       buffer_full_i = '0' then

                        source_active <= '1';

                        byte_index <= (others => '0');

                        frame_error_reg <= '0';

                        vsync_reg <= '1';

                    else

                        source_active <= '0';

                        frame_error_reg <= '1';

                    end if;

                end if;


            elsif scheduler_enabled = '1' then

                ----------------------------------------------------------
                -- Frame period scheduler
                ----------------------------------------------------------

                if frame_period_count =
                   G_FRAME_PERIOD_CYCLES - 1 then

                    frame_period_count <= 0;

                    ------------------------------------------------------
                    -- Attempt to start the next frame.
                    ------------------------------------------------------

                    if capture_enable_i = '1' and
                       buffer_full_i = '0' then

                        source_active <= '1';

                        byte_index <= (others => '0');

                        frame_error_reg <= '0';

                        vsync_reg <= '1';

                    else

                        source_active <= '0';

                    end if;

                else

                    frame_period_count <= frame_period_count + 1;

                end if;


                ----------------------------------------------------------
                -- Generate the current frame
                ----------------------------------------------------------

                if source_active = '1' then

                    ------------------------------------------------------
                    -- Horizontal synchronization marker
                    ------------------------------------------------------

                    if (to_integer(byte_index) mod C_BYTES_PER_LINE) = 0 then

                        hsync_reg <= '1';

                    end if;


                    ------------------------------------------------------
                    -- Buffer overflow / capture disable handling
                    --
                    -- Once invalid, the rest of this frame is discarded.
                    -- The frame position counter continues normally.
                    ------------------------------------------------------

                    if buffer_full_i = '1' then

                        frame_error_reg <= '1';

                    elsif frame_error_reg = '0' and
                        capture_enable_i = '1' then

                        synthetic_byte_reg  <= pattern_byte(byte_index);
                        synthetic_valid_reg <= '1';

                    end if;


                    ------------------------------------------------------
                    -- Advance frame position
                    ------------------------------------------------------

                    if byte_index =
                       to_unsigned(C_TOTAL_BYTES - 1, 32) then

                        source_active <= '0';

                        frame_done_reg <= '1';

                    else

                        byte_index <= byte_index + 1;

                    end if;

                end if;

            end if;

        end if;

    end process;


    --------------------------------------------------------------------------
    -- Output assignments
    --------------------------------------------------------------------------

    synthetic_byte_o  <= synthetic_byte_reg;
    synthetic_valid_o <= synthetic_valid_reg;

    hsync_o <= hsync_reg;
    vsync_o <= vsync_reg;

    frame_done_o  <= frame_done_reg;
    frame_error_o <= frame_error_reg;

    byte_index_o <= std_logic_vector(byte_index);

end architecture rtl;
