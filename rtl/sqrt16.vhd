
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity sqrt16 is
    port (
        clk   : in  std_logic;                     -- Global synchronization clock
        reset : in  std_logic;                     -- Reset signal (active low)
        start : in  std_logic;                     -- Computation start pulse
        X_in  : in  std_logic_vector(15 downto 0); -- Input value (16 bits)
        R_out : out std_logic_vector(7 downto 0);  -- Square root result (8 bits max since sqrt(65535)=255)
        done  : out std_logic                      -- Indicates that the iterations are complete
    );
end sqrt16;

architecture comportementale of sqrt16 is

    -- States of the iterative process
    type etat_type is (IDLE, COMPUTE, FINISH, WAIT_LOW);
    signal etat : etat_type;

    -- Internal working signals
    signal X_reg : std_logic_vector(16 downto 0); -- X vector
    signal Z_reg : std_logic_vector(16 downto 0); -- Register progressively accumulating the approximation of the result
    signal V_reg : std_logic_vector(16 downto 0); -- Test variable
    signal cpt   : integer range 0 to 7;  -- Counter (8 iterations)
    signal R_reg : std_logic_vector(7 downto 0); -- Result storage

    -- Combinational signals

    signal ZpV_s    : std_logic_vector(16 downto 0);
    signal c_ZpV    : std_logic_vector(17 downto 0);
    
    signal XmZpV_s  : std_logic_vector(16 downto 0);
    signal c_XmZpV  : std_logic_vector(17 downto 0);
    
    signal ZpVpV_s  : std_logic_vector(16 downto 0);
    signal c_ZpVpV  : std_logic_vector(17 downto 0);
    
    signal ZpVm_V_s : std_logic_vector(16 downto 0);
    signal c_ZpVm_V : std_logic_vector(17 downto 0);

begin

    -- Continuous assignment of the output port from the storage register
    R_out <= R_reg;

    -- Additions and subtractions using for loops in a combinational process (variables hold the carry)
    process(X_reg, Z_reg, V_reg)
        variable v_ZpV_s    : std_logic_vector(16 downto 0);
        variable v_c_ZpV    : std_logic;
        
        variable v_XmZpV_s  : std_logic_vector(16 downto 0);
        variable v_c_XmZpV  : std_logic;
        
        variable v_ZpVpV_s  : std_logic_vector(16 downto 0);
        variable v_c_ZpVpV  : std_logic;
        
        variable v_ZpVm_V_s : std_logic_vector(16 downto 0);
        variable v_c_ZpVm_V : std_logic;
    begin
        v_c_ZpV    := '0';
        v_c_XmZpV  := '1'; -- Subtraction (+1)
        v_c_ZpVpV  := '0';
        v_c_ZpVm_V := '1'; -- Subtraction (+1)

        for i in 0 to 16 loop
            -- 1) Z_tmp = Z_reg + V_reg
            v_ZpV_s(i) := Z_reg(i) xor V_reg(i) xor v_c_ZpV;
            v_c_ZpV    := (Z_reg(i) and V_reg(i)) or (v_c_ZpV and (Z_reg(i) xor V_reg(i)));

            -- 2) X_reg - Z_tmp (ZpV_s). X_reg + (not ZpV_s) + 1
            v_XmZpV_s(i) := X_reg(i) xor (not v_ZpV_s(i)) xor v_c_XmZpV;
            v_c_XmZpV    := (X_reg(i) and (not v_ZpV_s(i))) or (v_c_XmZpV and (X_reg(i) xor (not v_ZpV_s(i))));

            -- 3) Z_tmp (ZpV_s) + V_reg
            v_ZpVpV_s(i) := v_ZpV_s(i) xor V_reg(i) xor v_c_ZpVpV;
            v_c_ZpVpV    := (v_ZpV_s(i) and V_reg(i)) or (v_c_ZpVpV and (v_ZpV_s(i) xor V_reg(i)));

            -- 4) Z_tmp (ZpV_s) - V_reg. ZpV_s + (not V_reg) + 1
            v_ZpVm_V_s(i) := v_ZpV_s(i) xor (not V_reg(i)) xor v_c_ZpVm_V;
            v_c_ZpVm_V    := (v_ZpV_s(i) and (not V_reg(i))) or (v_c_ZpVm_V and (v_ZpV_s(i) xor (not V_reg(i))));
        end loop;

        -- Assignment to the combinational signals
        ZpV_s    <= v_ZpV_s;
        c_ZpV(17) <= v_c_ZpV;
        
        XmZpV_s  <= v_XmZpV_s;
        c_XmZpV(17) <= v_c_XmZpV;
        
        ZpVpV_s  <= v_ZpVpV_s;
        c_ZpVpV(17) <= v_c_ZpVpV;
        
        ZpVm_V_s <= v_ZpVm_V_s;
        c_ZpVm_V(17) <= v_c_ZpVm_V;
    end process;

    -- Main sequencer of the hardware block
    process(clk, reset)
    begin
        if reset = '0' then
            -- Global cleanup of the FSM and registers
            etat  <= IDLE;
            done  <= '0';
            R_reg <= (others => '0');
            X_reg <= (others => '0');
            Z_reg <= (others => '0');
            V_reg <= (others => '0');
            cpt   <= 0;

        elsif rising_edge(clk) then
            case etat is

                when IDLE =>
                    -- Wait for the command from the ALU (via the start signal)
                    done <= '0';
                    if start = '1' then
                        -- Initialize the square root variables (odd-series subtraction method or similar)
                        X_reg <= '0' & X_in;                     -- Load the input (17 bits)
                        V_reg <= "00100000000000000";            -- Highest test bit: 16384 = 2^14
                        Z_reg <= (others => '0');                -- Initialize to zero
                        cpt   <= 0;
                        etat  <= COMPUTE;                        -- Move to the computation state
                    end if;

                when COMPUTE =>
                    -- Main iterative computation (8 loops)
                    
                    -- If X_reg >= ZpV_s (no borrow on the global carry)
                    if c_XmZpV(17) = '1' then
                        -- Subtract and update Z to accumulate
                        X_reg <= XmZpV_s;
                        -- Z <= (Z+V+V) >> 1
                        Z_reg <= '0' & ZpVpV_s(16 downto 1);
                    else
                        -- Otherwise, shift Z without positive accumulation
                        -- Z <= (Z+V-V) >> 1
                        Z_reg <= '0' & ZpVm_V_s(16 downto 1);
                    end if;
                    
                    -- The sliding test bit V is divided by 4 at each iteration (shift >> 2)
                    V_reg <= "00" & V_reg(16 downto 2);
                    
                    if cpt = 7 then
                        etat <= FINISH; -- Check that all 8 passes have run
                    else
                        cpt <= cpt + 1;
                    end if;

                when FINISH =>
                    -- Commit the result to the output register (the 8 bits of the final Z_reg)
                    R_reg <= std_logic_vector(Z_reg(7 downto 0));
                    done  <= '1';     -- Notify the ALU
                    etat  <= WAIT_LOW;

                when WAIT_LOW =>
                    -- Safety: wait for the parent sequencer to release start
                    if start = '0' then
                        done <= '0';
                        etat <= IDLE;
                    end if;

            end case;
        end if;
    end process;

end comportementale;