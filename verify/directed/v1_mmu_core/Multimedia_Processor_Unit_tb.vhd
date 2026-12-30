library ieee;
use ieee.std_logic_1164.all;
use std.textio.all;
use ieee.numeric_std.all;
use work.numeric_var.all;

entity Multimedia_Processor_Unit_tb is
end Multimedia_Processor_Unit_tb;

architecture test_bench of Multimedia_Processor_Unit_tb is
    signal clk       : std_logic := '0';
    signal enable    : std_logic := '0';
    signal reset_bar : std_logic := '0';
    signal in_file   : std_logic_vector(work.numeric_var.FILE_SIZE-1 downto 0) := (others => '0');
    signal out_file  : std_logic_vector(REGISTER_SIZE-1 downto 0) := (others => '0');

    signal pc_count   : std_logic_vector(COUNTER_LENGTH-1 downto 0) := (others => '0');
    signal if_instruc : std_logic_vector(INSTRUCTION_LENGTH-1 downto 0) := (others => '0');
    signal id_instruc : std_logic_vector(INSTRUCTION_LENGTH-1 downto 0) := (others => '0');
    signal id_opcode  : std_logic_vector(OPCODE_LENGTH-1 downto 0) := (others => '0');
    signal ex_opcode  : std_logic_vector(OPCODE_LENGTH-1 downto 0) := (others => '0');
    signal id_rs3, id_rs2, id_rs1 : std_logic_vector(REGISTER_LENGTH-1 downto 0) := (others => '0');
    signal ex_rs3, ex_rs2, ex_rs1 : std_logic_vector(REGISTER_LENGTH-1 downto 0) := (others => '0');
    signal ex_rd                  : std_logic_vector(REGISTER_LENGTH-1 downto 0) := (others => '0');
    signal id_immed, ex_immed     : std_logic_vector(IMMEDIATE_LENGTH-1 downto 0) := (others => '0');
    signal id_rs3_ptr, id_rs2_ptr, id_rs1_ptr, id_rd_ptr :
        std_logic_vector(ADDRESS_LENGTH-1 downto 0) := (others => '0');
    signal ex_rs3_ptr, ex_rs2_ptr, ex_rs1_ptr, ex_rd_ptr :
        std_logic_vector(ADDRESS_LENGTH-1 downto 0) := (others => '0');
    signal id_wback, ex_wback : std_logic := '0';
    signal wb_rd     : std_logic_vector(REGISTER_LENGTH-1 downto 0) := (others => '0');
    signal wb_rd_ptr : std_logic_vector(ADDRESS_LENGTH-1 downto 0) := (others => '0');
    signal wb_wback  : std_logic := '0';

    constant PIPE_DRAIN : integer := 4;
    constant ZERO_INSTR : string(1 to INSTRUCTION_LENGTH) := (others => '0');
    -- XSim CWD is vivado/; program and dump live under embedded/
    constant INSTR_PATH : string := "../embedded/build/data_hazard.txt";
    constant DUMP_PATH  : string := "../embedded/debug/register_file.txt";

    function slv_to_str(v : std_logic_vector) return string is
        variable s   : string(1 to v'length);
        variable idx : integer := 1;
    begin
        for i in v'high downto v'low loop
            if v(i) = '1' then s(idx) := '1'; else s(idx) := '0'; end if;
            idx := idx + 1;
        end loop;
        return s;
    end function;

    function str_to_slv(str : string) return std_logic_vector is
        variable v : std_logic_vector(str'length-1 downto 0);
    begin
        for i in 1 to str'length loop
            if str(i) = '1' then v(str'length - i) := '1'; else v(str'length - i) := '0'; end if;
        end loop;
        return v;
    end function;

    -- all-zero line is end of the assembled .txt
    function is_eof(str : string) return boolean is
    begin
        return str'length < INSTRUCTION_LENGTH or str(1 to INSTRUCTION_LENGTH) = ZERO_INSTR;
    end function;

    -- load assembled program into IMEM; stop at all-zero.
    -- two leading NOPs match the original reset/pipeline fill.
    procedure read_instruction_file(
        signal mem  : out std_logic_vector;
        n_instr     : out integer
    ) is
        file f_in  : text open read_mode is INSTR_PATH;
        variable L     : line;
        variable str   : string(1 to INSTRUCTION_LENGTH);
        variable good  : boolean;
        variable index : integer := 0;
        variable n     : integer := 0;
        variable buf   : std_logic_vector(work.numeric_var.FILE_SIZE-1 downto 0) := (others => '0');
    begin
        buf(INSTRUCTION_LENGTH-1 downto 0) := NOP_INSTRUCTION;
        buf(2*INSTRUCTION_LENGTH-1 downto INSTRUCTION_LENGTH) := NOP_INSTRUCTION;
        index := 2 * INSTRUCTION_LENGTH;
        n     := 2;

        while not endfile(f_in) loop
            readline(f_in, L);
            next when L'length < INSTRUCTION_LENGTH;
            str := ZERO_INSTR;
            read(L, str, good);
            exit when (not good) or is_eof(str);
            exit when index > work.numeric_var.FILE_SIZE - INSTRUCTION_LENGTH;
            buf(index + INSTRUCTION_LENGTH - 1 downto index) := str_to_slv(str);
            index := index + INSTRUCTION_LENGTH;
            n     := n + 1;
        end loop;
        mem     <= buf;
        n_instr := n;
    end procedure;

    -- write all 32 registers to embedded/debug/register_file.txt
    procedure dump_register_file(regfile : std_logic_vector) is
        file f_out : text;
        variable L    : line;
        variable word : std_logic_vector(REGISTER_LENGTH-1 downto 0);
    begin
        file_open(f_out, DUMP_PATH, write_mode);
        for i in 0 to 31 loop
            word := regfile(((i+1)*REGISTER_LENGTH)-1 downto i*REGISTER_LENGTH);
            write(L, slv_to_str(word));
            writeline(f_out, L);
        end loop;
        file_close(f_out);
    end procedure;

begin

    UUT : entity work.Multimedia_Processor_Unit
        port map(
            clk           => clk,
            enable        => enable,
            reset_bar     => reset_bar,
            in_file       => in_file,
            out_file_tb   => out_file,
            pc_count_tb   => pc_count,
            if_instruc_tb => if_instruc,
            id_instruc_tb => id_instruc,
            id_opcode_tb  => id_opcode,
            ex_opcode_tb  => ex_opcode,
            id_rs3_tb     => id_rs3,
            id_rs2_tb     => id_rs2,
            id_rs1_tb     => id_rs1,
            ex_rs3_tb     => ex_rs3,
            ex_rs2_tb     => ex_rs2,
            ex_rs1_tb     => ex_rs1,
            ex_rd_tb      => ex_rd,
            id_immed_tb   => id_immed,
            ex_immed_tb   => ex_immed,
            id_rs3_ptr_tb => id_rs3_ptr,
            id_rs2_ptr_tb => id_rs2_ptr,
            id_rs1_ptr_tb => id_rs1_ptr,
            id_rd_ptr_tb  => id_rd_ptr,
            id_wback_tb   => id_wback,
            ex_rs3_ptr_tb => ex_rs3_ptr,
            ex_rs2_ptr_tb => ex_rs2_ptr,
            ex_rs1_ptr_tb => ex_rs1_ptr,
            ex_rd_ptr_tb  => ex_rd_ptr,
            ex_wback_tb   => ex_wback,
            wb_rd_tb      => wb_rd,
            wb_rd_ptr_tb  => wb_rd_ptr,
            wb_wback_tb   => wb_wback
        );

    clk_process : process
    begin
        clk <= '0'; wait for PERIOD/2;
        clk <= '1'; wait for PERIOD/2;
    end process;

    stim : process
        variable n_instr : integer := 0;
    begin
        read_instruction_file(in_file, n_instr);

        enable    <= '0';
        reset_bar <= '0';
        wait for PERIOD;
        reset_bar <= '1';
        enable    <= '1';
        wait for PERIOD * (n_instr + PIPE_DRAIN);
        enable    <= '0';
        wait for PERIOD;

        dump_register_file(out_file);
        wait;
    end process;

end architecture;
