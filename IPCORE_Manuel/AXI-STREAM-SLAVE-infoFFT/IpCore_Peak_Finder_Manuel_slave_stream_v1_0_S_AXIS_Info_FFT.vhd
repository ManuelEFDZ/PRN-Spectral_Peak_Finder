library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity IpCore_Peak_Finder_Manuel_slave_stream_v1_0_S_AXIS_Info_FFT is
	generic (

		C_S_AXIS_TDATA_WIDTH	: integer	:= 32
	);
	port (
		-- Users to add ports here
        parte_real : out signed (15 downto 0);
        parte_imaginaria : out signed(15 downto 0);
        dato_valid: out std_logic;
		-- User ports ends

		-- AXI4Stream sink: Clock
		S_AXIS_ACLK	: in std_logic;
		-- AXI4Stream sink: Reset
		S_AXIS_ARESETN	: in std_logic;
		-- Ready to accept data in
		S_AXIS_TREADY	: out std_logic;
		-- Data in
		S_AXIS_TDATA	: in std_logic_vector(C_S_AXIS_TDATA_WIDTH-1 downto 0);
		-- Byte qualifier
		S_AXIS_TLAST	: in std_logic;
		-- Data is in valid
		S_AXIS_TVALID	: in std_logic
	);
end IpCore_Peak_Finder_Manuel_slave_stream_v1_0_S_AXIS_Info_FFT;

architecture arch_imp of IpCore_Peak_Finder_Manuel_slave_stream_v1_0_S_AXIS_Info_FFT is

signal s_parte_real: signed(15 downto 0);   ---- los primeros 16 bits 
signal s_parte_imaginaria : signed(15 downto 0); ---los segundos 16 bits
signal s_dato_valid: std_logic;

begin

process(S_AXIS_ACLK) 
begin 
        if rising_edge(S_AXIS_ACLK) then 
            if S_AXIS_ARESETN = '0' then 
                s_parte_real<=(others=>'0');
                s_parte_imaginaria<=(others=>'0');
                s_dato_valid<= '0';
            else

                    if S_AXIS_TVALID = '1' then 
                       s_parte_real<=  signed(S_AXIS_TDATA(15 downto 0));
                       s_parte_imaginaria <= signed(S_AXIS_TDATA(31 downto 16));
                       s_dato_valid<= '1';
                    else
                      s_dato_valid<= '0';
                    end if;
            end if;
        end if;
end process; 
parte_real<= s_parte_real;
parte_imaginaria<= s_parte_imaginaria; 
S_AXIS_TREADY<=S_AXIS_TVALID;
dato_valid<= s_dato_valid;
end arch_imp;
 
 --ready to upload
