library ieee;
use ieee.std_logic_1164.all;
use std.textio.all;
use ieee.std_logic_textio.all;
use ieee.numeric_std.all;
use work.numeric_var.all;

entity instruction_file_tb is
end entity;

architecture tb of instruction_file_tb is

    function slv_to_hex(slv : std_logic_vector) return string is
        variable num_nibbles : integer := (slv'length + 3) / 4;
        variable padded_slv  : std_logic_vector(num_nibbles*4 - 1 downto 0);
        variable result      : string(1 to num_nibbles);
        variable nibble_val  : integer;
    begin
        padded_slv := (others => '0');
        padded_slv(slv'length-1 downto 0) := slv;
        for i in 0 to num_nibbles - 1 loop
            nibble_val := to_integer(unsigned(padded_slv((i+1)*4 - 1 downto i*4)));
            if nibble_val < 10 then
                result(num_nibbles - i) := character'VAL(nibble_val + character'POS('0'));
            else
                result(num_nibbles - i) := character'VAL(nibble_val - 10 + character'POS('A'));
            end if;
        end loop;
        return result;
    end function;

    signal clk         : std_logic := '0';
    signal reset_bar   : std_logic := '0';
    signal in_addr     : std_logic_vector(COUNTER_LENGTH-1 downto 0) := (others => '0');
    signal in_instruc  : std_logic_vector(INSTRUCTION_LENGTH-1 downto 0) := (others => '0');
    signal wr_enable   : std_logic := '0';
    signal out_instruc : std_logic_vector(INSTRUCTION_LENGTH-1 downto 0);
    signal reset_busy  : std_logic;

    type instr_mem_t is array (0 to INSTRUCTION_HEIGHT-1)
        of std_logic_vector(INSTRUCTION_LENGTH-1 downto 0);
    signal prog : instr_mem_t := (others => (others => '0'));
    signal prog_len : integer := 0;

begin

    clk <= not clk after PERIOD/2;

    UUT : entity work.instruction_file
        port map (
            clk         => clk,
            reset_bar   => reset_bar,
            in_addr     => in_addr,
            in_instruc  => in_instruc,
            wr_enable   => wr_enable,
            out_instruc => out_instruc,
            reset_busy  => reset_busy
        );

    Load_Instructions : process
        file f            : text open read_mode is "../embedded/build/data_hazard.txt";
        variable L        : line;
        variable str      : string(1 to INSTRUCTION_LENGTH);
        variable chunk    : std_logic_vector(INSTRUCTION_LENGTH-1 downto 0);
        variable idx      : integer := 0;
    begin
        while not endfile(f) loop
            readline(f, L);
            read(L, str);
            for i in 1 to INSTRUCTION_LENGTH loop
                if str(i) = '1' then
                    chunk(INSTRUCTION_LENGTH - i) := '1';
                else
                    chunk(INSTRUCTION_LENGTH - i) := '0';
                end if;
            end loop;
            prog(idx) <= chunk;
            idx := idx + 1;
        end loop;
        prog_len <= idx;
        wait;
    end process;

    stimulus : process
        variable expected : std_logic_vector(INSTRUCTION_LENGTH-1 downto 0);
    begin
        reset_bar <= '0';
        wr_enable <= '0';
        wait until prog_len > 0;
        wait for PERIOD * 2;
        reset_bar <= '1';
        wait until reset_busy = '0';
        wait until rising_edge(clk);

        -- Write the assembled program into BRAM.
        wr_enable <= '1';
        for pc in 0 to prog_len-1 loop
            in_addr    <= std_logic_vector(to_unsigned(pc, COUNTER_LENGTH));
            in_instruc <= prog(pc);
            wait until rising_edge(clk);
        end loop;
        wr_enable <= '0';

        -- Read back and compare. BRAM output is registered.
        for pc in 0 to prog_len-1 loop
            in_addr <= std_logic_vector(to_unsigned(pc, COUNTER_LENGTH));
            wait until rising_edge(clk);
            wait for 1 ns;
            expected := prog(pc);
            assert out_instruc = expected
                report "FAIL PC=" & integer'image(pc) &
                       " got=" & slv_to_hex(out_instruc) &
                       " expected=" & slv_to_hex(expected)
                severity error;
            report "PASS PC=" & integer'image(pc) &
                   " instr=" & slv_to_hex(out_instruc);
        end loop;

        report "TEST COMPLETE";
        wait;
    end process;

end architecture;
