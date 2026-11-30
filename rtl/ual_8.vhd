
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity ual_8 is
    port (
        clk    : in  std_logic;                    -- System clock
        reset  : in  std_logic;                    -- Asynchronous reset (active low)
        start  : in  std_logic;                    -- Starts the computation command
        A      : in  std_logic_vector(7 downto 0); -- First operand
        B      : in  std_logic_vector(7 downto 0); -- Second operand
        OP     : in  std_logic_vector(3 downto 0); -- Operation code (16 possible values)
        RESULT : out std_logic_vector(7 downto 0); -- Main result
        Z      : out std_logic;                    -- Flag: Zero (Z=1 if RESULT=0)
        N      : out std_logic;                    -- Flag: Negative (N=1 if MSB(RESULT)=1)
        C      : out std_logic;                    -- Flag: Carry out
        V      : out std_logic;                    -- Flag: Overflow
        done   : out std_logic                     -- End-of-operation signal
    );
end ual_8;

architecture comportementale of ual_8 is

    -- Components
    component addsub_8
        port (
            A   : in  std_logic_vector(7 downto 0);
            B   : in  std_logic_vector(7 downto 0);
            sub : in  std_logic;
            S   : out std_logic_vector(7 downto 0);
            C   : out std_logic;
            V   : out std_logic
        );
    end component;

    component shifter_8
        port (
            A  : in  std_logic_vector(7 downto 0);
            OP : in  std_logic_vector(1 downto 0);
            S  : out std_logic_vector(7 downto 0);
            C  : out std_logic
        );
    end component;

    component logic_8
        port (
            A  : in  std_logic_vector(7 downto 0);
            B  : in  std_logic_vector(7 downto 0);
            OP : in  std_logic_vector(1 downto 0);
            S  : out std_logic_vector(7 downto 0)
        );
    end component;

    component mult_shift_add
        port (
            clk   : in  std_logic;
            reset : in  std_logic;
            start : in  std_logic;
            A_in  : in  std_logic_vector(7 downto 0);
            B_in  : in  std_logic_vector(7 downto 0);
            R_out : out std_logic_vector(15 downto 0);
            done  : out std_logic
        );
    end component;

    component sqrt16
        port (
            clk   : in  std_logic;
            reset : in  std_logic;
            start : in  std_logic;
            X_in  : in  std_logic_vector(15 downto 0);
            R_out : out std_logic_vector(7 downto 0);
            done  : out std_logic
        );
    end component;

    -- Internal combinational signals
    signal add_S   : std_logic_vector(7 downto 0);
    signal add_C   : std_logic;
    signal add_V   : std_logic;
    signal sub_S   : std_logic_vector(7 downto 0);
    signal sub_C   : std_logic;
    signal sub_V   : std_logic;
    signal shl_S   : std_logic_vector(7 downto 0);
    signal shl_C   : std_logic;
    signal shr_S   : std_logic_vector(7 downto 0);
    signal shr_C   : std_logic;
    signal sar_S   : std_logic_vector(7 downto 0);
    signal sar_C   : std_logic;
    signal rol_S   : std_logic_vector(7 downto 0);
    signal rol_C   : std_logic;
    signal and_S   : std_logic_vector(7 downto 0);
    signal or_S    : std_logic_vector(7 downto 0);
    signal xor_S   : std_logic_vector(7 downto 0);
    signal not_S   : std_logic_vector(7 downto 0);

    -- Sequential signals
    signal mult_R  : std_logic_vector(15 downto 0);
    signal mult_done : std_logic;
    signal mult_start : std_logic;

    signal sqrt_R  : std_logic_vector(7 downto 0);
    signal sqrt_done : std_logic;
    signal sqrt_start : std_logic;
    signal sqrt_X  : std_logic_vector(15 downto 0);

    -- FSM
    type etat_type is (IDLE, RUN_COMB, RUN_MUL, RUN_SQRT, DONE_STATE);
    signal etat : etat_type;

    -- Output registers
    signal res_reg : std_logic_vector(7 downto 0);
    signal Z_reg   : std_logic;
    signal N_reg   : std_logic;
    signal C_reg   : std_logic;
    signal V_reg   : std_logic;

begin

    -- addsub instance (ADD)
    U_ADD : addsub_8
        port map (A => A, B => B, sub => '0',
                  S => add_S, C => add_C, V => add_V);

    -- addsub instance (SUB)
    U_SUB : addsub_8
        port map (A => A, B => B, sub => '1',
                  S => sub_S, C => sub_C, V => sub_V);

    -- shifter instance (SHL)
    U_SHL : shifter_8
        port map (A => A, OP => "00", S => shl_S, C => shl_C);

    -- shifter instance (SHR)
    U_SHR : shifter_8
        port map (A => A, OP => "01", S => shr_S, C => shr_C);

    -- shifter instance (SAR)
    U_SAR : shifter_8
        port map (A => A, OP => "10", S => sar_S, C => sar_C);

    -- shifter instance (ROL)
    U_ROL : shifter_8
        port map (A => A, OP => "11", S => rol_S, C => rol_C);

    -- logic instance (AND)
    U_AND : logic_8
        port map (A => A, B => B, OP => "00", S => and_S);

    -- logic instance (OR)
    U_OR : logic_8
        port map (A => A, B => B, OP => "01", S => or_S);

    -- logic instance (XOR)
    U_XOR : logic_8
        port map (A => A, B => B, OP => "10", S => xor_S);

    -- logic instance (NOT)
    U_NOT : logic_8
        port map (A => A, B => B, OP => "11", S => not_S);

    -- Multiplier instance
    mult_start <= start when (OP = "1010" and etat = IDLE) else '0';
    U_MULT : mult_shift_add
        port map (
            clk   => clk,
            reset => reset,
            start => mult_start,
            A_in  => A,
            B_in  => B,
            R_out => mult_R,
            done  => mult_done
        );

    -- sqrt instance
    sqrt_X    <= x"00" & A;
    sqrt_start <= start when (OP = "1011" and etat = IDLE) else '0';
    U_SQRT : sqrt16
        port map (
            clk   => clk,
            reset => reset,
            start => sqrt_start,
            X_in  => sqrt_X,
            R_out => sqrt_R,
            done  => sqrt_done
        );

    -- Outputs
    RESULT <= res_reg;
    Z      <= Z_reg;
    N      <= N_reg;
    C      <= C_reg;
    V      <= V_reg;

    -- ALU FSM handling the latencies
    process(clk, reset)
    begin
        if reset = '0' then
            etat    <= IDLE;
            done    <= '0';
            res_reg <= (others => '0');
            Z_reg   <= '0';
            N_reg   <= '0';
            C_reg   <= '0';
            V_reg   <= '0';

        elsif rising_edge(clk) then
            case etat is

                when IDLE =>
                    -- Idle state waiting for a command
                    done <= '0';
                    if start = '1' then
                        case OP is
                            when "1010" => etat <= RUN_MUL;   -- Long mode: multiplication (8 cycles)
                            when "1011" => etat <= RUN_SQRT;  -- Long mode: square root (n cycles)
                            when others => etat <= RUN_COMB;  -- Direct mode: single-step combinational operations
                        end case;
                    end if;

                when RUN_COMB =>
                    -- Immediate selection (combinational)
                    case OP is
                        when "0000" => -- OP_ADD
                            res_reg <= add_S;
                            C_reg   <= add_C; V_reg <= add_V;
                        when "0001" => -- OP_SUB
                            res_reg <= sub_S;
                            -- Invert sub_C: adder "not borrow" to borrow carry convention
                            C_reg   <= not sub_C; V_reg <= sub_V;
                        when "0010" => -- OP_AND
                            res_reg <= and_S;
                            C_reg <= '0'; V_reg <= '0';
                        when "0011" => -- OP_OR
                            res_reg <= or_S;
                            C_reg <= '0'; V_reg <= '0';
                        when "0100" => -- OP_XOR
                            res_reg <= xor_S;
                            C_reg <= '0'; V_reg <= '0';
                        when "0101" => -- OP_NOT
                            res_reg <= not_S;
                            C_reg <= '0'; V_reg <= '0';
                        when "0110" => -- OP_SHL (Shift Left)
                            res_reg <= shl_S;
                            C_reg <= shl_C; V_reg <= '0';
                        when "0111" => -- OP_SHR (Shift Right)
                            res_reg <= shr_S;
                            C_reg <= shr_C; V_reg <= '0';
                        when "1000" => -- OP_SAR (Shift Arithmetic Right)
                            res_reg <= sar_S;
                            C_reg <= sar_C; V_reg <= '0';
                        when "1001" => -- OP_ROL (Rotate Left)
                            res_reg <= rol_S;
                            C_reg <= rol_C; V_reg <= '0';
                        when others => -- NOP or undefined operation
                            res_reg <= (others => '0');
                            C_reg <= '0'; V_reg <= '0';
                    end case;
                    etat <= DONE_STATE;

                when RUN_MUL =>
                    -- Wait for the end of the multiplication from U_MULT
                    if mult_done = '1' then
                        -- Limit the result to 8 bits for the ALU
                        res_reg <= mult_R(7 downto 0);
                        C_reg   <= '0';
                        V_reg   <= '0';
                        etat    <= DONE_STATE;
                    end if;

                when RUN_SQRT =>
                    -- Wait for the end of the square root from U_SQRT
                    if sqrt_done = '1' then
                        res_reg <= sqrt_R;
                        C_reg   <= '0';
                        V_reg   <= '0';
                        etat    <= DONE_STATE;
                    end if;

                when DONE_STATE =>
                    -- Update the negative (N) and zero (Z) flags before looping back
                    N_reg <= res_reg(7);
                    if res_reg = x"00" then
                        Z_reg <= '1';
                    else
                        Z_reg <= '0';
                    end if;
                    done  <= '1'; -- Valid completion signal for the outside
                    if start = '0' then
                        done <= '0';
                        etat <= IDLE;
                    end if;

            end case;
        end if;
    end process;

end comportementale;