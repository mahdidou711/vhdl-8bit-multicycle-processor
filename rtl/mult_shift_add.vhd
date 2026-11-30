
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity mult_shift_add is
    port (
        clk   : in  std_logic;                    -- System clock
        reset : in  std_logic;                    -- Asynchronous reset (active low)
        start : in  std_logic;                    -- Multiplication start signal
        A_in  : in  std_logic_vector(7 downto 0); -- Multiplicand (8 bits)
        B_in  : in  std_logic_vector(7 downto 0); -- Multiplier (8 bits)
        R_out : out std_logic_vector(15 downto 0);-- Multiplication result (16 bits)
        done  : out std_logic                     -- Completion flag: the result is ready
    );
end mult_shift_add;

architecture comportementale of mult_shift_add is

    type etat_type is (IDLE, CALC, WAIT_LOW); 
    -- IDLE: wait for the start signal
    -- CALC: add/shift loop over 8 cycles
    -- WAIT_LOW: wait for start to return to '0'
    signal etat  : etat_type;

    -- Internal working registers
    signal A_reg : std_logic_vector(7 downto 0)  := (others => '0'); -- Operand A register
    signal B_reg : std_logic_vector(7 downto 0)  := (others => '0'); -- Operand B register and shifter
    signal R_reg : std_logic_vector(15 downto 0) := (others => '0'); -- Result accumulator
    signal i_reg : integer range 0 to 8 := 0; -- Iteration counter

    -- Internal adder signals
    signal add_A : std_logic_vector(7 downto 0);
    signal add_B : std_logic_vector(7 downto 0);
    signal add_S : std_logic_vector(7 downto 0);
    signal C     : std_logic_vector(8 downto 0);

    signal concat17_comb : std_logic_vector(16 downto 0);

begin

    R_out <= R_reg;

    -- Adder input routing
    add_A <= R_reg(15 downto 8);
    add_B <= A_reg when B_reg(0) = '1' else (others => '0');

    -- 8-bit adder
    process(add_A, add_B)
        variable c_var : std_logic;
    begin
        c_var := '0'; -- Carry in
        for i in 0 to 7 loop
            add_S(i) <= add_A(i) xor add_B(i) xor c_var;
            c_var    := (add_A(i) and add_B(i)) or (c_var and (add_A(i) xor add_B(i)));
        end loop;
        C(8) <= c_var; -- Final carry out
    end process;

    -- Concatenation of the new sum
    concat17_comb <= C(8) & add_S & R_reg(7 downto 0);

    process(clk, reset)
    begin
        if reset = '0' then
            -- Reset of the FSM and registers
            etat  <= IDLE;
            A_reg <= (others => '0');
            B_reg <= (others => '0');
            R_reg <= (others => '0');
            i_reg <= 0;
            done  <= '0';

        elsif rising_edge(clk) then
            case etat is

                when IDLE =>
                    done <= '0';          
                    if start = '1' then
                        -- Load the operands and start the computation
                        A_reg <= A_in;
                        B_reg <= B_in;
                        R_reg <= (others => '0');
                        i_reg <= 0;
                        etat  <= CALC;
                    end if;

                when CALC =>
                    
                    -- Logical right shift of the combinational result
                    R_reg <= concat17_comb(16 downto 1);
                    
                    -- Shift operand B for the next iteration
                    B_reg <= '0' & B_reg(7 downto 1);
                    
                    -- End condition check
                    if i_reg = 7 then
                        done <= '1';      -- Signal that the computation is complete
                        etat <= WAIT_LOW; -- Move to the wait state
                    else
                        i_reg <= i_reg + 1;
                    end if;

                when WAIT_LOW =>
                    if start = '0' then
                        done <= '0';
                        etat <= IDLE;
                    end if;

            end case;
        end if;
    end process;

end comportementale;