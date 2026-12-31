library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.numeric_var.all;

entity predictor_tb is
end entity;

architecture behavior of predictor_tb is
    constant PERIOD : time := 10 ns;

    signal id_target : std_logic_vector(COUNTER_LENGTH-1 downto 0) := (others => '0');
    signal id_state  : std_logic_vector(1 downto 0) := "00";
    signal id_jump   : std_logic := '0';
    signal pred_pc   : std_logic_vector(COUNTER_LENGTH-1 downto 0);
    signal id_pctrl  : std_logic;

begin
    dut : entity work.predictor
        port map (
            id_target => id_target,
            id_state  => id_state,
            id_jump   => id_jump,
            pred_pc   => pred_pc,
            id_pctrl  => id_pctrl
        );

    stim : process
    begin
        id_target <= std_logic_vector(to_unsigned(20, COUNTER_LENGTH));

        -- Not taken: state 00/01, not a jump
        id_jump  <= '0';
        id_state <= "00";
        wait for PERIOD;
        assert id_pctrl = '0' report "state 00 should not predict taken" severity error;

        id_state <= "01";
        wait for PERIOD;
        assert id_pctrl = '0' report "state 01 should not predict taken" severity error;

        -- Taken: state 10/11
        id_state <= "10";
        wait for PERIOD;
        assert id_pctrl = '1' report "state 10 should predict taken" severity error;
        assert pred_pc = id_target report "taken predict should drive id_target" severity error;

        id_state <= "11";
        wait for PERIOD;
        assert id_pctrl = '1' report "state 11 should predict taken" severity error;

        -- Jump always taken
        id_jump  <= '1';
        id_state <= "00";
        wait for PERIOD;
        assert id_pctrl = '1' report "jump should predict taken" severity error;
        assert pred_pc = id_target report "jump should drive id_target" severity error;

        report "predictor tests completed" severity note;
        wait;
    end process;

end architecture;
