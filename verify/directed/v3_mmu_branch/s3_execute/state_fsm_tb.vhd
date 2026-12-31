library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity state_fsm_tb is
end entity;

architecture behavior of state_fsm_tb is

    constant PERIOD : time := 10 ns;

    signal ex_bctrl  : std_logic := '0';
    signal fw_state  : std_logic_vector(1 downto 0) := "00";
    signal ex_sctrl  : std_logic := '0';
    signal fsm_state : std_logic_vector(1 downto 0);
    signal fsm_sctrl : std_logic;

begin

    dut : entity work.state_lookup
        port map (
            ex_bctrl  => ex_bctrl,
            fw_state  => fw_state,
            ex_sctrl  => ex_sctrl,
            fsm_state => fsm_state,
            fsm_sctrl => fsm_sctrl
        );

    stim : process
    begin
        -- TEST 1: state 00, branch taken -> 01
        fw_state <= "00";
        ex_bctrl <= '1';
        ex_sctrl <= '1';
        wait for PERIOD;
        assert fsm_state = "01" and fsm_sctrl = '1'
            report "TEST 1 failed" severity error;

        -- TEST 2: state 01, taken -> 11
        fw_state <= "01";
        ex_sctrl <= '1';
        wait for PERIOD;
        assert fsm_state = "11" and fsm_sctrl = '1'
            report "TEST 2 failed" severity error;

        -- TEST 3: state 01, not taken -> 00
        fw_state <= "01";
        ex_sctrl <= '0';
        wait for PERIOD;
        assert fsm_state = "00" and fsm_sctrl = '1'
            report "TEST 3 failed" severity error;

        -- TEST 4: state 11, mispredict -> 01
        fw_state <= "11";
        ex_sctrl <= '0';
        wait for PERIOD;
        assert fsm_state = "01" and fsm_sctrl = '1'
            report "TEST 4 failed" severity error;

        -- TEST 5: state 11, correct taken -> stay 11
        fw_state <= "11";
        ex_sctrl <= '1';
        wait for PERIOD;
        assert fsm_state = "11" and fsm_sctrl = '0'
            report "TEST 5 failed" severity error;

        -- TEST 6: state 10, taken -> 11
        fw_state <= "10";
        ex_sctrl <= '1';
        wait for PERIOD;
        assert fsm_state = "11" and fsm_sctrl = '1'
            report "TEST 6 failed" severity error;

        -- TEST 7: state 10, not taken -> 00
        fw_state <= "10";
        ex_sctrl <= '0';
        wait for PERIOD;
        assert fsm_state = "00" and fsm_sctrl = '1'
            report "TEST 7 failed" severity error;

        -- TEST 8: not a branch -> hold state
        ex_bctrl <= '0';
        fw_state <= "01";
        ex_sctrl <= '1';
        wait for PERIOD;
        assert fsm_state = "01" and fsm_sctrl = '0'
            report "TEST 8 failed" severity error;

        report "state_lookup tests completed" severity note;
        wait;
    end process;

end architecture;
