library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_gc0308_config is
    generic (
        G_ROW_SCALE : positive := 1;
        G_BAD_ID : boolean := false;
        G_INJECT_ERRORS : boolean := false;
        G_NO_SYNC : boolean := false;
        G_FULL_REFERENCE : boolean := false;
        G_BAD_CADENCE : boolean := false;
        G_DIRECT : boolean := false
    );
end entity;

architecture test of tb_gc0308_config is
    -- Scale the reference for a faster bus/timing test while preserving 30 Hz.
    function reference_scale return positive is
    begin
        if G_FULL_REFERENCE then return 1; else return 10; end if;
    end function;

    constant C_REF_SCALE : positive := reference_scale;
    constant C_REF_HZ : positive := 24_000_000 / C_REF_SCALE;
    constant C_REF_PERIOD : time := (41666 ps * C_REF_SCALE);
    subtype byte_t is std_logic_vector(7 downto 0);
    type registers_t is array (0 to 255) of byte_t;
    signal p0 : registers_t := (others => x"00");
    signal clk, rst_n, vsync, href, ready, fault : std_logic := '0';
    signal fault_code : std_logic_vector(2 downto 0);
    signal frame_ticks : unsigned(22 downto 0);
    signal scl, sda : std_logic;
    signal slave_sda : std_logic := 'Z';
    signal detected_resets : natural := 0;
    signal checked_timing_reads : natural := 0;
    signal running : boolean := true;
begin
    clk <= not clk after C_REF_PERIOD / 2 when running else '0';
    rst_n <= '1' after 2 us;
    scl <= 'H';
    sda <= 'H';
    sda <= slave_sda;

    u_config : entity work.gc0308_config
        generic map (G_XCLK_HZ => C_REF_HZ, G_START_MS => 1, G_TUNE_CADENCE => not G_DIRECT)
        port map (clk, rst_n, vsync, href, scl, sda, ready, fault, fault_code, frame_ticks);

    -- Register-addressed SCCB model. All real bus bits, ACKs, repeated starts
    -- and STOP conditions pass through the same PHY as the production top.
    process
        procedure read_bits(variable value : inout byte_t; first_bit : natural) is
        begin
            for bit_index in first_bit downto 0 loop
                wait until rising_edge(scl);
                value(bit_index) := to_x01(sda);
            end loop;
        end procedure;

        procedure acknowledge(accepted : boolean := true) is
        begin
            wait until falling_edge(scl);
            if accepted then slave_sda <= '0'; end if;
            wait until rising_edge(scl);
            wait until falling_edge(scl);
            slave_sda <= 'Z';
        end procedure;

        procedure transmit(value : byte_t) is
        begin
            -- Entry is on the falling edge after address ACK.
            for bit_index in 7 downto 0 loop
                if value(bit_index) = '0' then slave_sda <= '0';
                else slave_sda <= 'Z'; end if;
                wait until rising_edge(scl);
                wait until falling_edge(scl);
            end loop;
            slave_sda <= 'Z';
            wait until rising_edge(scl);
            assert to_x01(sda) = '1' report "Missing read NACK" severity failure;
            wait until falling_edge(scl);
        end procedure;

        variable value, address : byte_t;
        variable register_index : natural;
        variable page_one : boolean := false;
        variable nack_injected, mismatch_injected : boolean := false;
    begin
        wait until falling_edge(sda) and to_x01(scl) = '1';
        read_bits(value, 7);
        assert value = x"42" report "Bad SCCB write address" severity failure;
        acknowledge;

        read_bits(address, 7);
        register_index := to_integer(unsigned(address));
        acknowledge;

        wait until rising_edge(scl);
        value(7) := to_x01(sda);
        wait until falling_edge(scl) or (falling_edge(sda) and to_x01(scl) = '1');
        if to_x01(scl) = '1' then
            read_bits(value, 7);
            assert value = x"43" report "Missing repeated-start read address" severity failure;
            acknowledge;
            assert not page_one report "Mode verification used the wrong page" severity failure;
            if address = x"00" then
                if G_BAD_ID then value := x"00"; else value := x"9B"; end if;
            elsif address = x"24" and G_INJECT_ERRORS and not mismatch_injected then
                value := x"A2";
                mismatch_injected := true;
            else
                value := p0(register_index);
            end if;
            if address = x"01" or address = x"02" or address = x"0F" then
                checked_timing_reads <= checked_timing_reads + 1;
            end if;
            transmit(value);
        else
            read_bits(value, 6);
            if address = x"FE" and value = x"00" and G_INJECT_ERRORS and not nack_injected then
                acknowledge(false);
                nack_injected := true;
            else
                acknowledge;
                if address = x"FE" then
                    page_one := value(0) = '1';
                    if value(7) = '1' then
                        detected_resets <= detected_resets + 1;
                        p0 <= (others => x"00");
                    end if;
                elsif not page_one then
                    p0(register_index) <= value;
                end if;
            end if;
        end if;
        wait until rising_edge(sda) and to_x01(scl) = '1';
    end process;

    -- Sensor timing model using the GalaxyCore row/frame equations.
    -- Sample timing registers only at a frame boundary.
    process
        variable hblank, vblank : natural;
        variable row_period : time;
    begin
        if G_NO_SYNC then wait; end if;
        if p0(16#25#) /= x"0F" then
            wait until p0(16#25#) = x"0F";
        end if;
        hblank := to_integer(unsigned(p0(16#0F#)(3 downto 0))) * 256 +
                  to_integer(unsigned(p0(16#01#)));
        vblank := to_integer(unsigned(p0(16#0F#)(7 downto 4))) * 256 +
                  to_integer(unsigned(p0(16#02#)));
        row_period := C_REF_PERIOD * G_ROW_SCALE * (694 + hblank) / C_REF_SCALE;
        vsync <= '1';
        wait for row_period * 10;
        for row in 0 to 479 loop
            href <= '1';
            wait for row_period / 2;
            href <= '0';
            wait for row_period / 2;
        end loop;
        wait for row_period * 2;
        vsync <= '0';
        if vblank > 4 then
            wait for row_period * (vblank - 4);
        else
            wait for row_period;
        end if;
        if G_BAD_CADENCE then wait for 2 ms; end if;
    end process;

    process
        variable final_hblank, final_vblank : natural;
    begin
        if G_BAD_ID or (not G_DIRECT and (G_NO_SYNC or G_BAD_CADENCE)) then
            wait until fault = '1';
            assert ready = '0' severity failure;
            if G_BAD_ID then
                assert fault_code = "010" and detected_resets = 0 severity failure;
                report "PASS: wrong chip ID never enables capture";
            elsif G_NO_SYNC then
                assert fault_code = "011" and detected_resets = 3 severity failure;
                report "PASS: missing DVP timing times out and never enables capture";
            else
                assert fault_code = "100" and detected_resets = 3 severity failure;
                report "PASS: out-of-range VSYNC cadence never enables capture";
            end if;
        else
            wait until ready = '1' or fault = '1';
            assert ready = '1' and fault = '0' report "Camera configuration failed, code " &
                integer'image(to_integer(unsigned(fault_code))) severity failure;
            final_hblank := to_integer(unsigned(p0(16#0F#)(3 downto 0))) * 256 +
                            to_integer(unsigned(p0(16#01#)));
            final_vblank := to_integer(unsigned(p0(16#0F#)(7 downto 4))) * 256 +
                            to_integer(unsigned(p0(16#02#)));
            if G_DIRECT then
                assert final_hblank = 906 and final_vblank = 12
                    report "Wrong fixed blanking profile" severity failure;
                if G_INJECT_ERRORS then
                    assert checked_timing_reads = 6 severity failure;
                else
                    assert checked_timing_reads = 3 severity failure;
                end if;
            else
                assert final_hblank = (1600 / G_ROW_SCALE) - 694 and final_vblank = 12
                    report "Wrong measured blanking profile" severity failure;
                assert frame_ticks = C_REF_HZ / 30 and checked_timing_reads = 9 severity failure;
            end if;
            assert p0(16#24#) = x"A6" and p0(16#26#) = x"33" and p0(16#D2#) = x"10"
                report "Incorrect RGB565, sync or exposure mode" severity failure;
            if G_INJECT_ERRORS then
                assert detected_resets = 2 severity failure;
            else
                assert detected_resets = 1 severity failure;
            end if;
            if G_DIRECT then
                report "PASS: direct capture enabled after SCCB and timing readback";
            else
                report "PASS: SCCB readback and 30 fps timing for row scale " &
                    integer'image(G_ROW_SCALE) & ", after " & integer'image(detected_resets) & " sensor reset(s)";
            end if;
        end if;
        running <= false;
        wait;
    end process;

    process
    begin
        wait for 2 sec;
        assert not running report "SCCB/timing test timed out" severity failure;
        wait;
    end process;
end architecture;
