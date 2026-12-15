# PRN DSP | Spectral Peak Finder 

**Author:** Manuel Elías Fernández  
**Target Architecture:** Xilinx / AMD FPGA (Artix-7 / MicroBlaze V )  
**Interfaces:** AXI4-Stream (Slave & Master) + AXI4-Lite (Slave)  
**System Peripherals:** AXI DMA + Xilinx FFT IP + Block RAM +  AXI UART Lite 

![Foto1](BlockDesign.png)
---
## 1. IP Core Objective

This IP Core implements a hardware DSP accelerator on an FPGA for the real-time spectral analysis of **PRN (Pseudo-Random Noise)** signals from **GNSS constellations** such as **GPS** or **Galileo**. PRN sequences are deterministic, public codes transmitted continuously by each satellite so that receivers can identify, synchronize with, and **locate them**.

Processing complex frequency-domain samples delivered by an upstream FFT at **100 MHz**, the core executes the following tasks in a single synchronous sweep:
- **Top-5 Spectral Peak Detection:** Identifies and ranks the 5 highest local power peaks ($I^2 + Q^2$) exceeding a configurable noise threshold while keeping a minimum bin separation.
- **Doppler Shift Estimation:** Determines the exact frequency bin index of the main lobe's center peak, enabling the host processor to compute the Doppler frequency offset ($\Delta f_d$).
- **$-3\text{ dB}$ Lobe Bandwidth Extraction:** Using an internal **4-BRAM** power buffer, measures the $-3\text{ dB}$ (half-power) bandwidth of the **main lobe** and **both adjacent secondary lobes**—parameters controlled by the PRN chip rate ($f_{\text{chip}}$)—along with the **Spectral Peak-to-Average Power Ratio** to confirm signal presence and verify its $\text{sinc}^2(f)$ spectral signature.

---
![Foto2](OnlyIPCore_BlockDesign.png)

## 2. `S_AXIS_Info_FFT` (AXI4-Stream Slave Interface)

The `S_AXIS_Info_FFT` interface implements a 32-bit AXI4-Stream Slave channel operating on a **100 MHz** clock (`s_axis_info_fft_aclk`) with an active-low synchronous reset (`s_axis_info_fft_aresetn`). It receives continuous complex frequency-domain samples from an upstream **Xilinx Fast Fourier Transform (FFT) IP Core** configured in *Pipelined, Streaming I/O* architecture with *Scaled* fixed-point output formatting to preserve a 32-bit word width without internal overflow.

### Data Payload Format (`TDATA[31:0]`)
Each 32-bit AXI4-Stream word holds a single complex FFT bin divided into two 16-bit signed (two's complement) components:

| Bit Field | Component | Description |
| :--- | :--- | :--- |
| **`Bits [15:0]`** | **Real ($\text{Re}$ / $I$)** | 16-bit signed real part of the spectral sample. |
| **`Bits [31:16]`** | **Imaginary ($\text{Im}$ / $Q$)** | 16-bit signed imaginary part of the spectral sample. |

### Flow Control & Handshake Mechanism
Sample reception is governed by standard AXI4-Stream `TVALID`/`TREADY` handshaking coupled directly to the core's internal Finite State Machine (FSM):
- **Hardware Backpressure (`s_axis_info_fft_tready`):** Driven directly by the internal FSM status signal (`estoy_en_DSP`). `TREADY` is asserted (`'1'`) exclusively while the FSM is in the `DSP` state, and deasserted (`'0'`) during `RESET`, `DSP_FINISH`, and `RETURN_TO_RESET`. This applies automatic backpressure to pause the upstream FFT pipeline while post-processing calculations (lobe bandwidths) execute or while awaiting software acknowledgment.
- **Valid Data Processing (`s_axis_info_fft_tvalid`):** Input samples are accepted and processed—computing instantaneous power ($P = I^2 + Q^2$), storing bin power into BRAM, accumulating total spectral power, and updating the Top-5 peak detector—only on rising clock edges when `TVALID = '1'` and the FSM is in the `DSP` state.
- **Frame Synchronization (`s_axis_info_fft_tlast`):** Included on the interface for AXI4-Stream protocol compliance, while end-of-frame transitions to `DSP_FINISH` are tracked internally when the sample counter reaches $N_{\text{FFT}} - 1$.

---
![Foto3](FFT_IPCORE_Block.png) 
---

## 3. `AXI_Lite_Regs` (AXI4-Lite Slave Interface)

The `AXI_Lite_Regs` interface provides a 32-bit memory-mapped register bank (22 registers, `0x00` to `0x54`) for runtime configuration, execution control, and result readout from a host processor (e.g., MicroBlaze V or ARM Cortex-A).

### Control & Software-Configurable Registers (Read/Write)

| Register | Address Offset | Name | Access | Description |
| :--- | :--- | :--- | :--- | :--- |
| **Reg 0** | `0x00` | **DSP Execution Control** | R/W | Controls the operating state of the DSP core. **Bit 0** asserts `STOP DSP` to halt processing; **Bit 1** asserts `START DSP` to initiate execution. |
| **Reg 1** | `0x04` | **FSM Reset Acknowledge** | R/W | Triggers a state transition of the internal FSM to `RESET`. Reading this register from software after retrieving results generates an internal acknowledge pulse (`ACK`) that clears core logic for the next frame. |
| **Reg 2** | `0x08` | **FFT Sample Count ($N$)** | R/W | Defines the total number of samples processed per FFT frame (e.g., `32` to `4096`). |
| **Reg 3** | `0x0C` | **Minimum Peak Distance** | R/W | Minimum separation (in frequency bins) required between consecutive detected peaks to prevent duplicate detections within the same lobe. |
| **Reg 4** | `0x10` | **Noise Power Threshold** | R/W | Minimum instantaneous power threshold used to filter out background noise and prevent false peak detections. |

### Status & Spectral Analysis Results (Read-Only)

| Register | Address Offset | Name | Access | Description |
| :--- | :--- | :--- | :--- | :--- |
| **Reg 5** | `0x14` | **Maximum Power (`Max Pw`)** | RO | Maximum signal power detected across the processed FFT spectrum. |
| **Reg 6** | `0x18` | **Minimum Power (`Min Pw`)** | RO | Minimum signal power detected across the processed FFT spectrum. |
| **Reg 7** | `0x1C` | **Spectral Peak-to-Average Power Ratio** | RO |Ratio of the maximum detected power to the mean power across the processed FFT frame ($P_{\max} / P_{\text{avg}}$). |
| **Reg 8** | `0x20` | **Main Lobe Bandwidth (`BW 3 dB`)** | RO | $-3\text{ dB}$ bandwidth (in bins) of the main spectral lobe. |
| **Reg 9** | `0x24` | **Secondary Lobe A BW (`BW 3 dB`)** | RO | $-3\text{ dB}$ bandwidth (in bins) of adjacent secondary lobe A. |
| **Reg 10** | `0x28` | **Secondary Lobe B BW (`BW 3 dB`)** | RO | $-3\text{ dB}$ bandwidth (in bins) of adjacent secondary lobe B. |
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
| **Reg 21** | `0x54` | **Processing Done Flag (`FINISH`)** | RO | Status flag (`1` = Done) indicating that DSP processing is complete and output Registers 5–20 hold valid data ready to be read before reading **Reg 1** to reset the core. |

---

## 4. `M_AXIS_N_Samples` (AXI4-Stream Master Interface)

The `M_AXIS_N_Samples` interface implements a 24-bit AXI4-Stream Master channel operating on a **100 MHz** clock (`m_axis_n_samples_aclk`) with an active-low synchronous reset (`m_axis_n_samples_aresetn`). It connects directly to the `S_AXIS_CONFIG` slave port of the Xilinx FFT IP Core to dynamically configure the transform length ($N$), transform direction, and internal stage-scaling schedule at runtime prior to DSP execution.

### Configuration Payload Format (`TDATA[23:0]`)
Formatted according to the Xilinx LogiCORE IP Fast Fourier Transform specification (*Pipelined, Streaming I/O*, *Scaled* arithmetic, *Natural Order* output):

| Bit Field | Field Name | Value / Encoding | Description |
| :--- | :--- | :--- | :--- |
| **`Bits [4:0]`** | `NFFT` | Configurable (`"00101"` – `"01100"`) | 5-bit field specifying $\log_2(N)$ of the FFT frame length configured from software, supporting transform sizes from **32** (`"00101"`) up to **4096** (`"01100"`) samples. |
| **`Bits [7:5]`** | `PAD` | `"000"` | 3-bit zero padding to align the next control field to a byte boundary. |
| **`Bit [8]`** | `FWD_INV` | `'1'` | 1-bit field fixed to `'1'` to select a **Forward FFT** (non-inverse). |
| **`Bits [20:9]`** | `SCALE_SCH` | `"000101010101"` | 12-bit fixed internal stage-scaling schedule to prevent fixed-point overflow across butterfly stages. |
| **`Bits [23:21]`** | `PAD` | `"000"` | 3-bit zero padding to complete the 24-bit AXI4-Stream configuration word. |

---

## 5. Typical Software Execution Flow

1. **Configure Parameters:** Write the FFT sample count (`Reg 2`), minimum peak bin distance (`Reg 3`), and noise power threshold (`Reg 4`) via AXI4-Lite.
2. **Start DSP Core:** Assert `START DSP` in `Reg 0` (the core pushes the 24-bit configuration word via `M_AXIS_N_Samples` to the FFT and enters the `DSP` state).
3. **Stream FFT Frame:** Trigger the DMA / upstream pipeline to stream $N$ complex samples into `S_AXIS_Info_FFT`.
4. **Poll Completion:** Wait until `FINISH` (`Reg 21`) equals `1`.
5. **Read Results:** Read `Max Pw`, `Min Pw`, `Spectral Peak-to-Average Power Ratio`, lobe bandwidths (`Reg 8`–`Reg 10`), and Top-5 peak bins/powers (`Reg 11`–`Reg 20`).
6. **Reset for Next Frame:** Perform a simple read on `Reg 1` (`FSM Reset Acknowledge`) to clear internal registers and return the FSM to `RESET`.
---
![Foto4](ArtyA7.jpg)
