### PRN DSP | Spectral Peak Finder
**Author:** Manuel Elías Fernández  
**Target Architecture:** Xilinx / AMD FPGA (Artix-7 / MicroBlaze V)  
**Interfaces:** AXI4-Stream (Slave & Master) + AXI4-Lite (Slave)  
**System Peripherals:** AXI DMA + Xilinx FFT IP + Block RAM + AXI UART Lite  

**Timing Closure (100 MHz):** WNS `+0.251 ns` | TNS `0.000 ns` | WHS `+0.017 ns` | THS `0.000 ns`

![Foto1](B2B_ready.png)

----
#### 1. IP Core Objective
This IP Core implements a hardware DSP accelerator on an FPGA for the real-time spectral analysis of **PRN (Pseudo-Random Noise)** signals from **GNSS constellations** such as **GPS** or **Galileo**. PRN sequences are deterministic, public codes transmitted continuously by each satellite so that receivers can identify, synchronize with, and **locate them**.

Processing complex frequency-domain samples delivered by an upstream FFT at **100 MHz**, the core executes its analysis in three deterministic stages (real-time power buffering followed by two synchronous BRAM sweeps):
- **Top-5 Spectral Peak Detection:** Identifies and ranks the 5 highest local power peaks ($I^2 + Q^2$) exceeding a configurable noise threshold while enforcing a minimum bin separation.
- **Doppler Shift Estimation:** Determines the exact frequency bin index of the main lobe's center peak, enabling the host processor to compute the Doppler frequency offset ($\Delta f_d$).
- **$-3\text{ dB}$ Lobe Bandwidth & Mean Power Extraction:** Using an internal **4-BRAM** power buffer (up to 4096 32-bit bins), measures the $-3\text{ dB}$ (half-power) bandwidth of the **main lobe** and **both adjacent secondary lobes**—parameters governed by the PRN chip rate ($f_{\text{chip}}$)—along with the **Mean Spectral Power ($P_{\text{avg}}$)** so the host processor can evaluate the **Spectral Peak-to-Average Power Ratio ($P_{\max} / P_{\text{avg}}$)** to confirm signal presence and verify its $\text{sinc}^2(f)$ spectral signature.

![Foto2](OnlyIPCore_BlockDesign.png)
---

#### 2. S_AXIS_Info_FFT (AXI4-Stream Slave Interface)
The `S_AXIS_Info_FFT` interface implements a 32-bit AXI4-Stream Slave channel operating on a **100 MHz** clock (`s_axis_info_fft_aclk`) with an active-low synchronous reset (`s_axis_info_fft_aresetn`). It receives continuous complex frequency-domain samples from an upstream **Xilinx Fast Fourier Transform (FFT) IP Core** configured in *Pipelined, Streaming I/O* architecture with *Scaled* fixed-point output formatting to preserve a 32-bit word width without internal overflow.

##### Data Payload Format (`TDATA[31:0]`)
Each 32-bit AXI4-Stream word holds a single complex FFT bin divided into two 16-bit signed (two's complement) components:

| Bit Field | Component | Description |
| :--- | :--- | :--- |
| **Bits [15:0]** | **Real ($\text{Re}$ / $I$)** | 16-bit signed real part of the spectral sample. |
| **Bits [31:16]** | **Imaginary ($\text{Im}$ / $Q$)** | 16-bit signed imaginary part of the spectral sample. |

##### Flow Control & Internal FSM Execution
Sample ingestion and post-processing are governed by an AXI4-Stream handshake (`TVALID`/`TREADY`) paired with a **4-state internal Finite State Machine** (`RESET`, `DSP_PW`, `DSP_TOP5`, `DSP_FINISH`). An optional 12-bit output (`actual_bin_ila`) exposes the internal bin counter for Integrated Logic Analyzer (ILA) debugging:
- **Stream Handshake (`s_axis_info_fft_tready` / `tvalid`):** `TREADY` mirrors `TVALID` to acknowledge incoming AXI4-Stream transfers without stalling the upstream pipeline. On each rising clock edge with `TVALID = '1'`, the slave registers $I$ and $Q$ and asserts an internal `dato_valid` pulse for one cycle.
- **Idle / Reset (`RESET` state):** Clears all internal counters, accumulators, peak rankings, and lobe-boundary flags (initializing `Min Pw` to `0xFFFFFFFF` and `FINISH` to `'0'`). The FSM remains idle while `Reg 0` bit 0 is `'0'` and transitions to `DSP_PW` when `Reg 0` bit 0 is asserted (`'1'`).
- **Power Buffering (`DSP_PW` state):** On each cycle with `dato_valid = '1'`, computes instantaneous power ($P = I^2 + Q^2$) and writes it into the internal 4096 × 32-bit `BRAM_pw` buffer (bins `0` to $N - 1$, defaulting to `1024` if `Reg 2 = 0`). `s_axis_info_fft_tlast` is included on the port for AXI4-Stream compliance, while frame completion is tracked internally: once the sample counter reaches $N - 1$ with `Reg 0 = '1'`, the FSM transitions to `DSP_TOP5`. If `Reg 0` is cleared to `'0'` mid-frame during `DSP_PW`, capture stops early and the FSM jumps directly to `DSP_FINISH` (not `RESET`).
- **Peak Detection & Accumulation (`DSP_TOP5` state):** Sweeps `BRAM_pw` from bin `0` to $N - 1$ (compensating for the 1-cycle synchronous BRAM read latency) to update `Min Pw` (for bins $\ge$ `Reg 4`), accumulate total spectral power in a 48-bit register (`Pw_Acumulada`), and detect/rank the Top-5 local maxima using a falling-edge hysteresis latch (`cerrojo`) while enforcing the noise threshold (`Reg 4`) and minimum bin separation (`Reg 3`). At bin $N - 1$, it latches the $-3\text{ dB}$ half-power thresholds (`Pw_1 >> 1`, `Pw_2 >> 1`, `Pw_3 >> 1`) and transitions to `DSP_FINISH`.
- **Post-Processing & Hold (`DSP_FINISH` state):** Performs a second `BRAM_pw` sweep (bins `0` to $N - 1$) to measure the $-3\text{ dB}$ lobe bandwidths (`Reg 8`–`Reg 10`) around `Peak 1`–`Peak 3` (returning `0` if a lobe's upper threshold crossing is not found). Upon reaching bin $N - 1$, it derives `P_avg` (`Reg 7`) by logically right-shifting `Pw_Acumulada` by $\log_2(N)$ bits (supporting powers of 2 from `8` to `4096`, defaulting to a 10-bit shift / `1024` otherwise) and asserts `FINISH` (`Reg 21`). All outputs stay latched until a write to **Reg 1** (`0x04`) asserts `Reg_1_ACK_Finish = '1'`, returning the FSM to `RESET` regardless of `Reg 0`.


![Foto3](FFT_IPCORE_Block.png)
---

#### 3. AXI_Lite_Regs (AXI4-Lite Slave Interface)
The `AXI_Lite_Regs` interface provides a 32-bit memory-mapped register bank (**22 registers total**, 0-indexed from **Reg 0** to **Reg 21**, byte offsets `0x00` to `0x54`) for runtime configuration, execution control, and result readout from a host processor (e.g., MicroBlaze V or ARM Cortex-A).

##### Control & Software-Configurable Registers
| Register | Address Offset | Name | Access | Description |
| :--- | :--- | :--- | :--- | :--- |
| **Reg 0** | `0x00` | **DSP Execution Control** | R/W | 1-bit execution control (`Bit 0`): write `1` to **START** processing (exits `RESET` into `DSP_PW`); write `0` to **STOP**. Writing `0` keeps the FSM idle in `RESET` between frames; clearing it mid-capture in `DSP_PW` aborts ingestion and jumps to `DSP_FINISH` (it does **not** reset the FSM). Must be set to `0` before writing **Reg 1** so the core stays idle in `RESET` after acknowledgment; otherwise, if `Reg 0 = 1`, it restarts `DSP_PW` on the next cycle. |
| **Reg 1** | `0x04` | **FSM Reset Acknowledge** | WO (Write-Trigger) | Performing any AXI4-Lite write to `0x04` (with at least one byte strobe active) generates a 1-cycle hardware `ACK` pulse (`s_regACK`) that transitions the FSM from `DSP_FINISH` to `RESET` (independent of `Reg 0`), clearing output registers (`Min Pw` resets to `0xFFFFFFFF`, `FINISH` to `0`, all others to `0`). Only evaluated in `DSP_FINISH`; does not re-arm `M_AXIS_N_Samples`. |
| **Reg 2** | `0x08` | **FFT Sample Count ($N$)** | R/W | Defines the number of samples processed per FFT frame. Writing this register asserts a 1-cycle `escritura_muestras_fft` pulse to push the 24-bit configuration word via `M_AXIS_N_Samples` (recommended while `Reg 0 = 0`; FFT config supports powers of 2 from `32` to `4096`). In `Logic`, mean-power shifting supports powers of 2 from `8` to `4096`, defaulting to `1024` if set to `0` or another value. |
| **Reg 3** | `0x0C` | **Minimum Peak Distance** | R/W | 12-bit minimum separation (in frequency bins) required between consecutive detected peaks to prevent duplicate detections within the same lobe. |
| **Reg 4** | `0x10` | **Noise Power Threshold** | R/W | 32-bit minimum instantaneous power threshold used to filter out background noise and bound `Min Pw`. |

##### Status & Spectral Analysis Results (Read-Only)
| Register | Address Offset | Name | Access | Description |
| :--- | :--- | :--- | :--- | :--- |
| **Reg 5** | `0x14` | **Maximum Power (`Max Pw`)** | RO | Maximum signal power ($I^2 + Q^2$) detected across the processed FFT spectrum (`Pw_1`). |
| **Reg 6** | `0x18` | **Minimum Power (`Min Pw`)** | RO | Minimum signal power $\ge$ `Reg 4` detected across the processed FFT spectrum. Initializes to `0xFFFFFFFF` (`4294967295`) in `RESET`. |
| **Reg 7** | `0x1C` | **Mean Spectral Power (`P_avg`)** | RO | Average power across the $N$ processed FFT bins, computed in hardware via logical right-shift ($\text{Pw\_Acumulada} \gg \log_2(N)$). Used by software alongside `Reg 5` to calculate the Peak-to-Average Power Ratio ($P_{\max} / P_{\text{avg}}$). |
| **Reg 8** | `0x20` | **Main Lobe Bandwidth (`BW 3 dB`)** | RO | $-3\text{ dB}$ half-power bandwidth (in bins) of the main spectral lobe (`Peak 1`). Returns `0` if the upper threshold crossing is not detected. |
| **Reg 9** | `0x24` | **Secondary Lobe A BW (`BW 3 dB`)** | RO | $-3\text{ dB}$ bandwidth (in bins) of adjacent secondary lobe A (`Peak 2`). Returns `0` if the upper threshold crossing is not detected. |
| **Reg 10** | `0x28` | **Secondary Lobe B BW (`BW 3 dB`)** | RO | $-3\text{ dB}$ bandwidth (in bins) of adjacent secondary lobe B (`Peak 3`). Returns `0` if the upper threshold crossing is not detected. |
| **Reg 11** | `0x2C` | **Peak 1 Bin** | RO | Frequency bin index corresponding to the 1st (strongest) detected peak. |
| **Reg 12** | `0x30` | **Peak 2 Bin** | RO | Frequency bin index corresponding to the 2nd detected peak. |
| **Reg 13** | `0x34` | **Peak 3 Bin** | RO | Frequency bin index corresponding to the 3rd detected peak. |
| **Reg 14** | `0x38` | **Peak 4 Bin** | RO | Frequency bin index corresponding to the 4th detected peak. |
| **Reg 15** | `0x3C` | **Peak 5 Bin** | RO | Frequency bin index corresponding to the 5th detected peak. |
| **Reg 16** | `0x40` | **Peak 1 Power (`Pw`)** | RO | Detected power value ($I^2 + Q^2$) of Peak 1. |
| **Reg 17** | `0x44` | **Peak 2 Power (`Pw`)** | RO | Detected power value ($I^2 + Q^2$) of Peak 2. |
| **Reg 18** | `0x48` | **Peak 3 Power (`Pw`)** | RO | Detected power value ($I^2 + Q^2$) of Peak 3. |
| **Reg 19** | `0x4C` | **Peak 4 Power (`Pw`)** | RO | Detected power value ($I^2 + Q^2$) of Peak 4. |
| **Reg 20** | `0x50` | **Peak 5 Power (`Pw`)** | RO | Detected power value ($I^2 + Q^2$) of Peak 5. |
| **Reg 21** | `0x54` | **Processing Done Flag (`FINISH`)** | RO | 22nd register in the bank (`0x54`). Status flag (`Bit 0 = 1`) indicating that the `DSP_FINISH` sweep is complete and output Registers 5–20 hold valid data ready to be read before writing **Reg 1**. |


---

#### 4. M_AXIS_N_Samples (AXI4-Stream Master Interface)
The `M_AXIS_N_Samples` interface implements a 24-bit AXI4-Stream Master channel operating on a **100 MHz** clock (`m_axis_n_samples_aclk`) with an active-low synchronous reset (`m_axis_n_samples_aresetn`). It connects directly to the `S_AXIS_CONFIG` slave port of the Xilinx FFT IP Core to dynamically configure the transform length ($N$), transform direction, and internal stage-scaling schedule when **Reg 2** (`FFT Sample Count`) is written (generating the 1-cycle `escritura_muestras_fft` pulse, performed while in STOP / `Reg 0 = 0`).

##### Configuration Payload Format (`TDATA[23:0]`)
Formatted according to the Xilinx LogiCORE IP Fast Fourier Transform specification (*Pipelined, Streaming I/O*, *Scaled* arithmetic, *Natural Order* output):

| Bit Field | Field Name | Value / Encoding | Description |
| :--- | :--- | :--- | :--- |
| **Bits [4:0]** | `NFFT` | Configurable (`"00101"` – `"01100"`) | 5-bit field specifying $\log_2(N)$ of the FFT frame length configured from software, supporting transform sizes from **32** (`"00101"`) up to **4096** (`"01100"`) samples. |
| **Bits [7:5]** | `PAD` | `"000"` | 3-bit zero padding to align the next control field to a byte boundary. |
| **Bit [8]** | `FWD_INV` | `'1'` | 1-bit field fixed to `'1'` to select a **Forward FFT** (non-inverse). |
| **Bits [20:9]** | `SCALE_SCH` | `"000101010101"` | 12-bit fixed internal stage-scaling schedule to prevent fixed-point overflow across butterfly stages. |
| **Bits [23:21]** | `PAD` | `"000"` | 3-bit zero padding to complete the 24-bit AXI4-Stream configuration word. |


---

#### 5. Software Execution Flow
1. **Set STOP Mode:** Write `0` to **Reg 0** (`0x00`) to keep the core idle in `RESET` (the FSM enters `RESET` on hardware reset `aresetn = '0'`).
2. **Configure Parameters:** Write the FFT sample count $N$ to **Reg 2** (`0x08`)—which triggers the 24-bit configuration word via `M_AXIS_N_Samples` to the FFT IP—followed by the minimum peak bin distance in **Reg 3** (`0x0C`) and noise power threshold in **Reg 4** (`0x10`).
3. **Start DSP Core:** Write `1` to **Reg 0** (`0x00`) to transition the FSM from `RESET` into `DSP_PW`.
4. **Stream FFT Frame:** Trigger the AXI DMA / upstream FFT pipeline to stream $N$ complex samples into `S_AXIS_Info_FFT` (the core automatically progresses through `DSP_PW` → `DSP_TOP5` → `DSP_FINISH`).
5. **Poll Completion:** Wait until **Reg 21** (`0x54`, `FINISH`) equals `1`.
6. **Read Results:** Read `Max Pw` (**Reg 5**), `Min Pw` (**Reg 6**), `P_avg` (**Reg 7**, computing $P_{\max} / P_{\text{avg}}$ in software), $-3\text{ dB}$ lobe bandwidths (**Reg 8–Reg 10**), and Top-5 peak bins/powers (**Reg 11–Reg 20**). Results remain latched in `DSP_FINISH` until reset.
7. **Stop & Acknowledge Reset for Next Frame:** Write `0` to **Reg 0** (`0x00`) so the core stays idle after reset, then perform any write to **Reg 1** (`0x04`) to generate the 1-cycle `ACK` pulse returning the FSM from `DSP_FINISH` to `RESET` and clearing output registers (`Min Pw` resets to `0xFFFFFFFF`, all others to `0`). Optionally poll **Reg 21** until it drops to `0` before reconfiguring **Reg 2**–**Reg 4** for the next frame.

![Foto5](tx1.png)
![Foto6](tx2.png)

![Foto4](ArtyA7.jpg)
