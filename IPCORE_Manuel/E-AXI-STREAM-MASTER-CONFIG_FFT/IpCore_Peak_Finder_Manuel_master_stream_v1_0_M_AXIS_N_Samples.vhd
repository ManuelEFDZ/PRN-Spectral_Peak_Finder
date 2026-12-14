library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;




-----esta info se manda antes de empezar la fft 
----antes de estar en start 


entity IpCore_Peak_Finder_Manuel_master_stream_v1_0_M_AXIS_N_Samples is
	generic (
	
		-- Width of S_AXIS address bus. The slave accepts the read and write addresses of width C_M_AXIS_TDATA_WIDTH.
		C_M_AXIS_TDATA_WIDTH_N_SAMPLES		: integer	:= 24
	);
	port (
		-- Users to add ports here

		-- User ports ends
    	Reg_0_Start_Stop: in std_logic;
	    Reg_1_ACK_Finish: in std_logic; ---que viene de la lectura del reg 1
	    numero_muestras_fft : in integer range 0 to 4096;
        registro_escrito : in std_logic;
		-- Global ports
		M_AXIS_ACLK	: in std_logic;
		-- 
		M_AXIS_ARESETN	: in std_logic;
		-- Master Stream Ports. TVALID indicates that the master is driving a valid transfer, A transfer takes place when both TVALID and TREADY are asserted. 
		M_AXIS_TVALID	: out std_logic;
		-- TDATA is the primary payload that is used to provide the data that is passing across the interface from the master.
		M_AXIS_TDATA	: out std_logic_vector(C_M_AXIS_TDATA_WIDTH_N_SAMPLES-1 downto 0);
		-- TSTRB is the byte qualifier that indicates whether the content of the associated byte of TDATA is processed as a data byte or a position byte.
    		-- TREADY indicates that the slave can accept a transfer in the current cycle.
		M_AXIS_TREADY	: in std_logic
	);
end IpCore_Peak_Finder_Manuel_master_stream_v1_0_M_AXIS_N_Samples;

architecture implementation of IpCore_Peak_Finder_Manuel_master_stream_v1_0_M_AXIS_N_Samples is

signal m_tvalid: std_logic:='0';
signal m_tdata:  std_logic_vector(C_M_AXIS_TDATA_WIDTH_N_SAMPLES-1 downto 0):=(others=>'0');
signal mandado : std_logic:='0';
begin
process(M_AXIS_ACLK)
begin 
        if rising_edge(M_AXIS_ACLK) then 
                if M_AXIS_ARESETN = '0' then 
                  m_tvalid<= '0';
                  mandado<= '0';
                  m_tdata<= (others=>'0');
                  
                else
                  
                     
                     if Reg_0_Start_Stop = '0' and M_AXIS_TREADY = '1' and  mandado ='0'  and registro_escrito = '1' then
  
                     
                       if numero_muestras_fft = 32 then 
                       m_tdata(4 downto 0)<= "00101";
                       elsif numero_muestras_fft = 64 then
                       m_tdata(4 downto 0)<= "00110";
                       elsif numero_muestras_fft = 128 then
                       m_tdata(4 downto 0)<= "00111";
                       elsif numero_muestras_fft = 256 then
                       m_tdata(4 downto 0)<= "01000";
                       elsif numero_muestras_fft = 512 then 
                       m_tdata(4 downto 0)<="01001";
                       elsif numero_muestras_fft = 1024 then 
                       m_tdata(4 downto 0)<="01010";
                       elsif numero_muestras_fft = 2048 then 
                       m_tdata(4 downto 0)<="01011";
                       elsif numero_muestras_fft = 4096 then 
                       m_tdata(4 downto 0)<="01100";
                       end if;
                       
                       
                      
                       m_tdata(7 downto 5)<=(others=>'0');
                       m_tdata(8)<= '1';
                       m_tdata(20 downto 9)<="000101010101";
                       m_tdata(23 downto 21)<= "000";
                       mandado<= '1';
                       m_tvalid<= '1';

                     end if;
                     
                     
                     
                     
                    if m_tvalid = '1'and M_AXIS_TREADY = '1' then 
                     m_tvalid <= '0';
                    end if; 
                     
                    if Reg_1_ACK_Finish = '1' then 
                      mandado<= '0';
                     end if;
                     
                 end if; ---del reset
        end if; ---reloj
end process;    
M_AXIS_TVALID<= m_tvalid;
M_AXIS_TDATA<= m_tdata;

end implementation;

--ready to upload
