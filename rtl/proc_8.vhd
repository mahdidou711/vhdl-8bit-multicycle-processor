
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;  

entity proc_8 is
    port (
        clk   : in  std_logic;                    -- Processor clock, provided by the instantiating module
        reset : in  std_logic;                    -- Asynchronous reset, active '0'
        -- Output ports for on-board observation
        R_out : out std_logic_vector(7 downto 0); -- Result register -> LEDR(7:0)
        Z_out : out std_logic;                    -- Zero flag        -> LEDG(0)
        N_out : out std_logic;                    -- Negative flag    -> LEDG(1)
        C_out : out std_logic;                    -- Carry flag       -> LEDG(2)
        V_out : out std_logic                     -- Overflow flag    -> LEDG(3)
    );
end proc_8;

architecture comportementale of proc_8 is

    
    -- ALU component declaration
    component ual_8
        port (
            clk    : in  std_logic;                    -- Clock shared with the processor
            reset  : in  std_logic;                    -- Reset shared with the processor
            start  : in  std_logic;                    -- Start of an ALU operation
            A      : in  std_logic_vector(7 downto 0); -- Operand A
            B      : in  std_logic_vector(7 downto 0); -- Operand B
            OP     : in  std_logic_vector(3 downto 0); -- Operation code (4 bits)
            RESULT : out std_logic_vector(7 downto 0); -- Operation result
            Z      : out std_logic;                    -- Zero flag
            N      : out std_logic;                    -- Negative flag
            C      : out std_logic;                    -- Carry flag
            V      : out std_logic;                    -- Overflow flag
            done   : out std_logic                     -- Computation complete signal
        );
    end component;

    ------------
    -- Program ROM: 16 words of 8 bits
    -- Encoding: LOAD_A=0x10, LOAD_B=0x11, HALT=0xFF
    -- ALU opcodes: 0x00..0x0B (4 low-order bits)
    ------------
    type rom_type is array(0 to 15) of std_logic_vector(7 downto 0);
    constant ROM : rom_type := (
        0  => x"10",  -- LOAD_A  : load the following immediate into A
        1  => x"19",  -- Immediate: value 25 (0x19)
        2  => x"11",  -- LOAD_B  : load the following immediate into B
        3  => x"07",  -- Immediate: value 7 (0x07)
        4  => x"00",  -- ADD     : R <- A + B
        5  => x"01",  -- SUB     : R <- A - B
        6  => x"02",  -- AND     : R <- A AND B
        7  => x"03",  -- OR      : R <- A OR B
        8  => x"04",  -- XOR     : R <- A XOR B
        9  => x"06",  -- SHL     : R <- A shifted left by 1 bit
        10 => x"07",  -- SHR     : R <- A logically shifted right by 1 bit
        11 => x"08",  -- SAR     : R <- A arithmetically shifted right by 1 bit
        12 => x"09",  -- ROL     : R <- A rotated left by 1 bit
        13 => x"0A",  -- MUL     : R <- (A x B)[7:0]
        14 => x"0B",  -- SQRT    : R <- integer square root of A
        15 => x"FF"   -- HALT    : stop the processor
    );

    -- Processor internal registers
    signal PC  : integer range 0 to 15 := 0; -- Program counter (ROM address)
    signal IR  : std_logic_vector(7 downto 0) := (others => '0'); -- Current instruction register
    signal A   : std_logic_vector(7 downto 0) := (others => '0'); -- Operand A register
    signal B   : std_logic_vector(7 downto 0) := (others => '0'); -- Operand B register
    signal R   : std_logic_vector(7 downto 0) := (others => '0'); -- Result register

    -- Status flags (updated after each ALU operation)
    signal Z   : std_logic := '0'; -- Zero     : R = 0x00
    signal N   : std_logic := '0'; -- Negative : R(7) = 1
    signal C   : std_logic := '0'; -- Carry    : borrow or shifted-out bit
    signal V   : std_logic := '0'; -- Overflow : signed overflow

     
    -- ALU interface signals
    signal ual_start  : std_logic := '0';                    -- Starts an ALU operation
    signal ual_op     : std_logic_vector(3 downto 0) := (others => '0'); -- Opcode sent to the ALU
    signal ual_result : std_logic_vector(7 downto 0);        -- Result returned by the ALU
    signal ual_Z      : std_logic;                           -- Zero flag returned by the ALU
    signal ual_N      : std_logic;                           -- Negative flag returned by the ALU
    signal ual_C      : std_logic;                           -- Carry flag returned by the ALU
    signal ual_V      : std_logic;                           -- Overflow flag returned by the ALU
    signal ual_done   : std_logic;                           -- '1' when the ALU has finished computing

    -- Control FSM: 7 states
    type etat_type is (FETCH, DECODE, LOAD_IMM, WRITEBACK,
                       WAIT_UAL, CAPTURE, HALT);
    signal etat : etat_type; -- Current state of the control FSM

begin

    -- Observable outputs wired to the internal registers
    R_out <= R; -- Result visible on LEDR(7:0)
    Z_out <= Z; -- Zero flag visible on LEDG(0)
    N_out <= N; -- Negative flag visible on LEDG(1)
    C_out <= C; -- Carry flag visible on LEDG(2)
    V_out <= V; -- Overflow flag visible on LEDG(3)

    -- ALU instantiation
    U_UAL : ual_8
        port map (
            clk    => clk,        -- Common clock
            reset  => reset,      -- Common reset
            start  => ual_start,  -- Driven by the FSM
            A      => A,          -- Operand A from the internal register
            B      => B,          -- Operand B from the internal register
            OP     => ual_op,     -- Opcode loaded from IR by the FSM
            RESULT => ual_result, -- Result captured in CAPTURE
            Z      => ual_Z,      -- Flag captured in CAPTURE
            N      => ual_N,      -- Flag captured in CAPTURE
            C      => ual_C,      -- Flag captured in CAPTURE
            V      => ual_V,      -- Flag captured in CAPTURE
            done   => ual_done    -- Tested in WAIT_UAL
        );

    -- Main process: synchronous control FSM
    process(clk, reset)
    begin

        if reset = '0' then
            -- Initialization of all registers on reset
            PC        <= 0;               -- PC points to instruction 0
            IR        <= (others => '0'); -- No instruction in progress
            A         <= (others => '0'); -- Operand A cleared
            B         <= (others => '0'); -- Operand B cleared
            R         <= (others => '0'); -- Result cleared
            Z         <= '0';             -- Zero flag inactive
            N         <= '0';             -- Negative flag inactive
            C         <= '0';             -- Carry flag inactive
            V         <= '0';             -- Overflow flag inactive
            ual_start <= '0';             -- ALU not started
            ual_op    <= (others => '0'); -- Opcode cleared
            etat      <= FETCH;           -- Start in the fetch phase

        elsif rising_edge(clk) then

            case etat is
                -- FETCH
                
                when FETCH =>
                    IR   <= ROM(PC); -- Read the instruction at address PC
                    PC   <= (PC + 1) mod 16;     -- Increment PC to the next instruction
                    etat <= DECODE;              -- Go to decode

                -- DECODE
                
                when DECODE =>
                    if IR = x"FF" then           -- HALT instruction detected
                        etat <= HALT;
                    elsif IR = x"10" or IR = x"11" then -- LOAD_A or LOAD_B detected
                        etat <= LOAD_IMM;
                    else                         -- ALU opcode (0x00..0x0B)
                        ual_op    <= IR(3 downto 0); -- The 4 low bits are the ALU opcode
                        ual_start <= '1';            -- Start the ALU
                        etat      <= WAIT_UAL;       -- Wait for the computation to finish
                    end if;

                
                -- LOAD_IMM
                
                when LOAD_IMM =>
                    if IR = x"10" then
                        A <= ROM(PC); -- Load the immediate into A
                    else
                        B <= ROM(PC); -- Load the immediate into B
                    end if;
                    PC   <= (PC + 1) mod 16; -- Advance PC past the immediate
                    etat <= FETCH;  -- Resume the fetch cycle

                
                -- WAIT_UAL: wait for the ALU computation to finish
                
                when WAIT_UAL =>
                    if ual_done = '1' then    -- The ALU has finished computing
                        ual_start <= '0';     -- Release the start signal
                        etat      <= CAPTURE; -- Capture the result
                    end if;                   -- Otherwise: keep waiting

                
                -- CAPTURE: read the ALU result and flags

                when CAPTURE =>
                    R    <= ual_result; -- Store the result in R
                    Z    <= ual_Z;      -- Store the Zero flag
                    N    <= ual_N;      -- Store the Negative flag
                    C    <= ual_C;      -- Store the Carry flag
                    V    <= ual_V;      -- Store the Overflow flag
                    etat <= WRITEBACK;  -- Go to the loop-back state

                
                -- WRITEBACK: plain transition to FETCH
                
                when WRITEBACK =>
                    etat <= FETCH; -- Resume the next instruction cycle

                
                -- HALT: terminal state
                
                when HALT =>
                    null; -- No action: the state stays HALT

            end case;
        end if;
    end process;

end comportementale;