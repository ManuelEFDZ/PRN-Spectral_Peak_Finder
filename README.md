### PRN DSP | Spectral Peak Finder
**Author:** Manuel Elías Fernández  
**Target Architecture:** Xilinx / AMD FPGA (Artix-7 / MicroBlaze V)  
**Interfaces:** AXI4-Stream (Slave & Master) + AXI4-Lite (Slave)  
**System Peripherals:** AXI DMA + Xilinx FFT IP + Block RAM + AXI UART Lite  

---

#### 1. IP Core Objective
This IP Core implements a hardware DSP accelerator on an FPGA for the real-time spectral analysis of **PRN (Pseudo-Random Noise)** signals from **GNSS constellations** such as **GPS** or **Galileo**. PRN sequences are deterministic, public codes transmitted continuously by each satellite so that receivers can identify, synchronize with, and **locate them**.

Processing complex frequency-domain samples delivered by an upstream FFT at **100 MHz**, the core executes the following tasks in a single synchronous sweep followed by deterministic BRAM post-processing:
* **Top-5 Spectral Peak Detection:** Identifies and ranks the 5 highest local power peaks ($I^2 + Q^2$) exceeding a configurable noise threshold while enforcing a minimum bin separation.
* **Doppler Shift Estimation:** Determines the exact frequency bin index of the main lobe's center peak, enabling the host processor to compute the Doppler frequency offset ($\Delta f_d$).
* **$-3\text{ dB}$ Lobe Bandwidth & Mean Power Extraction:** Using an internal **4-BRAM** power buffer (up to 4096 32-bit bins), measures the $-3\text{ dB}$ (half-power) bandwidth of the **main lobe** and **both adjacent secondary lobes**—parameters governed by the PRN chip rate ($f_{\text{chip}}$)—along with the **Mean Spectral Power ($P_{\text{avg}}$)** so the host processor can evaluate the **Spectral Peak-to-Average Power Ratio ($P_{\max} / P_{\text{avg}}$)** to confirm signal presence and verify its $\text{sinc}^2(f)$ spectral signature.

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
Sample ingestion and post-processing are governed by an AXI4-Stream handshake (`TVALID`/`TREADY`) paired with a 3-state internal Finite State Machine (`RESET`, `DSP`, `DSP_FINISH`):
* **Stream Handshake (`s_axis_info_fft_tready` / `tvalid`):** `TREADY` mirrors `TVALID` to acknowledge incoming AXI4-Stream transfers without stalling the upstream pipeline. On each rising clock edge with `TVALID = '1'`, the slave registers $I$ and $Q$ and asserts an internal `dato_valid` pulse for one cycle.
* **Real-Time Sweep (`DSP` state):** While `Reg 0` bit 0 is asserted (`'1'`), each valid sample computes instantaneous power ($P = I^2 + Q^2$), writes the bin power into the internal BRAM, accumulates total spectral power (`Pw_Acumulada`), updates `Min Pw`, and tracks the Top-5 peaks.
* **Frame Synchronization & Post-Processing (`DSP_FINISH` state):** `s_axis_info_fft_tlast` is included on the port for AXI4-Stream compliance, while end-of-frame transition to `DSP_FINISH` is triggered internally once the sample counter reaches $N_{\text{FFT}} - 1$. During `DSP_FINISH`, the core sweeps the stored BRAM spectrum (bins `0` to $N - 1$) to compute the $-3\text{ dB}$ lobe bandwidths (`Reg 8`–`Reg 10`), derives `P_avg` (`Reg 7`) by right-shifting accumulated power by $\log_2(N)$ bits, and asserts `FINISH` (`Reg 21`).

---

#### 3. AXI_Lite_Regs (AXI4-Lite Slave Interface)
The `AXI_Lite_Regs` interface provides a 32-bit memory-mapped register bank (**22 registers total**, 0-indexed from **Reg 0** to **Reg 21**, byte offsets `0x00` to `0x54`) for runtime configuration, execution control, and result readout from a host processor (e.g., MicroBlaze V or ARM Cortex-A).

##### Control & Software-Configurable Registers
| Register | Address Offset | Name | Access | Description |
| :--- | :--- | :--- | :--- | :--- |
| **Reg 0** | `0x00` | **DSP Execution Control** | R/W | 1-bit execution control (`Bit 0`): write `1` to **START** DSP processing; write `0` to **STOP** and hold the FSM in `RESET`. Must be set to `0` before reading **Reg 1** so the core remains idle in `RESET` between frames. |
| **Reg 1** | `0x04` | **FSM Reset Acknowledge** | RO (Read-Trigger) | Performing any AXI4-Lite read on `0x04` (regardless of the returned value) generates a 1-cycle hardware `ACK` pulse that returns the FSM from `DSP_FINISH` to `RESET`, clears output registers, and re-arms `M_AXIS_N_Samples` for the next frame. |
| **Reg 2** | `0x
