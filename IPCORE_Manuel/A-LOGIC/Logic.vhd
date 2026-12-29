library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

-- ============================================================================
-- Entidad: Logic
-- ============================================================================
entity Logic is
    port (
        -- Reloj, reset y datos de entrada
        aclk                    : in  std_logic;
        resetn                  : in  std_logic;
        parte_real              : in  signed(15 downto 0);
        parte_imaginaria        : in  signed(15 downto 0);

        -- Registros de control y configuración
        Reg_0_Start_Stop        : in  std_logic;
        Reg_1_ACK_Finish        : in  std_logic; -- que viene de la escritura del reg 1
        Reg_2_N_Muestras_FFT    : in  integer range 0 to 4096;
        Reg_3_Minima_Separacion : in  unsigned(11 downto 0);
        Reg_4_Umbral_minimo_pw  : in  unsigned(31 downto 0);

        -- Registros de potencia global
        Reg_5_Pw_Max            : out unsigned(31 downto 0);
        Reg_6_Pw_Min            : out unsigned(31 downto 0);
        Reg_7_P_Media           : out unsigned(31 downto 0);

        -- Registros de ancho de banda a -3 dB
        Reg_8_BW_lob1_3dB       : out unsigned(11 downto 0);
        Reg_9_BW_lob2_A         : out unsigned(11 downto 0);
        Reg_10_BW_lob2_B        : out unsigned(11 downto 0);

        -- Registros de bins del Top 5
        Reg_11_Bin_1            : out unsigned(31 downto 0);
        Reg_12_Bin_2            : out unsigned(31 downto 0);
        Reg_13_Bin_3            : out unsigned(31 downto 0);
        Reg_14_Bin_4            : out unsigned(31 downto 0);
        Reg_15_Bin_5            : out unsigned(31 downto 0);

        -- Registros de potencias del Top 5
        Reg_16_Pw_1             : out unsigned(31 downto 0);
        Reg_17_Pw_2             : out unsigned(31 downto 0);
        Reg_18_Pw_3             : out unsigned(31 downto 0);
        Reg_19_Pw_4             : out unsigned(31 downto 0);
        Reg_20_Pw_5             : out unsigned(31 downto 0);

        -- Señales de estado y validación
        Reg_21_Finish           : out std_logic;
        dato_valid              : in  std_logic;
        actual_bin_ila : out std_logic_vector(11 downto 0)
    );
end Logic;

-- ============================================================================
-- Arquitectura: Behavioral
-- ============================================================================
architecture Behavioral of Logic is

    -- ------------------------------------------------------------------------
    -- FSM
    -- ------------------------------------------------------------------------
    type t_estado is (RESET, DSP_PW, DSP_TOP5, DSP_FINISH);
    signal estado               : t_estado;
    signal terminado            : std_logic;
    signal DSPTOP5_to_DSPFINISH : std_logic;

    -- ------------------------------------------------------------------------
    -- Memoria BRAM de potencias
    -- ------------------------------------------------------------------------
    type type_BRAM_pw is array (0 to 4095) of unsigned(31 downto 0);
    signal BRAM_pw : type_BRAM_pw;
    attribute ram_style : string;
    attribute ram_style of BRAM_pw : signal is "block";

    signal pw_anterior           : unsigned(31 downto 0);
    signal BRAM_pw_read_addr     : unsigned(11 downto 0);
    signal BRAM_pw_read          : unsigned(31 downto 0);
    signal BRAM_pw_read_anterior : unsigned(31 downto 0);

    -- Señales de control de escritura/lectura alineada de la BRAM
    signal s_bram_we             : std_logic;
    signal s_bram_waddr          : unsigned(11 downto 0);
    signal bin_leido             : unsigned(11 downto 0);
    signal lectura_valida        : std_logic;

    -- ------------------------------------------------------------------------
    -- Índices de bins
    -- ------------------------------------------------------------------------
    signal actual_bin            : unsigned(11 downto 0);
    signal BIN_ANTERIOR          : unsigned(11 downto 0);

    signal Bin_1                 : unsigned(11 downto 0);
    signal Bin_2                 : unsigned(11 downto 0);
    signal Bin_3                 : unsigned(11 downto 0);
    signal Bin_4                 : unsigned(11 downto 0);
    signal Bin_5                 : unsigned(11 downto 0);

    -- ------------------------------------------------------------------------
    -- Potencias y estadísticas
    -- ------------------------------------------------------------------------
    signal Pw_1                  : unsigned(31 downto 0);
    signal Pw_2                  : unsigned(31 downto 0);
    signal Pw_3                  : unsigned(31 downto 0);
    signal Pw_4                  : unsigned(31 downto 0);
    signal Pw_5                  : unsigned(31 downto 0);
    signal Pw_Min                : unsigned(31 downto 0);
    signal Pw_lob1_3dB           : unsigned(31 downto 0);
    signal Pw_lob2A_3dB          : unsigned(31 downto 0);
    signal Pw_lob2B_3dB          : unsigned(31 downto 0);
    signal Pw_Acumulada          : unsigned(47 downto 0);
    signal Pw_Media              : unsigned(31 downto 0);
    signal cerrojo               : std_logic;

    -- ------------------------------------------------------------------------
    -- Límites y flags de lóbulos (BW a -3 dB)
    -- ------------------------------------------------------------------------
    signal Bin_Lobulo_1_primero  : unsigned(11 downto 0);
    signal Bin_Lobulo_1_segundo  : unsigned(11 downto 0);
    signal Bin_Lobulo_2_Aprimero : unsigned(11 downto 0);
    signal Bin_Lobulo_2_Asegundo : unsigned(11 downto 0);
    signal Bin_Lobulo_2_Bprimero : unsigned(11 downto 0);
    signal Bin_Lobulo_2_Bsegundo : unsigned(11 downto 0);

    signal fin_lob1              : std_logic;
    signal fin_lob2_A            : std_logic;
    signal fin_lob2_B            : std_logic;

begin

    -- ========================================================================
    -- Proceso principal: FSM y procesamiento DSP
    -- ========================================================================
    process(aclk)
        variable actual_pw      : unsigned(31 downto 0);
        variable sep1           : boolean; -- (Bin-1) - Bin_1 >= Reg_3_Minima_Separacion
        variable sep2           : boolean; -- (Bin-1) - Bin_2 >= Reg_3_Minima_Separacion
        variable sep3           : boolean; -- (Bin-1) - Bin_3 >= Reg_3_Minima_Separacion
        variable sep4           : boolean; -- (Bin-1) - Bin_4 >= Reg_3_Minima_Separacion
        variable ultima_muestra : unsigned(11 downto 0); -- 1024 - 1
    begin
        if rising_edge(aclk) then
            if resetn = '0' then
                terminado             <= '0';
                actual_bin            <= (others => '0');
                s_bram_we             <= '0';
                s_bram_waddr          <= (others => '0');
                bin_leido             <= (others => '0');
                lectura_valida        <= '0';
                cerrojo               <= '0';
                DSPTOP5_to_DSPFINISH  <= '0';
                BIN_ANTERIOR          <= (others => '0');

                Bin_1                 <= (others => '0');
                Bin_2                 <= (others => '0');
                Bin_3                 <= (others => '0');
                Bin_4                 <= (others => '0');
                Bin_5                 <= (others => '0');

                Pw_1                  <= (others => '0');
                Pw_2                  <= (others => '0');
                Pw_3                  <= (others => '0');
                Pw_4                  <= (others => '0');
                Pw_5                  <= (others => '0');

                BRAM_pw_read_anterior <= (others => '0');
                Pw_Min                <= (others => '1');
                Pw_Acumulada          <= (others => '0');
                Pw_Media              <= (others => '0');
                pw_anterior           <= (others => '0');

                Bin_Lobulo_1_primero  <= (others => '0');
                Bin_Lobulo_1_segundo  <= (others => '0');
                Bin_Lobulo_2_Aprimero <= (others => '0');
                Bin_Lobulo_2_Asegundo <= (others => '0');
                Bin_Lobulo_2_Bprimero <= (others => '0');
                Bin_Lobulo_2_Bsegundo <= (others => '0');

                Pw_lob1_3dB           <= (others => '0');
                Pw_lob2A_3dB          <= (others => '0');
                Pw_lob2B_3dB          <= (others => '0');
                fin_lob1              <= '0';
                fin_lob2_A            <= '0';
                fin_lob2_B            <= '0';
                estado                <= RESET;

            else
                -- Por defecto no se escribe en BRAM salvo en el ciclo de dato válido
                s_bram_we <= '0';

                if Reg_2_N_Muestras_FFT > 0 then
                    ultima_muestra := to_unsigned(Reg_2_N_Muestras_FFT - 1, 12);
                else
                    ultima_muestra := "001111111111";
                end if;

                case estado is

                    -- --------------------------------------------------------
                    -- Estado DSP_PW: cálculo de potencia y escritura en BRAM
                    -- --------------------------------------------------------
                    when DSP_PW =>
                        if dato_valid = '1' then
                            -- Cálculo de potencia actual
                            actual_pw   := UNSIGNED(parte_real * parte_real + parte_imaginaria * parte_imaginaria);
                            pw_anterior <= actual_pw;

                            -- Escritura directa del bin actual (0 a N - 1) en la BRAM
                            s_bram_we    <= '1';
                            s_bram_waddr <= actual_bin;

                            -- Contador bin actual (0 a N - 1)
                            if actual_bin < (ultima_muestra) then
                                actual_bin <= actual_bin + 1;
                            end if;

                            -- Al procesar la última muestra (N - 1), pasamos a DSP_TOP5
                            if actual_bin = (ultima_muestra) and Reg_0_Start_Stop = '1' then
                                estado         <= DSP_TOP5;
                                actual_bin     <= (others => '0');
                                lectura_valida <= '0';
                            end if;
                        end if;

                        if Reg_0_Start_Stop = '0' then
                            estado         <= DSP_FINISH;
                            actual_bin     <= (others => '0');
                            lectura_valida <= '0';
                        end if;

                    -- --------------------------------------------------------
                    -- Estado DSP_TOP5: búsqueda de picos Top 5, Pw_Min y suma
                    -- --------------------------------------------------------
                    when DSP_TOP5 =>
                        -- Lectura en la BRAM
                        s_bram_waddr <= actual_bin;
                        BIN_ANTERIOR <= s_bram_waddr;

                        -- Distancias
                        sep1 := BIN_ANTERIOR - Bin_1 >= Reg_3_Minima_Separacion;
                        sep2 := BIN_ANTERIOR - Bin_2 >= Reg_3_Minima_Separacion;
                        sep3 := BIN_ANTERIOR - Bin_3 >= Reg_3_Minima_Separacion;
                        sep4 := BIN_ANTERIOR - Bin_4 >= Reg_3_Minima_Separacion;

                        if actual_bin < (ultima_muestra) then
                            actual_bin     <= actual_bin + 1;
                            lectura_valida <= '1';
                        elsif actual_bin = ultima_muestra then
                            DSPTOP5_to_DSPFINISH <= '1';
                            Pw_lob1_3dB          <= shift_right(Pw_1, 1);
                            Pw_lob2A_3dB         <= shift_right(Pw_2, 1);
                            Pw_lob2B_3dB         <= shift_right(Pw_3, 1);
                        end if;

                        if DSPTOP5_to_DSPFINISH = '1' then
                            estado         <= DSP_FINISH;
                            actual_bin     <= (others => '0');
                            lectura_valida <= '0';
                        end if;
                        
                     

                        if lectura_valida = '1' then
                            BRAM_pw_read_anterior <= BRAM_pw_read;

                            if BRAM_pw_read < Pw_Min and BRAM_pw_read >= Reg_4_Umbral_minimo_pw then
                                Pw_Min <= BRAM_pw_read;
                            end if;

                            Pw_Acumulada <= Pw_Acumulada + resize(BRAM_pw_read, 48);

                            if BRAM_pw_read > BRAM_pw_read_anterior then
                                cerrojo <= '0';
                            end if;

                            if BRAM_pw_read < BRAM_pw_read_anterior and cerrojo = '0' then
                                cerrojo <= '1';

                                if BRAM_pw_read_anterior >= Reg_4_Umbral_minimo_pw then

                                    if BRAM_pw_read_anterior >= Pw_1 then
                                        Pw_1  <= BRAM_pw_read_anterior;
                                        Bin_1 <= BIN_ANTERIOR;

                                        if (sep1) then
                                            Pw_2  <= Pw_1;
                                            Pw_3  <= Pw_2;
                                            Pw_4  <= Pw_3;
                                            Pw_5  <= Pw_4;
                                            Bin_2 <= Bin_1;
                                            Bin_3 <= Bin_2;
                                            Bin_4 <= Bin_3;
                                            Bin_5 <= Bin_4;
                                        end if;

                                    elsif BRAM_pw_read_anterior >= Pw_2 and (sep1) then
                                        Pw_2  <= BRAM_pw_read_anterior;
                                        Bin_2 <= BIN_ANTERIOR;

                                        if (sep2) then
                                            Pw_3  <= Pw_2;
                                            Pw_4  <= Pw_3;
                                            Pw_5  <= Pw_4;
                                            Bin_3 <= Bin_2;
                                            Bin_4 <= Bin_3;
                                            Bin_5 <= Bin_4;
                                        end if;

                                    elsif BRAM_pw_read_anterior >= Pw_3 and (sep1) and (sep2) then
                                        if (sep3) then
                                            Pw_4  <= Pw_3;
                                            Pw_5  <= Pw_4;
                                            Bin_4 <= Bin_3;
                                            Bin_5 <= Bin_4;
                                        end if;

                                        Pw_3  <= BRAM_pw_read_anterior;
                                        Bin_3 <= BIN_ANTERIOR;

                                    elsif BRAM_pw_read_anterior >= Pw_4 and (sep3) and (sep2) and (sep1) then
                                        if (sep4) then
                                            Pw_5  <= Pw_4;
                                            Bin_5 <= Bin_4;
                                        end if;

                                        Pw_4  <= BRAM_pw_read_anterior;
                                        Bin_4 <= BIN_ANTERIOR;

                                    elsif BRAM_pw_read_anterior >= Pw_5 and (sep3) and (sep2) and (sep1) and (sep4) then
                                        Pw_5  <= BRAM_pw_read_anterior;
                                        Bin_5 <= BIN_ANTERIOR;
                                    end if;

                                end if;
                            end if;
                        end if;

                    -- --------------------------------------------------------
                    -- Estado DSP_FINISH: BW a -3 dB y cálculo de Pw_Media
                    -- --------------------------------------------------------
                    when DSP_FINISH =>
                        -- Barrido de direcciones de lectura (0 a N - 1)
                        if actual_bin < (ultima_muestra) then
                            actual_bin     <= actual_bin + 1;
                            lectura_valida <= '1';
                        end if;

                        -- Compensación de 1 ciclo de latencia de la BRAM
                        bin_leido <= actual_bin;

                        -- Cálculo de BW a -3 dB una vez que el dato de BRAM es válido
                        if lectura_valida = '1' then
                            if bin_leido < Bin_1 and BRAM_pw_read < Pw_lob1_3dB then
                                Bin_Lobulo_1_primero <= bin_leido;
                            elsif bin_leido > Bin_1 and BRAM_pw_read < Pw_lob1_3dB and fin_lob1 = '0' then
                                Bin_Lobulo_1_segundo <= bin_leido;
                                fin_lob1             <= '1';
                            end if;

                            if bin_leido < Bin_2 and BRAM_pw_read < Pw_lob2A_3dB then
                                Bin_Lobulo_2_Aprimero <= bin_leido;
                            elsif bin_leido > Bin_2 and BRAM_pw_read < Pw_lob2A_3dB and fin_lob2_A = '0' then
                                Bin_Lobulo_2_Asegundo <= bin_leido;
                                fin_lob2_A            <= '1';
                            end if;

                            if bin_leido < Bin_3 and BRAM_pw_read < Pw_lob2B_3dB then
                                Bin_Lobulo_2_Bprimero <= bin_leido;
                            elsif bin_leido > Bin_3 and BRAM_pw_read < Pw_lob2B_3dB and fin_lob2_B = '0' then
                                Bin_Lobulo_2_Bsegundo <= bin_leido;
                                fin_lob2_B            <= '1';
                            end if;

                            if bin_leido = (ultima_muestra) then
                                lectura_valida <= '0';
                                terminado      <= '1';

                                case Reg_2_N_Muestras_FFT is
                                    when 8      => Pw_Media <= resize(shift_right(Pw_Acumulada, 3), 32);
                                    when 16     => Pw_Media <= resize(shift_right(Pw_Acumulada, 4), 32);
                                    when 32     => Pw_Media <= resize(shift_right(Pw_Acumulada, 5), 32);
                                    when 64     => Pw_Media <= resize(shift_right(Pw_Acumulada, 6), 32);
                                    when 128    => Pw_Media <= resize(shift_right(Pw_Acumulada, 7), 32);
                                    when 256    => Pw_Media <= resize(shift_right(Pw_Acumulada, 8), 32);
                                    when 512    => Pw_Media <= resize(shift_right(Pw_Acumulada, 9), 32);
                                    when 1024   => Pw_Media <= resize(shift_right(Pw_Acumulada, 10), 32);
                                    when 2048   => Pw_Media <= resize(shift_right(Pw_Acumulada, 11), 32);
                                    when 4096   => Pw_Media <= resize(shift_right(Pw_Acumulada, 12), 32);
                                    when others => Pw_Media <= resize(shift_right(Pw_Acumulada, 10), 32);
                                end case;
                            end if;
                        end if;

                        if Reg_1_ACK_Finish = '1' and Reg_0_Start_Stop = '1' then
                            estado <= RESET;
                        elsif Reg_0_Start_Stop = '0' then
                            estado <= DSP_FINISH;
                        end if;

                    -- --------------------------------------------------------
                    -- Estado RESET: reinicialización de registros internos
                    -- --------------------------------------------------------
                    when RESET =>
                        actual_bin            <= (others => '0');
                        s_bram_we             <= '0';
                        s_bram_waddr          <= (others => '0');
                        bin_leido             <= (others => '0');
                        lectura_valida        <= '0';
                        DSPTOP5_to_DSPFINISH  <= '0';

                        Bin_1                 <= (others => '0');
                        Bin_2                 <= (others => '0');
                        Bin_3                 <= (others => '0');
                        Bin_4                 <= (others => '0');
                        Bin_5                 <= (others => '0');

                        Pw_1                  <= (others => '0');
                        Pw_2                  <= (others => '0');
                        Pw_3                  <= (others => '0');
                        Pw_4                  <= (others => '0');
                        Pw_5                  <= (others => '0');

                        BRAM_pw_read_anterior <= (others => '0');
                        Pw_Min                <= (others => '1');
                        Pw_Acumulada          <= (others => '0');
                        Pw_Media              <= (others => '0');
                        pw_anterior           <= (others => '0');
                        terminado             <= '0';

                        Bin_Lobulo_1_primero  <= (others => '0');
                        Bin_Lobulo_1_segundo  <= (others => '0');
                        Bin_Lobulo_2_Aprimero <= (others => '0');
                        Bin_Lobulo_2_Asegundo <= (others => '0');
                        Bin_Lobulo_2_Bprimero <= (others => '0');
                        Bin_Lobulo_2_Bsegundo <= (others => '0');
                        BIN_ANTERIOR          <= (others => '0');

                        Pw_lob1_3dB           <= (others => '0');
                        Pw_lob2A_3dB          <= (others => '0');
                        Pw_lob2B_3dB          <= (others => '0');
                        cerrojo               <= '0';
                        fin_lob1              <= '0';
                        fin_lob2_A            <= '0';
                        fin_lob2_B            <= '0';
                        terminado             <= '0';

                        if Reg_0_Start_Stop = '1' then
                            estado <= DSP_PW;
                        end if;

                    when others =>
                        estado <= RESET;

                end case;
            end if;
        end if;
    end process;

    -- ========================================================================
    -- Proceso aparte de la BRAM (sin reset)
    -- ========================================================================
    process(aclk)
    begin
        if rising_edge(aclk) then
            if s_bram_we = '1' then
                BRAM_pw(TO_INTEGER(s_bram_waddr)) <= pw_anterior;
            end if;
            BRAM_pw_read <= BRAM_pw(TO_INTEGER(BRAM_pw_read_addr));
        end if;
    end process;

    -- ========================================================================
    -- Reasignación de las salidas a las señales
    -- ========================================================================
    Reg_5_Pw_Max      <= Pw_1;
    Reg_6_Pw_Min      <= Pw_Min;
    Reg_7_P_Media     <= Pw_Media;

    Reg_11_Bin_1      <= resize(Bin_1, 32);
    Reg_12_Bin_2      <= resize(Bin_2, 32);
    Reg_13_Bin_3      <= resize(Bin_3, 32);
    Reg_14_Bin_4      <= resize(Bin_4, 32);
    Reg_15_Bin_5      <= resize(Bin_5, 32);

    Reg_16_Pw_1       <= Pw_1;
    Reg_17_Pw_2       <= Pw_2;
    Reg_18_Pw_3       <= Pw_3;
    Reg_19_Pw_4       <= Pw_4;
    Reg_20_Pw_5       <= Pw_5;

    BRAM_pw_read_addr <= actual_bin;

    Reg_8_BW_lob1_3dB <= Bin_Lobulo_1_segundo  - Bin_Lobulo_1_primero  when fin_lob1   = '1' else (others => '0');
    Reg_9_BW_lob2_A   <= Bin_Lobulo_2_Asegundo - Bin_Lobulo_2_Aprimero when fin_lob2_A = '1' else (others => '0');
    Reg_10_BW_lob2_B  <= Bin_Lobulo_2_Bsegundo - Bin_Lobulo_2_Bprimero when fin_lob2_B = '1' else (others => '0');

    Reg_21_Finish     <= terminado;
    actual_bin_ila<= std_logic_vector(actual_bin);

end Behavioral;

-- ============================================================================
-- Notas de diseño
-- ============================================================================
-- La potencia media se calcula así abajo:
--   256  --> desplazamiento de la potencia acumulada: shift_right(acum_pw, 8)
--   512  --> desplazamiento de la potencia acumulada: shift_right(acum_pw, 9)
--   1024 --> desplazamiento de la potencia acumulada: shift_right(acum_pw, 10)
--   2048 --> desplazamiento de la potencia acumulada: shift_right(acum_pw, 11)
--   4096 --> desplazamiento de la potencia acumulada: shift_right(acum_pw, 12)
--
-- BW: coges la Pot máxima y calculas a -3 dB que es Pmax entre 2,
--     desplazamiento a la derecha de 1 bit.
--
-- Mi FPGA tiene 50 BRAMs que pueden guardar 36 Kbits cada uno,
-- 1800 Kbits en total. Por lo tanto, si quiero guardar:
--   256  * 32 bits de potencia =   8192 bits / 36 Kbits = 0.22 bloques
--   512  * 32 bits de potencia =  16384 bits / 36 Kbits = 0.45 bloques
--   1024 * 32 bits de potencia =  32768 bits / 36 Kbits = 0.91 bloques
--   2048 * 32 bits de potencia =  65536 bits / 36 Kbits = 1.82 bloques
--   4096 * 32 bits de potencia = 131072 bits / 36 Kbits = 3.64 bloques
-- ============================================================================
