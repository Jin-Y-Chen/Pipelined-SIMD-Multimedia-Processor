library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;
use ieee.std_logic_textio.all;
use work.numeric_var.all;

-- Core testbench for v3. Loads the instruction image, releases reset,
-- then dumps the register file. clk and reset are the only runtime drives.
entity Multimedia_Processor_Unit_tb is
end entity;

architecture tb of Multimedia_Processor_Unit_tb is
    constant INSTR_PATH : string := "../embedded/build/main.txt";
    constant REG_DUMP   : string := "../embedded/debug/register_file.txt";
    constant BTB_DUMP   : string := "../embedded/debug/buffer_file.txt";
    constant STATE_DUMP : string := "../embedded/debug/tsb_buffer.txt";

    constant RUN_CYCLES : integer := 8000;
    constant NUM_REGS   : integer := REGISTER_SIZE / REGISTER_LENGTH;

    signal clk       : std_logic := '0';
    signal enable    : std_logic := '1';  -- held high; DUT owns pipeline control
    signal reset_bar : std_logic := '0';
    signal in_file   : std_logic_vector(work.numeric_var.FILE_SIZE-1 downto 0) := (others => '0');

    signal out_Tbuffer : std_logic_vector(BUFFER_SIZE-1 downto 0);
    signal out_Sbuffer : std_logic_vector(BUFFER_SIZE-1 downto 0);
    signal out_file    : std_logic_vector(REGISTER_SIZE-1 downto 0);

    signal pc_current, pc_next, if_pc, iff_target, ifd_target :
        std_logic_vector(COUNTER_LENGTH-1 downto 0);
    signal if_instruc, id_instruc : std_logic_vector(INSTRUCTION_LENGTH-1 downto 0);
    signal id_pctrl, id_wback, id_bctrl, id_jump, id_tctrl : std_logic;
    signal id_pc, id_target : std_logic_vector(COUNTER_LENGTH-1 downto 0);
    signal id_opcode : std_logic_vector(OPCODE_LENGTH-1 downto 0);
    signal id_rs3_ptr, id_rs2_ptr, id_rs1_ptr, id_rd_ptr :
        std_logic_vector(ADDRESS_LENGTH-1 downto 0);
    signal id_immed : std_logic_vector(IMMEDIATE_LENGTH-1 downto 0);
    signal read_sel : std_logic_vector(2 downto 0);
    signal id_state : std_logic_vector(STATE_LENGTH-1 downto 0);
    signal id_rs3, id_rs2, id_rs1 : std_logic_vector(REGISTER_LENGTH-1 downto 0);

    signal ex_pc, ex_target : std_logic_vector(COUNTER_LENGTH-1 downto 0);
    signal ex_opcode : std_logic_vector(OPCODE_LENGTH-1 downto 0);
    signal ex_rs3, ex_rs2, ex_rs1 : std_logic_vector(REGISTER_LENGTH-1 downto 0);
    signal ex_immed : std_logic_vector(IMMEDIATE_LENGTH-1 downto 0);
    signal ex_rd_ptr, ex_rs3_ptr, ex_rs2_ptr, ex_rs1_ptr :
        std_logic_vector(ADDRESS_LENGTH-1 downto 0);
    signal ex_state : std_logic_vector(STATE_LENGTH-1 downto 0);
    signal ex_wback, ex_pctrl, ex_bctrl : std_logic;

    signal fw_rs3, fw_rs2, fw_rs1 : std_logic_vector(REGISTER_LENGTH-1 downto 0);
    signal fw_state : std_logic_vector(1 downto 0);
    signal ex_rd : std_logic_vector(REGISTER_LENGTH-1 downto 0);
    signal brch_pc : std_logic_vector(COUNTER_LENGTH-1 downto 0);
    signal ex_sctrl, flush_ctrl : std_logic;
    signal fsm_state : std_logic_vector(1 downto 0);
    signal fsm_sctrl : std_logic;

    signal wb_rd : std_logic_vector(REGISTER_LENGTH-1 downto 0);
    signal wb_rd_ptr : std_logic_vector(ADDRESS_LENGTH-1 downto 0);
    signal wb_wback : std_logic;
    signal wb_pc : std_logic_vector(COUNTER_LENGTH-1 downto 0);
    signal wb_state : std_logic_vector(1 downto 0);
    signal wb_sctrl : std_logic;

    function slv_to_str(v : std_logic_vector) return string is
        variable s : string(1 to v'length);
        variable n : integer := 1;
    begin
        for i in v'high downto v'low loop
            case v(i) is
                when '1' => s(n) := '1';
                when '0' => s(n) := '0';
                when others => s(n) := 'X';
            end case;
            n := n + 1;
        end loop;
        return s;
    end function;

    function str_to_slv(str : string) return std_logic_vector is
        variable v : std_logic_vector(str'length-1 downto 0);
    begin
        for i in 1 to str'length loop
            if str(i) = '1' then
                v(str'length-i) := '1';
            else
                v(str'length-i) := '0';
            end if;
        end loop;
        return v;
    end function;

    function reg_word(
        file_bits : std_logic_vector;
        index     : integer
    ) return std_logic_vector is
    begin
        return file_bits((index+1)*REGISTER_LENGTH-1 downto index*REGISTER_LENGTH);
    end function;

    -- Pack assembled 25-bit lines into the instruction-memory image.
    impure function load_instr(path : string)
        return std_logic_vector is
        file f_in : text;
        variable status : file_open_status;
        variable L : line;
        variable str : string(1 to INSTRUCTION_LENGTH);
        variable mem : std_logic_vector(work.numeric_var.FILE_SIZE-1 downto 0) := (others => '0');
        variable idx, n_instr : integer := 0;
    begin
        file_open(status, f_in, path, read_mode);
        if status /= open_ok then
            report "ERROR: cannot open " & path severity failure;
        end if;

        while not endfile(f_in) loop
            readline(f_in, L);
            if L'length = 0 then
                next;
            end if;
            read(L, str);
            if idx + INSTRUCTION_LENGTH > mem'length then
                report "ERROR: " & path & " exceeds instruction memory" severity failure;
            end if;
            mem(idx+INSTRUCTION_LENGTH-1 downto idx) := str_to_slv(str);
            idx := idx + INSTRUCTION_LENGTH;
            n_instr := n_instr + 1;
        end loop;
        file_close(f_in);
        report "Loaded " & integer'image(n_instr) & " instructions from " & path severity note;
        return mem;
    end function;

    impure function dump_regs(
        path : string;
        regs : std_logic_vector
    ) return boolean is
        file f_out : text;
        variable status : file_open_status;
        variable L : line;
    begin
        file_open(status, f_out, path, write_mode);
        if status /= open_ok then
            return false;
        end if;
        for i in 0 to NUM_REGS-1 loop
            write(L, slv_to_str(reg_word(regs, i)));
            writeline(f_out, L);
        end loop;
        file_close(f_out);
        return true;
    end function;

    impure function dump_btb(
        path : string;
        btb  : std_logic_vector
    ) return boolean is
        file f_out : text;
        variable status : file_open_status;
        variable L : line;
        variable bit_index : integer := 0;
    begin
        file_open(status, f_out, path, write_mode);
        if status /= open_ok then
            return false;
        end if;
        for i in 0 to (2**COUNTER_LENGTH)-1 loop
            write(L, std_logic'image(btb(bit_index))(2));
            write(L, slv_to_str(btb(bit_index+COUNTER_LENGTH downto bit_index+1)));
            writeline(f_out, L);
            bit_index := bit_index + (1+COUNTER_LENGTH);
        end loop;
        file_close(f_out);
        return true;
    end function;

    impure function dump_state(
        path  : string;
        state : std_logic_vector
    ) return boolean is
        file f_out : text;
        variable status : file_open_status;
        variable L : line;
        variable bit_index : integer := 0;
    begin
        file_open(status, f_out, path, write_mode);
        if status /= open_ok then
            return false;
        end if;
        for i in 0 to (2**COUNTER_LENGTH)-1 loop
            write(L, std_logic'image(state(bit_index))(2));
            write(L, slv_to_str(state(bit_index+2 downto bit_index+1)));
            writeline(f_out, L);
            bit_index := bit_index + 3;
        end loop;
        file_close(f_out);
        return true;
    end function;
begin
    UUT : entity work.Multimedia_Processor_Unit
        port map (
            clk => clk,
            enable => enable,
            reset_bar => reset_bar,
            in_Ifile => in_file,
            out_Tbuffer => out_Tbuffer,
            out_Sbuffer => out_Sbuffer,
            out_Rfile => out_file,
            pc_current_i => pc_current,
            pc_next_i => pc_next,
            if_pc_i => if_pc,
            if_instruc_i => if_instruc,
            id_pctrl_i => id_pctrl,
            iff_target_i => iff_target,
            ifd_target_i => ifd_target,
            id_pc_i => id_pc,
            id_instruc_i => id_instruc,
            id_opcode_i => id_opcode,
            id_rs3_ptr_i => id_rs3_ptr,
            id_rs2_ptr_i => id_rs2_ptr,
            id_rs1_ptr_i => id_rs1_ptr,
            id_rd_ptr_i => id_rd_ptr,
            id_immed_i => id_immed,
            read_sel_i => read_sel,
            id_wback_i => id_wback,
            id_bctrl_i => id_bctrl,
            id_jump_i => id_jump,
            id_target_i => id_target,
            id_tctrl_i => id_tctrl,
            id_state_i => id_state,
            id_rs3_i => id_rs3,
            id_rs2_i => id_rs2,
            id_rs1_i => id_rs1,
            ex_pc_i => ex_pc,
            ex_opcode_i => ex_opcode,
            ex_rs3_i => ex_rs3,
            ex_rs2_i => ex_rs2,
            ex_rs1_i => ex_rs1,
            ex_immed_i => ex_immed,
            ex_rd_ptr_i => ex_rd_ptr,
            ex_rs3_ptr_i => ex_rs3_ptr,
            ex_rs2_ptr_i => ex_rs2_ptr,
            ex_rs1_ptr_i => ex_rs1_ptr,
            ex_target_i => ex_target,
            ex_state_i => ex_state,
            ex_wback_i => ex_wback,
            ex_pctrl_i => ex_pctrl,
            ex_bctrl_i => ex_bctrl,
            fw_rs3_i => fw_rs3,
            fw_rs2_i => fw_rs2,
            fw_rs1_i => fw_rs1,
            fw_state_i => fw_state,
            ex_rd_i => ex_rd,
            brch_pc_i => brch_pc,
            ex_sctrl_i => ex_sctrl,
            flush_ctrl_i => flush_ctrl,
            fsm_state_i => fsm_state,
            fsm_sctrl_i => fsm_sctrl,
            wb_rd_i => wb_rd,
            wb_rd_ptr_i => wb_rd_ptr,
            wb_wback_i => wb_wback,
            wb_pc_i => wb_pc,
            wb_sctrl_i => wb_sctrl,
            wb_state_i => wb_state
        );

    clk <= not clk after PERIOD/2;

    stim : process
        variable dumped : boolean;
    begin
        in_file <= load_instr(INSTR_PATH);

        reset_bar <= '0';
        wait until rising_edge(clk);
        wait until rising_edge(clk);
        reset_bar <= '1';

        for i in 1 to RUN_CYCLES loop
            wait until rising_edge(clk);
        end loop;

        dumped := dump_regs(REG_DUMP, out_file)
            and dump_btb(BTB_DUMP, out_Tbuffer)
            and dump_state(STATE_DUMP, out_Sbuffer);
        if not dumped then
            report "ERROR: failed to write debug dumps" severity failure;
        end if;

        report "Multimedia_Processor_Unit_tb: dumped register file" severity note;
        wait;
    end process;
end architecture;
