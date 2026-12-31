library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;
use ieee.std_logic_textio.all;
use work.numeric_var.all;

entity write_back_tb is
end entity;

architecture tb of write_back_tb is

    signal clk        : std_logic := '0';
    signal instruc    : std_logic_vector(INSTRUCTION_LENGTH-1 downto 0) := (others => '0');

    signal opcode     : std_logic_vector(OPCODE_LENGTH-1 downto 0);
    signal rs3_ptr, rs2_ptr, rs1_ptr, rd_ptr :
        std_logic_vector(ADDRESS_LENGTH-1 downto 0);
    signal immed      : std_logic_vector(IMMEDIATE_LENGTH-1 downto 0);
    signal wback      : std_logic;
    signal read_sel   : std_logic_vector(2 downto 0);

    signal wb_rd      : std_logic_vector(REGISTER_LENGTH-1 downto 0) := (others => '0');
    signal wb_rd_ptr  : std_logic_vector(ADDRESS_LENGTH-1 downto 0) := (others => '0');
    signal wb_wback   : std_logic := '0';

    signal id_rs3     : std_logic_vector(REGISTER_LENGTH-1 downto 0);
    signal id_rs2     : std_logic_vector(REGISTER_LENGTH-1 downto 0);
    signal id_rs1     : std_logic_vector(REGISTER_LENGTH-1 downto 0);

    signal reg_tog    : std_logic := '0';
    signal reg_adr    : std_logic_vector(4 downto 0) := (others => '0');
    signal reg_seg    : std_logic_vector(2 downto 0) := (others => '0');
    signal reg_value  : std_logic_vector(15 downto 0);

    function str_to_slv(s : string) return std_logic_vector is
        variable v : std_logic_vector(s'length-1 downto 0);
    begin
        for i in s'range loop
            case s(i) is
                when '0' => v(s'length - i) := '0';
                when '1' => v(s'length - i) := '1';
                when others => v(s'length - i) := 'X';
            end case;
        end loop;
        return v;
    end;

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
    end;

begin

    clk_process : process
    begin
        clk <= '0'; wait for PERIOD/2;
        clk <= '1'; wait for PERIOD/2;
    end process;

    DEC : entity work.decoder
        port map (
            instruc  => instruc,
            opcode   => opcode,
            rs3_ptr  => rs3_ptr,
            rs2_ptr  => rs2_ptr,
            rs1_ptr  => rs1_ptr,
            immed    => immed,
            rd_ptr   => rd_ptr,
            wback    => wback,
            read_sel => read_sel
        );

    DUT : entity work.register_file
        port map (
            clk        => clk,
            reg_tog    => reg_tog,
            reg_adr    => reg_adr,
            reg_seg    => reg_seg,
            reg_value  => reg_value,
            id_rs3_ptr => rs3_ptr,
            id_rs2_ptr => rs2_ptr,
            id_rs1_ptr => rs1_ptr,
            read_sel   => read_sel,
            wb_rd      => wb_rd,
            wb_rd_ptr  => wb_rd_ptr,
            wb_wback   => wb_wback,
            id_rs1     => id_rs1,
            id_rs2     => id_rs2,
            id_rs3     => id_rs3
        );

    stim_proc : process
        file f_in  : text open read_mode  is "../embedded/build/data_hazard.txt";
        file f_out : text open write_mode is "../embedded/debug/register_file.txt";
        variable L        : line;
        variable str      : string(1 to INSTRUCTION_LENGTH);
        variable word128  : std_logic_vector(REGISTER_LENGTH-1 downto 0);
    begin
        while not endfile(f_in) loop
            readline(f_in, L);
            read(L, str);

            wait until rising_edge(clk);
            instruc <= str_to_slv(str);

            wait for 1 ns;
            wb_rd     <= id_rs3;
            wb_rd_ptr <= rd_ptr;
            wb_wback  <= wback;

            wait until rising_edge(clk);
        end loop;

        -- Dump each register through the 16-bit debug port.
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

        report "All instructions processed; register_file.txt updated.";
        wait;
    end process;

end architecture;
