
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity addsub_8 is
    port (
        A   : in  std_logic_vector(7 downto 0); -- First input operand (8 bits)
        B   : in  std_logic_vector(7 downto 0); -- Second input operand (8 bits)
        sub : in  std_logic;                    -- Command: 0 = addition, 1 = subtraction
        S   : out std_logic_vector(7 downto 0); -- Operation result
        C   : out std_logic;                    -- Carry, or no-borrow indicator
        V   : out std_logic                     -- Signed overflow indicator
    );
end addsub_8;

architecture comportementale of addsub_8 is

begin

    process(A, B, sub)
        variable C_var : std_logic_vector(8 downto 0);
        variable B_eff : std_logic_vector(7 downto 0);
    begin
        -- Initial carry is 1 for subtraction (two's complement), 0 for addition
        C_var(0) := sub;
        
        for i in 0 to 7 loop
            -- Bitwise inversion of B for subtraction (B_eff = B xor sub)
            B_eff(i) := B(i) xor sub;
            
            -- Full-adder sum (S) and carry (C) equations
            S(i) <= A(i) xor B_eff(i) xor C_var(i);
            C_var(i+1) := (A(i) and B_eff(i)) or (C_var(i) and (A(i) xor B_eff(i)));
        end loop;
        
        -- Final carry
        C <= C_var(8);
        
        -- Signed overflow (V): XOR of the last two carries
        V <= C_var(8) xor C_var(7);
    end process;

end comportementale;