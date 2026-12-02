library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_dvp_capture_faults is
    generic (G_REQUIRE_COMPLETE : boolean := false);
end entity;

architecture test of tb_dvp_capture_faults is
    signal running : boolean := true;
    signal clk, rst_n, vsync, href, forced_full : std_logic := '0';
    signal enable : std_logic := '1';
    signal data : std_logic_vector(7 downto 0) := (others => '0');
    signal fifo_write, fifo_full, fifo_empty, fifo_valid, fifo_read : std_logic;
    signal write_word, read_word : std_logic_vector(31 downto 0);
    signal cap_start, cap_end, cap_bad, cap_skipped, overflow, malformed : std_logic;
    signal request, done, truncated, rejected, full : std_logic;
    signal address_out : std_logic_vector(21 downto 0);
    signal burst : std_logic_vector(255 downto 0);
    signal writes, drops : natural := 0;
    constant C_BASE : std_logic_vector(21 downto 0) := (others => '0');
begin
    clk <= not clk after 5 ns when running else '0';
    full <= fifo_full or forced_full;
    u_dvp : entity work.gc0308_dvp_capture
        generic map (G_WIDTH => 16, G_HEIGHT => 2)
        port map (
            clk, rst_n, enable, vsync, href, data, full, fifo_write, write_word,
            cap_start, cap_end, cap_bad, cap_skipped, overflow, malformed
        );
    u_fifo : entity work.async_fifo_32
        generic map (G_ADDR_BITS => 5)
        port map (
            rst_n, rst_n, clk, fifo_write, write_word, fifo_full, open,
            clk, fifo_read, read_word, fifo_valid, fifo_empty, open
        );
    u_writer : entity work.hyperram_frame_writer
        generic map (G_FRAME_WORDS => 16, G_REQUIRE_COMPLETE => G_REQUIRE_COMPLETE)
        port map (
            clk, rst_n, cap_start, C_BASE, cap_end, cap_bad, fifo_empty, read_word, fifo_valid,
            fifo_read, request, '1', address_out, burst, '0', done, truncated, rejected
        );

    process(clk)
        variable expected : std_logic_vector(31 downto 0);
        variable word_index : natural;
    begin
        if rising_edge(clk) and rst_n = '1' then
            if cap_skipped = '1' then
                drops <= drops + 1;
            end if;
            if request = '1' then
                assert to_integer(unsigned(address_out)) = (writes mod 2) * 16
                    report "Incorrect burst stride after clipping" severity failure;
                for beat in 0 to 7 loop
                    word_index := (writes mod 2) * 8 + beat;
                    expected := (others => '0');
                    if G_REQUIRE_COMPLETE or writes >= 2 or word_index < 2 then
                        for byte_index in 0 to 3 loop
                            expected(31 - byte_index * 8 downto 24 - byte_index * 8) :=
                                std_logic_vector(to_unsigned(word_index * 4 + byte_index, 8));
                        end loop;
                    end if;
                    assert burst(32 * beat + 31 downto 32 * beat) = expected
                        report "Frame retained data after clipping or padded a good word" severity failure;
                end loop;
                writes <= writes + 1;
            end if;
        end if;
    end process;

    process
        procedure frame(clip : boolean) is
        begin
            wait until falling_edge(clk);
            vsync <= '1';
            for line_number in 0 to 1 loop
                wait until falling_edge(clk);
                for byte_index in 0 to 31 loop
                    href <= '1';
                    data <= std_logic_vector(to_unsigned(line_number * 32 + byte_index, 8));
                    if clip and line_number = 0 and byte_index = 11 then
                        forced_full <= '1';
                    else
                        forced_full <= '0';
                    end if;
                    wait until falling_edge(clk);
                end loop;
                href <= '0';
            end loop;
            wait until falling_edge(clk);
            vsync <= '0';
        end procedure;
    begin
        wait for 25 ns;
        rst_n <= '1';
        wait until rising_edge(clk);
        frame(true);
        wait until done = '1';
        assert overflow = '1' and malformed = '0' severity failure;
        if G_REQUIRE_COMPLETE then
            assert rejected = '1' and truncated = '0' and writes = 0
                report "Incomplete camera image reached the writer" severity failure;
        else
            assert rejected = '0' and truncated = '1' and writes = 2
                report "Overflow/padding status mismatch" severity failure;
        end if;

        enable <= '0';
        frame(false);
        wait until falling_edge(clk);
        assert drops = 1 report "Unreserved frame was not skipped" severity failure;

        enable <= '1';
        frame(false);
        wait until done = '1';
        if G_REQUIRE_COMPLETE then
            assert writes = 2 and rejected = '0' and malformed = '0'
                report "Complete frame did not recover after rejection" severity failure;
            report "PASS: incomplete camera frame rejected, next complete frame accepted";
        else
            assert writes = 4 and truncated = '0' and malformed = '0'
                report "Good next frame did not recover" severity failure;
            report "PASS: overflow clips once, the prefix is preserved, tail is black, next frame recovers";
        end if;
        running <= false;
        wait;
    end process;

    process
    begin
        wait for 10 us;
        assert not running report "Timeout exercising DVP recovery" severity failure;
        wait;
    end process;
end architecture;
