library ieee;
use ieee.std_logic_1164.all;

entity OV2640_Controller is
    port (
        clk             : in  std_logic;
        resend          : in  std_logic;
        config_finished : out std_logic;
        sioc            : out std_logic;
        siod            : inout std_logic;
        reset           : out std_logic;
        pwdn            : out std_logic
    );
end entity;

architecture rtl of OV2640_Controller is
    signal command  : std_logic_vector(15 downto 0);
    signal finished : std_logic;
    signal taken    : std_logic;
    signal send     : std_logic := '0';
begin
    config_finished <= finished;
    reset <= '1';
    pwdn  <= '0';

    process
    begin
        wait on finished;
        send <= not finished;
    end process;

    LUT : entity work.OV2640_Registers
        port map (
            clk      => clk,
            advance  => taken,
            command  => command,
            finished => finished,
            resend   => resend
        );

    I2C : entity work.I2C_Interface
        generic map (
            SID => x"60"
        )
        port map (
            clk   => clk,
            taken => taken,
            siod  => siod,
            sioc  => sioc,
            send  => send,
            rega  => command(15 downto 8),
            value => command(7 downto 0)
        );
end architecture;
