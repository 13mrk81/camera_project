-- SVO - Simple Video Out FPGA Core
-- VHDL translation of the reference Verilog TMDS encoder by Clifford Wolf.
-- Original permissive license and copyright notice are retained below.
--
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

entity svo_tmds is
    port (
        clk   : in  std_logic;
        resetn: in  std_logic;
        de    : in  std_logic;
        ctrl  : in  std_logic_vector(1 downto 0);
        din   : in  std_logic_vector(7 downto 0);
        dout  : out std_logic_vector(9 downto 0)
    );
end entity;

architecture rtl of svo_tmds is
    function count_ones(bits : std_logic_vector(7 downto 0)) return natural is
        variable n : natural := 0;
    begin
        for i in bits'range loop
            if bits(i) = '1' then
                n := n + 1;
            end if;
        end loop;
        return n;
    end function;

    function count_zeros(bits : std_logic_vector(7 downto 0)) return natural is
        variable n : natural := 0;
    begin
        for i in bits'range loop
            if bits(i) = '0' then
                n := n + 1;
            end if;
        end loop;
        return n;
    end function;

    signal dout_buf2 : std_logic_vector(9 downto 0)
    signal q_out     : std_logic_vector(9 downto 0) := (others => '0');
    signal cnt       : signed(7 downto 0) := (others => '0');
begin
    process(clk)
        variable q_m_v       : std_logic_vector(8 downto 0);
        variable q_out_next  : std_logic_vector(9 downto 0);
        variable n0_q_m      : natural range 0 to 8;
        variable n1_q_m      : natural range 0 to 8;
        variable cnt_i       : integer;
        variable cnt_tmp_i   : integer;
        variable cnt_next_i  : integer;
    begin
        if rising_edge(clk) then
            if resetn = '0' then
                cnt   <= (others => '0');
                q_out <= (others => '0');
            elsif de = '0' then
                -- Control-period coding from the DVI/HDMI TMDS specification.
                cnt <= (others => '0');
                case ctrl is
                    when "00"   => q_out <= "1101010100";
                    when "01"   => q_out <= "0010101011";
                    when "10"   => q_out <= "0101010100";
                    when others => q_out <= "1010101011";
                end case;
            else
                -- Video-data transition minimization (q_m generation).
                if count_ones(din) > 4 or
                   (count_ones(din) = 4 and din(0) = '0') then
                    q_m_v(0) := din(0);
                    for i in 1 to 7 loop
                        q_m_v(i) := q_m_v(i - 1) xnor din(i);
                    end loop;
                    q_m_v(8)
                else
                    q_m_v(0) := din(0);
                    for i in 1 to 7 loop
                        q_m_v(i) := q_m_v(i - 1) xor din(i);
                    end loop;
                    q_m_v(8) := '1';
                end if;

                n0_q_m := count_zeros(q_m_v(7 downto 0));
                n1_q_m := count_ones(q_m_v(7 downto 0));
                cnt_i := to_integer(cnt);

                -- Running-disparity control. Integer intermediates preserve
                -- the arithmetic intent; conversion back to signed(7:0)
                -- gives the same modulo-256 register behavior as the RTL.
                if cnt_i = 0 or n1_q_m = n0_q_m then
                    q_out_next(9) := not q_m_v(8);
                    q_out_next(8) := q_m_v(8);
                    if q_m_v(8) = '1' then
                        q_out_next(7 downto 0) := q_m_v(7 downto 0);
                        cnt_next_i := cnt_i + integer(n1_q_m) - integer(n0_q_m);
                    else
                        q_out_next(7 downto 0) := not q_m_v(7 downto 0);
                        cnt_next_i := cnt_i + integer(n0_q_m) - integer(n1_q_m);
                    end if;
                elsif (cnt_i > 0 and n1_q_m > n0_q_m) or
                      (cnt_i < 0 and n0_q_m > n1_q_m) then
                    q_out_next(9) := '1';
                    q_out_next(8) := q_m_v(8);
                    q_out_next(7 downto 0) := not q_m_v(7 downto 0);
                    cnt_tmp_i := cnt_i + integer(n0_q_m) - integer(n1_q_m);
                    if q_m_v(8) = '1' then
                        cnt_next_i := cnt_tmp_i + 2;
                    else
                        cnt_next_i := cnt_tmp_i;
                    end if;
                else
                    q_out_next(9) := '0';
                    q_out_next(8) := q_m_v(8);
                    q_out_next(7 downto 0) := q_m_v(7 downto 0);
                    cnt_tmp_i := cnt_i + integer(n1_q_m) - integer(n0_q_m);
                    if q_m_v(8) = '1' then
                        cnt_next_i := cnt_tmp_i;
                    else
                        cnt_next_i := cnt_tmp_i - 2;
                    end if;
                end if;

                cnt   <= to_signed(cnt_next_i, cnt'length);
                q_out <= q_out_next;
            end if;

            -- Preserve the two additional output pipeline registers from
            -- the Verilog source. These assignments also execute during reset.
            dout_buf2 <= q_out;
        end if;
    end process;

    -- The final output register is a separate pipeline stage, exactly as
    -- in the source always block.
    process(clk)
    begin
        if rising_edge(clk) then
            dout <= dout_buf2;
        end if;
    end process;
end architecture;
