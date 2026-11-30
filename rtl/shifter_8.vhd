
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity shifter_8 is
    port (
        A   : in  std_logic_vector(7 downto 0); -- Data to shift (8 bits)
        OP  : in  std_logic_vector(1 downto 0); -- Shift command
        S   : out std_logic_vector(7 downto 0); -- Shifted result
        C   : out std_logic                     -- Carry out: the shifted-out bit
    );
end shifter_8;

architecture comportementale of shifter_8 is
begin
    process(A, OP)
    begin
        case OP is
            when "00" =>              -- SHL: logical shift left (inserts a '0')
                S <= A(6 downto 0) & '0';
                C <= A(7);            -- Most significant bit out
            when "01" =>              -- SHR: logical shift right (inserts a '0')
                S <= '0' & A(7 downto 1);
                C <= A(0);            -- Least significant bit out
            when "10" =>              -- SAR: arithmetic shift right (sign extension)
                S <= A(7) & A(7 downto 1);
                C <= A(0);            -- Least significant bit out
            when others =>            -- ROL: rotate left (the MSB wraps to the LSB)
                S <= A(6 downto 0) & A(7);
                C <= A(7);            -- Bit copied into the carry
        end case;
    end process;
end comportementale;