library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.numeric_var.all;

entity target_correct is
    port(
        -- Inputs (branch)
        id_pc       : in  std_logic_vector(COUNTER_LENGTH-1 downto 0);
        -- Before: id_immed : in std_logic_vector(IMMEDIATE_LENGTH-1 downto 0);
        -- Learn: the target adder only needs the low PC-width bits of the immediate.
        id_immed    : in  std_logic_vector(COUNTER_LENGTH-1 downto 0);
        ifd_target  : in  std_logic_vector(COUNTER_LENGTH-1 downto 0);
        id_bctrl    : in  std_logic;

        -- Outputs (branch)
        id_target   : out std_logic_vector(COUNTER_LENGTH-1 downto 0);
        id_tctrl    : out std_logic
    );
end entity;

architecture behavior of target_correct is
begin

    ----------------------------------------------------------------
    -- Target Calculation + Correction (Combinational)
    ----------------------------------------------------------------
    target_proc : process(id_pc, id_immed, id_bctrl, ifd_target)
        variable var_target : std_logic_vector(COUNTER_LENGTH-1 downto 0);
    begin
        -- Learn: default-assign every output first, then overwrite; a missing else infers a latch.
        id_target <= (others => '0');
        id_tctrl  <= '0';

        -- Branch active
        if (id_bctrl = '1') then

            -- PC and the sliced immediate are both COUNTER_LENGTH bits.
            var_target := std_logic_vector(signed(id_pc) + signed(id_immed));

            -- Check if correction needed
            if var_target /= ifd_target then
                id_tctrl <= '1';   -- mismatch, correction needed
            end if;

            -- Output computed target
            id_target <= var_target;
        end if;

    end process;

end architecture;
