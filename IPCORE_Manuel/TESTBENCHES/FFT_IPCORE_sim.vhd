


library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.numeric_std.all;

entity FFT_IPCORE_sim is
end FFT_IPCORE_sim;

architecture Behavioral of FFT_IPCORE_sim is

--------GENERAL--------
signal clk_period : time := 10 ns;
signal ACLK_100MHz : std_logic:= '0';
signal RESETN : std_logic:= '0';
signal startDSP: std_logic:= '0';
--------AXI_LITE--------
----in
signal s_axi_lite_regs_awaddr  : std_logic_vector(6 downto 0):= (others=>'0');
signal s_axi_lite_regs_awprot  : std_logic_vector(2 downto 0):= (others=>'0');
signal s_axi_lite_regs_awvalid : std_logic:= '0';
signal s_axi_lite_regs_wdata   : std_logic_vector(31 downto 0):= (others=>'0');
signal s_axi_lite_regs_wstrb   : std_logic_vector(3 downto 0):= (others=>'0');
signal s_axi_lite_regs_wvalid  : std_logic:='0';
signal s_axi_lite_regs_bready  : std_logic:='0';
signal s_axi_lite_regs_araddr  : std_logic_vector(6 downto 0):= (others=>'0');
signal s_axi_lite_regs_arprot  : std_logic_vector(2 downto 0):= (others=>'0');
signal s_axi_lite_regs_arvalid : std_logic:='0';
signal s_axi_lite_regs_rready  : std_logic:='0';
---out
signal s_axi_lite_regs_awready: std_logic;
signal s_axi_lite_regs_wready: std_logic;
signal s_axi_lite_regs_bresp: std_logic_vector(1 downto 0);
signal s_axi_lite_regs_bvalid: std_logic;
signal s_axi_lite_regs_arready: std_logic;
signal s_axi_lite_regs_rdata : std_logic_vector(31 downto 0);
signal s_axi_lite_regs_rresp: std_logic_vector(1 downto 0);
signal s_axi_lite_regs_rvalid: std_logic;

----S_AXIS_FFT
--in
signal s_axis_data_tdata :  STD_LOGIC_VECTOR ( 31 downto 0 ):= (others=>'0');
signal s_axis_data_tlast :  STD_LOGIC:='0';
signal s_axis_data_tvalid :  STD_LOGIC:='0';
--out
signal s_axis_data_tready :  STD_LOGIC;

----AXIS_ADD_NOISE  MASTER-------
--in
signal s_m_axis_noise_tready : STD_LOGIC:='0';
--out
signal s_m_axis_noise_tdata :  STD_LOGIC_VECTOR ( 31 downto 0 );
signal s_m_axis_noise_tlast :  STD_LOGIC;
signal s_m_axis_noise_tvalid : STD_LOGIC;


 --------------------------- INFO OF THE  IDEAL SINC 
  ---- this info was done with python
type real_info_square_Hz is array (0 to 1023) of integer;
type imaginary_info_square_Hz is array (0 to 1023) of integer;

constant real_sinc : real_info_square_Hz := (
    0 to 495    => 0,
    496 to 527  => 16384,
    528 to 1023 => 0
);

constant imaginary_sinc : imaginary_info_square_Hz := (
    others => 0
);
 


 
 
 
 



begin

test_bench_ipcorewithFFT: entity work.FFT_IPCORE_wrapper
            port map(
            aclk_100MHz=>ACLK_100MHz,
            RESETN =>RESETN,
            --AXIS_FFT_SLAVE
            s_axis_data_tdata => s_axis_data_tdata ,
            s_axis_data_tlast => s_axis_data_tlast ,
            s_axis_data_tvalid=> s_axis_data_tvalid,                       
            s_axis_data_tready=> s_axis_data_tready,
            
            ----AXI_LITE
            AXI_Lite_Regs_araddr  =>s_AXI_Lite_Regs_araddr,
            AXI_Lite_Regs_arprot  =>s_AXI_Lite_Regs_arprot,
            AXI_Lite_Regs_arready =>s_AXI_Lite_Regs_arready,
            AXI_Lite_Regs_arvalid =>s_AXI_Lite_Regs_arvalid,
            AXI_Lite_Regs_awaddr  =>s_AXI_Lite_Regs_awaddr,
            AXI_Lite_Regs_awprot  =>s_AXI_Lite_Regs_awprot ,
            AXI_Lite_Regs_awready =>s_AXI_Lite_Regs_awready,
            AXI_Lite_Regs_awvalid =>s_AXI_Lite_Regs_awvalid,
            AXI_Lite_Regs_bready  =>s_AXI_Lite_Regs_bready ,
            AXI_Lite_Regs_bresp   =>s_AXI_Lite_Regs_bresp  ,
            AXI_Lite_Regs_bvalid  =>s_AXI_Lite_Regs_bvalid ,
            AXI_Lite_Regs_rdata   =>s_AXI_Lite_Regs_rdata  ,
            AXI_Lite_Regs_rready  =>s_AXI_Lite_Regs_rready ,
            AXI_Lite_Regs_rresp   =>s_AXI_Lite_Regs_rresp  ,
            AXI_Lite_Regs_rvalid  =>s_AXI_Lite_Regs_rvalid ,
            AXI_Lite_Regs_wdata   =>s_AXI_Lite_Regs_wdata  ,
            AXI_Lite_Regs_wready  =>s_AXI_Lite_Regs_wready, 
            AXI_Lite_Regs_wstrb   =>s_AXI_Lite_Regs_wstrb ,
            AXI_Lite_Regs_wvalid  =>s_AXI_Lite_Regs_wvalid,         
            ---MASTER NOISE
            m_axis_noise_tdata=> s_m_axis_noise_tdata,
            m_axis_noise_tlast =>s_m_axis_noise_tlast,
            m_axis_noise_tready=> s_m_axis_noise_tready,
            m_axis_noise_tvalid =>s_m_axis_noise_tvalid
            
       );
 
 
 ----process ACLK
 process
 begin 
 ACLK_100MHz<= '0';
 wait for clk_period/2;
 ACLK_100MHz<= '1';
 wait for clk_period/2;
 
 end process;
 
 ----process RESETN
 process
 begin 
 RESETN<= '0';
 wait for clk_period*3;
 RESETN<= '1';
 wait;
 end process;
 
 
 
 ------process of AXILITE
            ---CONTROLING THIS 
           -- s_axi_lite_regs_awaddr 
           -- s_axi_lite_regs_awprot 
           -- s_axi_lite_regs_awvalid
           -- s_axi_lite_regs_wdata  
           -- s_axi_lite_regs_wstrb  
           -- s_axi_lite_regs_wvalid 
           -- s_axi_lite_regs_bready 
           -- s_axi_lite_regs_araddr 
           -- s_axi_lite_regs_arprot 
           -- s_axi_lite_regs_arvalid
          --  s_axi_lite_regs_rready 
            
            
            
            
                
 process
 begin
        
 wait until rising_edge(ACLK_100MHz) and  RESETN = '1';
 ---WRITE Regs 
 ---Reg0
 s_axi_lite_regs_awaddr<= "0000000";
 s_axi_lite_regs_awprot<= "000";
 s_axi_lite_regs_awvalid<= '1';
 s_axi_lite_regs_wdata<= "00000000000000000000000000000000"; ---- REG0 whith 0 data en stop
 s_axi_lite_regs_wstrb<= "1111";
 s_axi_lite_regs_wvalid<= '1';
 wait until rising_edge(ACLK_100MHz) and s_axi_lite_regs_awready = '1' and s_axi_lite_regs_wready = '1';
 s_axi_lite_regs_awvalid<= '0';
 s_axi_lite_regs_wvaliD<= '0';
 wait until rising_edge(ACLK_100MHz);
 s_axi_lite_regs_bready<= '1';
 wait until rising_edge(ACLK_100MHz) and s_axi_lite_regs_bvalid = '1';
 s_axi_lite_regs_bready<= '0';
 --Reg2 ADD NOISE
 s_axi_lite_regs_awaddr<= "0001000";
 s_axi_lite_regs_awprot<= "000";
 s_axi_lite_regs_awvalid<= '1';
 s_axi_lite_regs_wdata<= "00000000000000000000000000000111"; ---- REG2 whith noise data en stop
 s_axi_lite_regs_wstrb<= "1111";
 s_axi_lite_regs_wvalid<= '1';
 wait until rising_edge(ACLK_100MHz) and s_axi_lite_regs_awready = '1' and s_axi_lite_regs_wready = '1';
 s_axi_lite_regs_awvalid<= '0';
 s_axi_lite_regs_wvaliD<= '0';
 wait until rising_edge(ACLK_100MHz);
 s_axi_lite_regs_bready<= '1';
 wait until rising_edge(ACLK_100MHz) and s_axi_lite_regs_bvalid = '1';
 s_axi_lite_regs_bready<= '0';
 ---Reg3 number of sumples 
 s_axi_lite_regs_awaddr<= "0001100";                                  
 s_axi_lite_regs_awprot<= "000";                                       
 s_axi_lite_regs_awvalid<= '1';                                       
 s_axi_lite_regs_wdata<= "00000000000000000000010000000000"; ---- REG3 1024 samples
 s_axi_lite_regs_wstrb<= "1111";                                      
 s_axi_lite_regs_wvalid<= '1';                                        
 wait until rising_edge(ACLK_100MHz) and s_axi_lite_regs_awready = '1';
 s_axi_lite_regs_awvalid<= '0';                                       
 s_axi_lite_regs_wvaliD<= '0';                                        
 wait until rising_edge(ACLK_100MHz);                                 
 s_axi_lite_regs_bready<= '1';                                                 
 wait until rising_edge(ACLK_100MHz) and s_axi_lite_regs_bvalid = '1';
  s_axi_lite_regs_bready<= '0';                                                 

 --Reg4 separation 
 s_axi_lite_regs_awaddr<= "0010000";                                  
s_axi_lite_regs_awprot<= "000";                                      
s_axi_lite_regs_awvalid<= '1';                                       
s_axi_lite_regs_wdata<= "00000000000000000000000000010110"; ---- 22 de separacion
s_axi_lite_regs_wstrb<= "1111";                                      
s_axi_lite_regs_wvalid<= '1';                                        
wait until rising_edge(ACLK_100MHz) and s_axi_lite_regs_awready = '1';
s_axi_lite_regs_awvalid<= '0';                                       
s_axi_lite_regs_wvaliD<= '0';                                        
wait until rising_edge(ACLK_100MHz);                                 
s_axi_lite_regs_bready<= '1';                                        
wait until rising_edge(ACLK_100MHz) and s_axi_lite_regs_bvalid = '1';
 s_axi_lite_regs_bready<= '0';                                                 
  
--Reg5 Minimal power 
s_axi_lite_regs_awaddr<= "0010100";                                  
s_axi_lite_regs_awprot<= "000";                                      
s_axi_lite_regs_awvalid<= '1';                                       
s_axi_lite_regs_wdata<= "00000000000000000000000000000000"; ---- REG5 minimal power 0 W  de momento
s_axi_lite_regs_wstrb<= "1111";                                      
s_axi_lite_regs_wvalid<= '1';                                        
wait until rising_edge(ACLK_100MHz) and s_axi_lite_regs_awready = '1';
s_axi_lite_regs_awvalid<= '0';                                       
s_axi_lite_regs_wvaliD<= '0';                                        
wait until rising_edge(ACLK_100MHz);                                 
s_axi_lite_regs_bready<= '1';                                        
wait until rising_edge(ACLK_100MHz) and s_axi_lite_regs_bvalid = '1'; 
 s_axi_lite_regs_bready<= '0';                                                 
        
-----and now I start DSP with reg 0 
 s_axi_lite_regs_awaddr<= "0000000";
 s_axi_lite_regs_awprot<= "000";
 s_axi_lite_regs_awvalid<= '1';
 s_axi_lite_regs_wdata<= "00000000000000000000000000000001"; ---- REG0 whith 1 data en start
 s_axi_lite_regs_wstrb<= "1111";
 s_axi_lite_regs_wvalid<= '1';
 wait until rising_edge(ACLK_100MHz) and s_axi_lite_regs_awready = '1' and s_axi_lite_regs_wready = '1';
 s_axi_lite_regs_awvalid<= '0';
 s_axi_lite_regs_wvaliD<= '0';
 wait until rising_edge(ACLK_100MHz);
 s_axi_lite_regs_bready<= '1';
 wait until rising_edge(ACLK_100MHz) and s_axi_lite_regs_bvalid = '1';
 s_axi_lite_regs_bready<= '0';
 startDSP<= '1';
 
 wait;
 end process;
 -------process of RECIEVING INFORMATION OF THE DMA
            ---> when im in DSP 
 process
 begin    
           s_axis_data_tdata<=(others=>'0');
           s_axis_data_tvalid<= '0';
           s_axis_data_tlast<= '0';
          wait until rising_edge(ACLK_100MHz) and RESETN = '1' and  s_axis_data_tready = '1' and startDSP = '1';

        for i in 0 to 1023 loop
           s_axis_data_tvalid<= '1';
             if (i mod 2) = 1 then
            s_axis_data_tdata(15 downto 0) <= std_logic_vector(to_signed(-real_sinc(i), 16));
            else
            s_axis_data_tdata(15 downto 0) <= std_logic_vector(to_signed(real_sinc(i), 16));
            end if;
            s_axis_data_tdata(31 downto 16) <= std_logic_vector(to_signed(imaginary_sinc(i), 16));
            if i<1023 then 
            s_axis_data_tlast<= '0';
            else         
            s_axis_data_tlast<= '1';
            end if;
          
           wait until rising_edge(ACLK_100MHz) and s_axis_data_tready = '1';
        end loop;
         s_axis_data_tvalid<= '0';
         s_axis_data_tlast<= '0';
 wait;
 end process;
 
 
 ------Mater of sending samples
--nou

 
 ----Master of sending noise
 process
begin

wait until rising_edge(ACLK_100MHz) and RESETN = '1'; 
    if startDSP = '0' then 
    s_m_axis_noise_tready<= '1';
    else
    s_m_axis_noise_tready<= '0';
    end if;

end process;

                
end Behavioral;
