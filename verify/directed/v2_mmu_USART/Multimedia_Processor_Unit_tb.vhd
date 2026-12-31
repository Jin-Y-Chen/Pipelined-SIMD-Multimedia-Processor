library ieee;
use ieee.std_logic_1164.all;
use std.textio.all;
use ieee.std_logic_textio.all;
use ieee.numeric_std.all;
use work.numeric_var.all;

entity Multimedia_Processor_Unit_tb is
end Multimedia_Processor_Unit_tb;

architecture test_bench of Multimedia_Processor_Unit_tb is

    signal clk         : std_logic := '0';
    signal enable      : std_logic := '0';
    signal reset_bar   : std_logic := '0';
    signal bram_data   : std_logic_vector(INSTRUCTION_LENGTH-1 downto 0) := (others => '0');
    signal bram_addr   : std_logic_vector(COUNTER_LENGTH-1 downto 0) := (others => '0');
    signal bram_we     : std_logic := '0';
    signal reset_busy  : std_logic;
    signal reg_tog     : std_logic := '0';
    signal reg_adr     : std_logic_vector(4 downto 0) := (others => '0');
    signal reg_seg     : std_logic_vector(2 downto 0) := (others => '0');
    signal reg_value   : std_logic_vector(15 downto 0);

    type instr_mem_t is array (0 to INSTRUCTION_HEIGHT-1)
        of std_logic_vector(INSTRUCTION_LENGTH-1 downto 0);
    signal prog : instr_mem_t := (others => (others => '0'));
    signal prog_len : integer := 0;
    signal run_cpu  : std_logic := '0';

    function slv_to_str(v : std_logic_vector) return string is
        variable s : string(1 to v'length);
    begin
        for i in v'range loop
            case v(i) is
                when '0' => s(v'length - i) := '0';
                when '1' => s(v'length - i) := '1';
                when others => s(v'length - i) := 'X';
            end case;
        end loop;
        return s;
    end function;

begin

    UUT : entity work.Multimedia_Processor_Unit
        port map (
            clk        => clk,
            enable     => enable,
            reset_bar  => reset_bar,
            bram_data  => bram_data,
            bram_addr  => bram_addr,
            bram_we    => bram_we,
            reset_busy => reset_busy,
            reg_tog    => reg_tog,
            reg_adr    => reg_adr,
            reg_seg    => reg_seg,
            reg_value  => reg_value
        );

    clk_process : process
    begin
        clk <= '0'; wait for PERIOD/2;
        clk <= '1'; wait for PERIOD/2;
    end process;

    Load_Instructions : process
        file f_in  : text open read_mode is "../embedded/build/data_hazard.txt";
        variable L     : line;
        variable str   : string(1 to INSTRUCTION_LENGTH);
        variable chunk : std_logic_vector(INSTRUCTION_LENGTH-1 downto 0);
        variable idx   : integer := 0;
    begin
        while not endfile(f_in) loop
            readline(f_in, L);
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

    stim : process
        variable pc : integer := 0;
    begin
        enable    <= '0';
        reset_bar <= '0';
        bram_we   <= '0';
        wait until prog_len > 0;
        wait for PERIOD * 2;
        reset_bar <= '1';
        wait until reset_busy = '0';
        wait until rising_edge(clk);

        -- Load data_hazard program into instruction BRAM.
        bram_we <= '1';
        for i in 0 to prog_len-1 loop
            bram_addr <= std_logic_vector(to_unsigned(i, COUNTER_LENGTH));
            bram_data <= prog(i);
            wait until rising_edge(clk);
        end loop;
        bram_we   <= '0';
        enable    <= '1';
        run_cpu   <= '1';

        -- Drive PC as the BRAM address while the core runs.
        pc := 0;
        while pc < INSTRUCTION_HEIGHT loop
            bram_addr <= std_logic_vector(to_unsigned(pc, COUNTER_LENGTH));
            wait until rising_edge(clk);
            if pc < MAX_COUNT-1 then
                pc := pc + 1;
            end if;
        end loop;
        wait;
    end process;

    dump_regs : process
        file f_out : text;
        variable L : line;
        variable word128 : std_logic_vector(REGISTER_LENGTH-1 downto 0);
    begin
        wait until run_cpu = '1';
        wait for PERIOD * 80;
        file_open(f_out, "../embedded/debug/register_file.txt", write_mode);
        for i in 0 to REGISTER_HEIGHT-1 loop
            word128 := (others => '0');
            for seg in 0 to 7 loop
                reg_adr <= std_logic_vector(to_unsigned(i, 5));
                reg_seg <= std_logic_vector(to_unsigned(seg, 3));
                reg_tog <= '1';
                wait until rising_edge(clk);
                wait until rising_edge(clk);
                wait until rising_edge(clk);
                word128((seg+1)*16-1 downto seg*16) := reg_value;
                reg_tog <= '0';
                wait until rising_edge(clk);
                wait until rising_edge(clk);
            end loop;
            L := null;
            write(L, slv_to_str(word128));
            writeline(f_out, L);
        end loop;
        file_close(f_out);
        report "Multimedia_Processor_Unit_tb: register dump complete" severity note;
        wait;
    end process;

end architecture;
