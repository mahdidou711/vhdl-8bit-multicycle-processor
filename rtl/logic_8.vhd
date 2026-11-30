
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity logic_8 is
    port (
        A  : in  std_logic_vector(7 downto 0); -- First 8-bit operand
        B  : in  std_logic_vector(7 downto 0); -- Second 8-bit operand
        OP : in  std_logic_vector(1 downto 0); -- Logic operation select
        S  : out std_logic_vector(7 downto 0)  -- Result
    );
end logic_8;

architecture comportementale of logic_8 is
begin
    process(A, B, OP)
    begin
        case OP is
            when "00"   => S <= A and B; -- AND operation
            when "01"   => S <= A or  B; -- OR operation
            when "10"   => S <= A xor B; -- Exclusive OR operation
            when others => S <= not A;   -- NOT operation
        end case;
    end process;
end comportementale;