-- Simulation only. Compile this file in a separate library directory from the board master.
library ieee;
use ieee.std_logic_1164.all;

package bench_data is
    type transactions_t is array(natural range <>) of std_logic_vector(15 downto 0);
    -- Ordered address/data pairs from the supplied sequence plus the reviewed changes.
    -- The second transaction and the verification reads carry expected read values.
    constant golden : transactions_t := (
        x"FE00", x"009B", x"FE80", x"FE00", x"EC20", x"0500", x"0600", x"0700",
        x"0800", x"0901", x"0AE8", x"0B02", x"0C88", x"0D02", x"0E02", x"1026",
        x"110D", x"122A", x"1300", x"1410", x"150A", x"1605", x"1701", x"1844",
        x"1944", x"1A2A", x"1B00", x"1C49", x"1D9A", x"1E61", x"1F00", x"207F",
        x"21FA", x"2257", x"2300", x"24A6", x"250F", x"2603", x"2800", x"2D0A",
        x"2E00", x"2F01", x"4600", x"30F7", x"3150", x"3200", x"3904", x"3A20",
        x"3B20", x"3C00", x"3D00", x"3E00", x"3F00", x"5014", x"5380", x"5480",
        x"5580", x"5680", x"5A56", x"5B40", x"5C4A", x"8B20", x"8C20", x"8D20",
        x"8E14", x"8F10", x"9014", x"913C", x"9250", x"5D12", x"5E1A", x"5F24",
        x"6007", x"6115", x"6208", x"6403", x"66E8", x"6786", x"6882", x"6918",
        x"6A0F", x"6B00", x"6C5F", x"6D8F", x"6E55", x"6F38", x"7015", x"7133",
        x"72DC", x"7300", x"7402", x"753F", x"7602", x"7738", x"7888", x"7981",
        x"7A81", x"7B22", x"7CFF", x"9348", x"9402", x"9507", x"96E0", x"9740",
        x"98F0", x"B140", x"B240", x"B340", x"B6E0", x"BD38", x"BE36", x"D0CB",
        x"D110", x"D290", x"D348", x"D5F2", x"D616", x"DB92", x"DCA5", x"DF23",
        x"D900", x"DA00", x"E009", x"ED04", x"EEA0", x"EF40", x"8003", x"C000",
        x"C110", x"C21C", x"C330", x"C443", x"C554", x"C665", x"C775", x"C893",
        x"C9B0", x"CACB", x"CBE6", x"CCFF", x"F002", x"F101", x"F202", x"F330",
        x"F704", x"F802", x"F99F", x"FA78", x"FE01", x"00F5", x"0220", x"0410",
        x"0508", x"0620", x"080A", x"0AA0", x"0B60", x"0C08", x"0E44", x"0F32",
        x"1041", x"1137", x"1222", x"1319", x"1444", x"1544", x"16C2", x"17A8",
        x"1818", x"1950", x"1AD8", x"1BF5", x"7040", x"7158", x"7230", x"7348",
        x"7420", x"7560", x"7720", x"7832", x"3003", x"3140", x"3210", x"33E0",
        x"34E0", x"3500", x"3680", x"3700", x"3804", x"3909", x"3A12", x"3B1C",
        x"3C28", x"3D31", x"3E44", x"3F57", x"406C", x"4181", x"4294", x"43A7",
        x"44B8", x"45D6", x"46EE", x"470D", x"62F7", x"6368", x"64D3", x"65D3",
        x"6660", x"5411", x"FE00", x"0132", x"020C", x"0F01", x"E200", x"E378",
        x"E400", x"E5FE", x"E601", x"E7E0", x"E801", x"E9E0", x"EA01", x"EBE0",
        x"FE00", x"FE01", x"5411", x"5000", x"FE00", x"009B", x"0500", x"0600",
        x"0700", x"0800", x"0901", x"0AE8", x"0B02", x"0C88", x"4600", x"0132",
        x"020C", x"0F01", x"122A", x"1410", x"150A", x"207F", x"21FA", x"2257",
        x"D290", x"2300", x"2E00", x"250F", x"2603", x"2800", x"24A6"
    );
    constant first_verify_select : natural := 225;
    signal fault : natural := 0;
    signal test_image : boolean := false;
    signal transactions : natural := 0;
end package;

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.bench_data.all;

entity i2c_master_nack is
        port (
            clk       : in    std_logic;
            rst_n     : in    std_logic;
            start     : in    std_logic;
            rw        : in    std_logic;
            dev_addr  : in    std_logic_vector(6 downto 0);
            reg_addr  : in    std_logic_vector(7 downto 0);
            wr_data   : in    std_logic_vector(7 downto 0);
            rd_data   : out   std_logic_vector(7 downto 0);
            ack_out   : out   std_logic;
            nack_seen : out   std_logic;
            busy      : out   std_logic;
            done      : out   std_logic;
            dbg_rx    : out   std_logic_vector(7 downto 0);
            dbg_shift : out   std_logic_vector(7 downto 0);
            dbg_phase : out   std_logic_vector(1 downto 0);
            dbg_seq   : out   std_logic_vector(1 downto 0);
            scl       : inout std_logic;
            sda       : inout std_logic
        );
end entity;

architecture model of i2c_master_nack is
    type bank_t is array(0 to 255) of std_logic_vector(7 downto 0);
    type banks_t is array(0 to 1) of bank_t;
begin
    scl <= 'Z'; sda <= 'Z';
    dbg_rx <= (others => '0'); dbg_shift <= (others => '0');
    dbg_phase <= "00"; dbg_seq <= "00"; ack_out <= '0';
    process(clk)
        variable ram : banks_t;
        variable page : natural range 0 to 1;
        variable seq, countdown : natural := 0;
        variable pair : std_logic_vector(15 downto 0);
        variable returning, need_nack, stalled : boolean;
        variable datum : std_logic_vector(7 downto 0);
        variable addr : natural;
        variable delay_start : time := 0 ns;
    begin
        if rising_edge(clk) then
            done <= '0';
            if rst_n = '0' then
                seq := 0; countdown := 0; stalled := false;
                page := 1; -- start on the wrong page intentionally
                ram := (others => (others => x"CC"));
                ram(0)(0) := x"9B";
                transactions <= 0; nack_seen <= '0'; busy <= '0'; rd_data <= x"00";
            elsif start = '1' then
                assert countdown = 0 and not stalled report "master started while busy" severity failure;
                if seq = 3 or seq = first_verify_select then
                    -- G_RESET_WAIT_MS=1 with the accelerated count of 10 clocks/ms.
                    assert now-delay_start >= 100 ns report "recovery/settling interval too short" severity failure;
                end if;
                assert dev_addr = "0100001" and seq < golden'length severity failure;
                pair := golden(seq);
                if pair = x"2E00" and test_image then pair := x"2E01"; end if;
                returning := seq = 1 or (seq > first_verify_select and pair(15 downto 8) /= x"FE");
                assert (rw = '1') = returning and reg_addr = pair(15 downto 8)
                    report "wrong direction or register at transaction " & integer'image(seq) severity failure;
                addr := to_integer(unsigned(reg_addr));
                if returning then
                    if seq = first_verify_select + 1 or seq = first_verify_select + 2 then
                        assert page = 1 report "wrong verification page" severity failure;
                    else
                        assert page = 0 report "wrong verification page" severity failure;
                    end if;
                    datum := ram(page)(addr);
                    assert datum = pair(7 downto 0) report "wrong model value before fault injection" severity failure;
                    if page = 0 and addr = 16#23# then datum(7) := '1'; end if;
                    if page = 0 and addr = 16#25# then datum(7 downto 4) := x"A"; end if;
                    if fault = 3 and seq = 1 then datum := x"00"; end if;
                    if fault = 7 and addr = 16#23# then datum(0) := '1'; end if;
                    if fault = 9 and seq = golden'high then datum := x"A2"; end if;
                    if fault = 16 and addr = 16#54# and page = 1 then datum := x"22"; end if;
                else
                    assert wr_data = pair(7 downto 0) report "wrong write value" severity failure;
                    if addr = 254 then
                        if wr_data = x"80" then
                            ram := (others => (others => x"CC"));
                            ram(0)(0) := x"9B"; ram(1)(16#50#) := x"00";
                            page := 1; -- require the post-reset page write
                        elsif wr_data = x"01" then page := 1;
                        else page := 0;
                        end if;
                    else
                        ram(page)(addr) := wr_data;
                    end if;
                end if;
                need_nack := (fault = 1 and seq = 0) or (fault = 2 and seq = 1) or
                    (fault = 4 and seq = 2) or (fault = 5 and page = 1 and addr = 16#30#) or
                    (fault = 6 and returning and addr = 16#23#) or
                    (fault = 8 and seq = golden'high) or (fault = 10 and seq = first_verify_select);
                stalled := fault = 11 and returning and addr = 16#23#;
                countdown := 2 + seq mod 3; seq := seq + 1;
                busy <= '1'; transactions <= seq;
            elsif countdown > 0 and not stalled then
                countdown := countdown - 1;
                if countdown = 0 then
                    if seq = 3 or seq = first_verify_select then delay_start := now; end if;
                    if need_nack then nack_seen <= '1'; end if;
                    if returning then rd_data <= datum; end if;
                    done <= '1'; busy <= '0';
                end if;
            end if;
        end if;
    end process;
end architecture;

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.bench_data.all;

entity tb_camera_interface is
    generic (G_CASE : natural := 0; G_TEST_IMAGE : boolean := false);
end entity;
architecture test of tb_camera_interface is
    -- Copied from the supplied downstream conversion for an exhaustive check.
    function expand_rgb565(pixel : std_logic_vector(15 downto 0))
        return std_logic_vector is

        variable r5 : std_logic_vector(4 downto 0);
        variable g6 : std_logic_vector(5 downto 0);
        variable b5 : std_logic_vector(4 downto 0);
        variable rgb : std_logic_vector(23 downto 0);

    begin

        r5 := pixel(15 downto 11);
        g6 := pixel(10 downto 5);
        b5 := pixel(4 downto 0);

        rgb(23 downto 16) := r5 & r5(4 downto 2);
        rgb(15 downto 8)  := g6 & g6(5 downto 4);
        rgb(7 downto 0)   := b5 & b5(4 downto 2);

        return rgb;

    end function;

    function frame_size(normal, small : positive) return positive is
    begin
        if G_CASE = 0 then return normal; end if;
        return small;
    end;
    constant width : positive := frame_size(640, 4);
    constant height : positive := frame_size(480, 3);
    signal clk, pclk, rst, trig, vs, hs : std_logic := '0';
    signal pclk_enable : boolean := true;
    signal sda, scl, valid, complete, err, configured, passed, xclk : std_logic;
    signal cam_data, q : std_logic_vector(7 downto 0) := x"00";
    signal lines : std_logic_vector(9 downto 0);
    signal bytes : std_logic_vector(10 downto 0);
begin
    check_expansion : process
        variable r, g, b : natural;
        variable rgb : std_logic_vector(23 downto 0);
    begin
        if G_CASE = 0 then
            for value in 0 to 65535 loop
                r := value / 2048;
                g := (value / 32) mod 64;
                b := value mod 32;
                rgb := expand_rgb565(std_logic_vector(to_unsigned(value,16)));
                assert to_integer(unsigned(rgb(23 downto 16))) = r*8+r/4 and
                       to_integer(unsigned(rgb(15 downto 8))) = g*4+g/16 and
                       to_integer(unsigned(rgb(7 downto 0))) = b*8+b/4
                    report "RGB565 channel or bit replication mismatch" severity failure;
            end loop;
        end if;
        wait;
    end process;
    clk <= not clk after 5 ns;
    process
    begin
        wait for 7 ns;
        if pclk_enable then pclk <= not pclk; else pclk <= '0'; end if;
    end process;
    dut : entity work.camera_interface generic map (G_CLK_FREQ_HZ => 10_000, G_RESET_WAIT_MS => 1,
                     G_POR_RESET_MS => 1, G_FRAME_WIDTH => width, G_FRAME_HEIGHT => height)
        port map (clk, xclk, rst, trig, sda, scl, pclk, vs, hs, cam_data,
                  q, valid, complete, err, configured, passed, lines, bytes);
    process
        procedure tick is
        begin
            wait until rising_edge(pclk);
            wait for 1 ns;
        end;
        procedure configure is
        begin
            rst <= '0'; trig <= '0';
            wait for 150 ns; rst <= '1'; wait for 250 ns;
            trig <= '1'; wait for 50 ns; trig <= '0';
            wait until configured = '1' for 120 us;
            assert configured = '1' report "no configuration completion" severity failure;
        end;
        procedure frame is
            variable nlines, nbytes : natural;
            variable payload : std_logic_vector(7 downto 0);
        begin
            vs <= '1'; hs <= '0'; tick; tick;
            nlines := height;
            if G_CASE = 14 then nlines := height-1; end if;
            if G_CASE = 15 then nlines := height+1; end if;
            for y in 0 to nlines-1 loop
                hs <= '1'; nbytes := 2*width;
                if G_CASE = 12 and y = 0 then nbytes := nbytes-1; end if;
                if G_CASE = 13 and y = 0 then nbytes := nbytes+1; end if;
                for x in 0 to nbytes-1 loop
                    payload := std_logic_vector(to_unsigned((29*y+17*x+1) mod 256,8));
                    cam_data <= payload; tick;
                    if y < height and x < 2*width then
                        assert valid = '1' and q = payload and to_integer(unsigned(bytes)) = x+1
                            report "lost, duplicated or shifted DVP byte" severity failure;
                    else
                        assert valid = '0' and err = '1' severity failure; return;
                    end if;
                end loop;
                hs <= '0'; tick;
                assert valid = '0' severity failure;
                if G_CASE = 12 then assert err = '1' severity failure; return; end if;
                assert to_integer(unsigned(lines)) = y+1 and unsigned(bytes) = 0 severity failure;
                tick;
            end loop;
            vs <= '0'; tick;
            if G_CASE = 14 then assert err = '1' and complete = '0' severity failure;
            else assert err = '0' and complete = '1' severity failure;
            end if;
        end;
    begin
        fault <= G_CASE; test_image <= G_TEST_IMAGE;
        configure;
        if (G_CASE >= 1 and G_CASE <= 11) or G_CASE = 16 then
            assert passed = '0' severity failure;
            for i in 1 to 7 loop tick; end loop;
            assert err = '1' and valid = '0' severity failure;
        else
            assert passed = '1' and transactions = golden'length severity failure;
            for i in 1 to 7 loop tick; end loop;
            frame;
            if G_CASE = 17 then
                pclk_enable <= false; configure; pclk_enable <= true;
                assert passed = '1' and transactions = golden'length severity failure;
                for i in 1 to 7 loop tick; end loop;
                frame;
            elsif G_CASE = 18 then
                tick; assert complete = '0' severity failure; frame;
            elsif G_CASE = 0 or G_CASE = 19 then
                tick; assert complete = '0' severity failure;
                vs <= '1'; tick; hs <= '1'; tick; tick;
                assert valid = '0' and err = '0' severity failure;
            end if;
        end if;
        report "PASS case " & integer'image(G_CASE) severity note;
        std.env.finish;
        wait;
    end process;
end architecture;
