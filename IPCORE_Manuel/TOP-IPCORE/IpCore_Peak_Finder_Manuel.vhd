library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
entity IpCore_Peak_Finder_Manuel is
	generic (
		-- Users to add parameters here

		-- User parameters ends
		-- Do not modify the parameters beyond this line

		-- Parameters of Axi Slave Bus Interface S_AXIS_Info_FFT
		C_S_AXIS_Info_FFT_TDATA_WIDTH	: integer	:= 32;

		-- Parameters of Axi Slave Bus Interface AXI_Lite_Regs
		C_AXI_Lite_Regs_DATA_WIDTH	: integer	:= 32;
		C_AXI_Lite_Regs_ADDR_WIDTH	: integer	:= 7;

		-- Parameters of Axi Master Bus Interface M_AXIS_N_Samples
        C_M_AXIS_TDATA_WIDTH_N_SAMPLES : INTEGER :=24
	);
	port (
		-- Users to add ports here

		-- User ports ends
		-- Do not modify the ports beyond this line


		-- Ports of Axi Slave Bus Interface S_AXIS_Info_FFT
		s_axis_info_fft_aclk	: in std_logic;
		s_axis_info_fft_aresetn	: in std_logic;
		s_axis_info_fft_tready	: out std_logic;
		s_axis_info_fft_tdata	: in std_logic_vector(C_S_AXIS_Info_FFT_TDATA_WIDTH-1 downto 0);
		s_axis_info_fft_tlast	: in std_logic;
		s_axis_info_fft_tvalid	: in std_logic;

		-- Ports of Axi Slave Bus Interface AXI_Lite_Regs
		axi_lite_regs_aclk	: in std_logic;
		axi_lite_regs_aresetn	: in std_logic;
		axi_lite_regs_awaddr	: in std_logic_vector(C_AXI_Lite_Regs_ADDR_WIDTH-1 downto 0);
		axi_lite_regs_awprot	: in std_logic_vector(2 downto 0);
		axi_lite_regs_awvalid	: in std_logic;
		axi_lite_regs_awready	: out std_logic;
		axi_lite_regs_wdata	: in std_logic_vector(C_AXI_Lite_Regs_DATA_WIDTH-1 downto 0);
		axi_lite_regs_wstrb	: in std_logic_vector((C_AXI_Lite_Regs_DATA_WIDTH/8)-1 downto 0);
		axi_lite_regs_wvalid	: in std_logic;
		axi_lite_regs_wready	: out std_logic;
		axi_lite_regs_bresp	: out std_logic_vector(1 downto 0);
		axi_lite_regs_bvalid	: out std_logic;
		axi_lite_regs_bready	: in std_logic;
		axi_lite_regs_araddr	: in std_logic_vector(C_AXI_Lite_Regs_ADDR_WIDTH-1 downto 0);
		axi_lite_regs_arprot	: in std_logic_vector(2 downto 0);
		axi_lite_regs_arvalid	: in std_logic;
		axi_lite_regs_arready	: out std_logic;
		axi_lite_regs_rdata	: out std_logic_vector(C_AXI_Lite_Regs_DATA_WIDTH-1 downto 0);
		axi_lite_regs_rresp	: out std_logic_vector(1 downto 0);
		axi_lite_regs_rvalid	: out std_logic;
		axi_lite_regs_rready	: in std_logic;

		-- Ports of Axi Master Bus Interface M_AXIS_N_Samples
		m_axis_n_samples_aclk	: in std_logic;
		m_axis_n_samples_aresetn	: in std_logic;
		m_axis_n_samples_tvalid	: out std_logic;
		m_axis_n_samples_tdata	: out std_logic_vector(C_M_AXIS_TDATA_WIDTH_N_SAMPLES-1 downto 0);
		m_axis_n_samples_tready	: in std_logic

	);
end IpCore_Peak_Finder_Manuel;

architecture arch_imp of IpCore_Peak_Finder_Manuel is
      
      signal nueva: std_logic;
      signal S_parte_real : signed(15 downto 0);
      signal S_parte_imaginaria: signed(15 downto 0);
      signal R_0 : std_logic;
      signal R_1 : std_logic;
      signal R_2 : unsigned(31 downto 0);
      signal R_3 : INTEGER range 0 to 4096;
      signal R_4 :unsigned(11 downto 0);
      signal R_5 :unsigned(31 downto 0);
      signal R_6 :unsigned(31 downto 0);
      signal R_7 :unsigned(31 downto 0);
      signal R_8 :unsigned(31 downto 0);
      signal R_9 : unsigned (11 downto 0); 
      signal R_10 : unsigned (11 downto 0);
      signal R_11 : unsigned (11 downto 0);  
      signal R_12 : unsigned(31 downto 0); 
      signal R_13 : unsigned(31 downto 0); 
      signal R_14 : unsigned(31 downto 0); 
      signal R_15 : unsigned(31 downto 0); 
      signal R_16 : unsigned(31 downto 0); 
      signal R_17 : unsigned(31 downto 0);
      signal R_18 : unsigned(31 downto 0);
      signal R_19 : unsigned(31 downto 0);
      signal R_20 : unsigned(31 downto 0);
      signal R_21 : unsigned(31 downto 0);
      signal dataValid: std_logic;
      signal finish_s_top:std_logic;
	-- component declaration
	component IpCore_Peak_Finder_Manuel_slave_stream_v1_0_S_AXIS_Info_FFT is
		generic (
		C_S_AXIS_TDATA_WIDTH	: integer	:= 32
		);
		port (
		 parte_real : out signed (15 downto 0);      
         parte_imaginaria : out signed(15 downto 0); 
         dato_valid: out std_logic;   
         S_AXIS_ACLK  : in std_logic;               
	     S_AXIS_ARESETN	: in std_logic;
	     S_AXIS_TREADY	: out std_logic;
	     S_AXIS_TDATA	: in std_logic_vector(C_S_AXIS_TDATA_WIDTH-1 downto 0);
	     S_AXIS_TLAST	: in std_logic;
	     S_AXIS_TVALID	: in std_logic
		);
	end component IpCore_Peak_Finder_Manuel_slave_stream_v1_0_S_AXIS_Info_FFT;

	component IpCore_Peak_Finder_Manuel_slave_lite_v1_0_AXI_Lite_Regs is
		generic (
		C_S_AXI_DATA_WIDTH	: integer	:= 32;
		C_S_AXI_ADDR_WIDTH	: integer	:= 7
		);
		port (
		 info_reg0StartStop: out std_logic;
         info_reg1ACK : out std_logic;
         info_reg2 : out unsigned(31 downto 0);
         info_reg3_N_Muestras_FFT: out integer range 0 to 4096;
         info_reg4_minimasep: out unsigned(11 downto 0);
         info_reg5_umbral_minimo: out unsigned(31 downto 0);
         --escritura
         infoReg_6 : in unsigned(31 downto 0);
         infoReg_7 : in unsigned(31 downto 0);
         infoReg_8 : in unsigned(31 downto 0);
         escritura_muestras_fft : out std_logic;
         infoReg_9 : in unsigned (11 downto 0);
         infoReg_10: in unsigned(11 downto 0); 
         infoReg_11: in unsigned(11 downto 0); 
         
         infoReg_12 : in unsigned(31 downto 0);
         infoReg_13 : in unsigned(31 downto 0);
         infoReg_14 : in unsigned(31 downto 0);
         infoReg_15 : in unsigned(31 downto 0);
         infoReg_16 : in unsigned(31 downto 0);
         
         infoReg_17 : in unsigned(31 downto 0);
         infoReg_18 : in unsigned(31 downto 0);
         infoReg_19 : in unsigned(31 downto 0);
         infoReg_20 : in unsigned(31 downto 0);
         infoReg_21 : in unsigned(31 downto 0);
         info_FINISH : in std_logic;
         
		
		S_AXI_ACLK	: in std_logic;
		S_AXI_ARESETN	: in std_logic;
		S_AXI_AWADDR	: in std_logic_vector(C_S_AXI_ADDR_WIDTH-1 downto 0);
		S_AXI_AWPROT	: in std_logic_vector(2 downto 0);
		S_AXI_AWVALID	: in std_logic;
		S_AXI_AWREADY	: out std_logic;
		S_AXI_WDATA	: in std_logic_vector(C_S_AXI_DATA_WIDTH-1 downto 0);
		S_AXI_WSTRB	: in std_logic_vector((C_S_AXI_DATA_WIDTH/8)-1 downto 0);
		S_AXI_WVALID	: in std_logic;
		S_AXI_WREADY	: out std_logic;
		S_AXI_BRESP	: out std_logic_vector(1 downto 0);
		S_AXI_BVALID	: out std_logic;
		S_AXI_BREADY	: in std_logic;
		S_AXI_ARADDR	: in std_logic_vector(C_S_AXI_ADDR_WIDTH-1 downto 0);
		S_AXI_ARPROT	: in std_logic_vector(2 downto 0);
		S_AXI_ARVALID	: in std_logic;
		S_AXI_ARREADY	: out std_logic;
		S_AXI_RDATA	: out std_logic_vector(C_S_AXI_DATA_WIDTH-1 downto 0);
		S_AXI_RRESP	: out std_logic_vector(1 downto 0);
		S_AXI_RVALID	: out std_logic;
		S_AXI_RREADY	: in std_logic
		);
	end component IpCore_Peak_Finder_Manuel_slave_lite_v1_0_AXI_Lite_Regs;

	component IpCore_Peak_Finder_Manuel_master_stream_v1_0_M_AXIS_N_Samples is
		generic (
		C_M_AXIS_TDATA_WIDTH_N_SAMPLES	: integer	:= 24
		);
		port (
		numero_muestras_fft : in integer range 0 to 4096;
		registro_escrito : in std_logic;
	    Reg_1_ACK_Finish: in std_logic; ---que viene de la lectura del reg 1
		Reg_0_Start_Stop: in std_logic;
		M_AXIS_ACLK	: in std_logic;
		M_AXIS_ARESETN	: in std_logic;
		M_AXIS_TVALID	: out std_logic;
		M_AXIS_TDATA	: out std_logic_vector(C_M_AXIS_TDATA_WIDTH_N_SAMPLES-1 downto 0);
		M_AXIS_TREADY	: in std_logic
		);
	end component IpCore_Peak_Finder_Manuel_master_stream_v1_0_M_AXIS_N_Samples;

       
begin

-- Instantiation of Axi Bus Interface S_AXIS_Info_FFT
IpCore_Peak_Finder_Manuel_slave_stream_v1_0_S_AXIS_Info_FFT_inst : IpCore_Peak_Finder_Manuel_slave_stream_v1_0_S_AXIS_Info_FFT
	generic map (
		C_S_AXIS_TDATA_WIDTH	=> C_S_AXIS_Info_FFT_TDATA_WIDTH
	)
	port map (
	    parte_real =>S_parte_real,      
        parte_imaginaria =>S_parte_imaginaria,
        dato_valid =>dataValid,
		S_AXIS_ACLK	=> s_axis_info_fft_aclk,
		S_AXIS_ARESETN	=> s_axis_info_fft_aresetn,
		S_AXIS_TREADY	=> s_axis_info_fft_tready,
		S_AXIS_TDATA	=> s_axis_info_fft_tdata,
		S_AXIS_TLAST	=> s_axis_info_fft_tlast,
		S_AXIS_TVALID	=> s_axis_info_fft_tvalid
	);

-- Instantiation of Axi Bus Interface AXI_Lite_Regs
IpCore_Peak_Finder_Manuel_slave_lite_v1_0_AXI_Lite_Regs_inst : IpCore_Peak_Finder_Manuel_slave_lite_v1_0_AXI_Lite_Regs
	generic map (
		C_S_AXI_DATA_WIDTH	=> C_AXI_Lite_Regs_DATA_WIDTH,
		C_S_AXI_ADDR_WIDTH	=> C_AXI_Lite_Regs_ADDR_WIDTH
	)
	port map (
	     info_reg0StartStop =>R_0,
         info_reg1ACK =>R_1,
         info_reg2=>R_2,
         info_reg3_N_Muestras_FFT=>R_3,
         info_reg4_minimasep=>R_4,
         info_reg5_umbral_minimo=>R_5,
         --escritura
         infoReg_6 =>R_6,
         infoReg_7 =>R_7,
         infoReg_8 =>R_8,

         infoReg_9 =>R_9,
         infoReg_10=>R_10,
         infoReg_11=>R_11,
                   
         infoReg_12=>R_12,
         infoReg_13=>R_13,
         infoReg_14=>R_14,
         infoReg_15=>R_15,
         infoReg_16=>R_16,
                   
         infoReg_17=>R_17,
         infoReg_18=>R_18,
         infoReg_19=>R_19,
         infoReg_20=>R_20,
         infoReg_21=>R_21,
         escritura_muestras_fft => nueva,
         info_FINISH=>finish_s_top,
		S_AXI_ACLK	=> axi_lite_regs_aclk,
		S_AXI_ARESETN	=> axi_lite_regs_aresetn,
		S_AXI_AWADDR	=> axi_lite_regs_awaddr,
		S_AXI_AWPROT	=> axi_lite_regs_awprot,
		S_AXI_AWVALID	=> axi_lite_regs_awvalid,
		S_AXI_AWREADY	=> axi_lite_regs_awready,
		S_AXI_WDATA	=> axi_lite_regs_wdata,
		S_AXI_WSTRB	=> axi_lite_regs_wstrb,
		S_AXI_WVALID	=> axi_lite_regs_wvalid,
		S_AXI_WREADY	=> axi_lite_regs_wready,
		S_AXI_BRESP	=> axi_lite_regs_bresp,
		S_AXI_BVALID	=> axi_lite_regs_bvalid,
		S_AXI_BREADY	=> axi_lite_regs_bready,
		S_AXI_ARADDR	=> axi_lite_regs_araddr,
		S_AXI_ARPROT	=> axi_lite_regs_arprot,
		S_AXI_ARVALID	=> axi_lite_regs_arvalid,
		S_AXI_ARREADY	=> axi_lite_regs_arready,
		S_AXI_RDATA	=> axi_lite_regs_rdata,
		S_AXI_RRESP	=> axi_lite_regs_rresp,
		S_AXI_RVALID	=> axi_lite_regs_rvalid,
		S_AXI_RREADY	=> axi_lite_regs_rready
	);

-- Instantiation of Axi Bus Interface M_AXIS_N_Samples
IpCore_Peak_Finder_Manuel_master_stream_v1_0_M_AXIS_N_Samples_inst : IpCore_Peak_Finder_Manuel_master_stream_v1_0_M_AXIS_N_Samples
	generic map (
		C_M_AXIS_TDATA_WIDTH_N_SAMPLES	=> C_M_AXIS_TDATA_WIDTH_N_SAMPLES
	)
	port map (
	    numero_muestras_fft =>R_3,
	    registro_escrito=> nueva,
	    Reg_1_ACK_Finish =>R_1,
		Reg_0_Start_Stop =>R_0,
		M_AXIS_ACLK	=> m_axis_n_samples_aclk,
		M_AXIS_ARESETN	=> m_axis_n_samples_aresetn,
		M_AXIS_TVALID	=> m_axis_n_samples_tvalid,
		M_AXIS_TDATA	=> m_axis_n_samples_tdata,
		M_AXIS_TREADY	=> m_axis_n_samples_tready
	);

	
	-- Add user logic here





    LOGIC_UIT :entity work.Logic 
           port map(               
            aclk=> s_axis_info_fft_aclk,
            resetn  => s_axis_info_fft_aresetn,
            parte_real=>S_parte_real,
            parte_imaginaria=>S_parte_imaginaria,
            
            Reg_0_Start_Stop => R_0,
            Reg_1_ACK_Finish=> R_1,
            Reg_3_N_Muestras_FFT => R_3,
            Reg_4_Minima_Separacion=>R_4,
            Reg_5_Umbral_minimo_pw =>R_5,
            
            Reg_6_Pw_Max =>R_6,
            Reg_7_Pw_Min =>R_7,
            Reg_8_P_Media=>R_8,
            
            Reg_9_BW_lob1_3dB=>R_9,
            Reg_10_BW_lob2_A =>R_10,
            Reg_11_BW_lob2_B =>R_11,
            
            Reg_12_Bin_1=>R_12,
            Reg_13_Bin_2=>R_13,
            Reg_14_Bin_3=>R_14,
            Reg_15_Bin_4=>R_15,
            Reg_16_Bin_5=>R_16,
            
            Reg_17_Pw_1=>R_17,
            Reg_18_Pw_2=>R_18,
            Reg_19_Pw_3=>R_19,
            Reg_20_Pw_4=>R_20,
            Reg_21_Pw_5=>R_21,
            
            dato_valid=>dataValid,
            Finish =>finish_s_top
                    );
	-- User logic ends

end arch_imp;

--ready to upload
