#include <stdint.h>
#include "xparameters.h"
#include "xaxidma.h"
#include "xil_cache.h"
#include "xil_printf.h"
#include <math.h>

/* AXI DMA Base Address */
#define DMA_BASEADDR    XPAR_XAXIDMA_0_BASEADDR

/* Shared BRAM buffer for DMA */
volatile uint32_t *tx_buffer = (volatile uint32_t *)0xC0000000;
XAxiDma AxiDma;
int FS = 1500;
int FM = 500;

/* Peak Finder AXI4-Lite Registers (base 0x44A00000) */
volatile uint32_t *mydir_reg0  = (volatile uint32_t *)0x44A00000; // Reg0 Start/Stop
volatile uint32_t *mydir_reg1  = (volatile uint32_t *)0x44A00004; // Reg1 Reset (read)
volatile uint32_t *mydir_reg2  = (volatile uint32_t *)0x44A00008; // Reg2 N_Samples
volatile uint32_t *mydir_reg3  = (volatile uint32_t *)0x44A0000C; // Reg3 Min_Sep
volatile uint32_t *mydir_reg4  = (volatile uint32_t *)0x44A00010; // Reg4 Threshold
volatile uint32_t *mydir_reg5  = (volatile uint32_t *)0x44A00014; // Reg5 PWmax
volatile uint32_t *mydir_reg6  = (volatile uint32_t *)0x44A00018; // Reg6 PWmin
volatile uint32_t *mydir_reg7  = (volatile uint32_t *)0x44A0001C; // Reg7 Pavg
volatile uint32_t *mydir_reg8  = (volatile uint32_t *)0x44A00020; // Reg8 BW1lobe
volatile uint32_t *mydir_reg9 = (volatile uint32_t *)0x44A00024; // Reg9 BW2lobeA
volatile uint32_t *mydir_reg10 = (volatile uint32_t *)0x44A00028; // Reg10 BW2lobeB
volatile uint32_t *mydir_reg11 = (volatile uint32_t *)0x44A0002C; // Reg11 Bin1
volatile uint32_t *mydir_reg12 = (volatile uint32_t *)0x44A00030; // Reg12 Bin2
volatile uint32_t *mydir_reg13 = (volatile uint32_t *)0x44A00034; // Reg13 Bin3
volatile uint32_t *mydir_reg14 = (volatile uint32_t *)0x44A00038; // Reg14 Bin4
volatile uint32_t *mydir_reg15 = (volatile uint32_t *)0x44A0003C; // Reg15 Bin5
volatile uint32_t *mydir_reg16 = (volatile uint32_t *)0x44A00040; // Reg16 PW1
volatile uint32_t *mydir_reg17 = (volatile uint32_t *)0x44A00044; // Reg17 PW2
volatile uint32_t *mydir_reg18 = (volatile uint32_t *)0x44A00048; // Reg18 PW3
volatile uint32_t *mydir_reg19 = (volatile uint32_t *)0x44A0004C; // Reg19 PW4
volatile uint32_t *mydir_reg20 = (volatile uint32_t *)0x44A00050; // Reg20 PW5
volatile uint32_t *regFinish_reg21   = (volatile uint32_t *)0x44A00054; // Reg21 Finish

int init_dma(void) {
    XAxiDma_Config *CfgPtr;
    int status;

    CfgPtr = XAxiDma_LookupConfig(DMA_BASEADDR);
    if (!CfgPtr) {
        xil_printf("Error: DMA not found at 0x%08x\r\n", DMA_BASEADDR);
        return XST_FAILURE;
    }

    status = XAxiDma_CfgInitialize(&AxiDma, CfgPtr);
    if (status != XST_SUCCESS) {
        xil_printf("Error initializing DMA: %d\r\n", status);
        return XST_FAILURE;
    }

    if (XAxiDma_HasSg(&AxiDma)) {
        xil_printf("Error: DMA is in Scatter-Gather mode.\r\n");
        return XST_FAILURE;
    }

    XAxiDma_IntrDisable(&AxiDma, XAXIDMA_IRQ_ALL_MASK, XAXIDMA_DMA_TO_DEVICE);
    XAxiDma_IntrDisable(&AxiDma, XAXIDMA_IRQ_ALL_MASK, XAXIDMA_DEVICE_TO_DMA);

    return XST_SUCCESS;
}

int main(void) {
    int status;

    xil_printf("\r\n--- I START Peak Finder FIRST TRANSFER ---\r\n");

    /* Initial configuration in STOP */
    *mydir_reg0 = 0;
    *mydir_reg2 = 1024; // I change the number of samples here (e.g., 256, 512, 1024, 2048, 4096)
    *mydir_reg3 = 22;
    *mydir_reg4 = 500;

    /* Dynamic variables dependent on Reg3 */
    uint32_t n_samples = *mydir_reg2;
    uint32_t tx_bytes  = (*mydir_reg2) * sizeof(uint32_t);
    uint32_t center    = n_samples / 2;

    /* I fill the buffer with a centered test pulse (16b Imag upper | 16b Real lower) */
    for (uint32_t y = 0; y < n_samples; y++) {
        int16_t real_part = 0;
        int16_t imag_part = 0;

        if (y >= (center - 16) && y < (center + 16)) {
            real_part = (y % 2 == 0) ? 16384 : -16384;
        }

        tx_buffer[y] = ((uint32_t)(uint16_t)imag_part << 16) | (uint16_t)real_part;
    }

    /* I initialize the AXI DMA */
    if (init_dma() != XST_SUCCESS) {
        return XST_FAILURE;
    }

    /* I flush the cache to memory before the transfer */
    Xil_DCacheFlushRange((UINTPTR)tx_buffer, tx_bytes);

    /* START */
    *mydir_reg0 = 1;

    /* I launch the MM2S transfer (Memory -> Peripheral) */
    status = XAxiDma_SimpleTransfer(&AxiDma, (UINTPTR)tx_buffer, tx_bytes, XAXIDMA_DMA_TO_DEVICE);
    if (status != XST_SUCCESS) {
        xil_printf("Error launching MM2S transfer: %d\r\n", status);
        return XST_FAILURE;
    } else {
        xil_printf("OK without Error launching MM2S transfer: %d\r\n", status);
    }

    /* I wait for the DMA transfer to finish */
    while (XAxiDma_Busy(&AxiDma, XAXIDMA_DMA_TO_DEVICE)) {
        /* I wait... */
    }

    xil_printf("DMA transfer completed.\r\n");

    /* I wait for the Peak Finder to finish */
    while (*regFinish_reg21 == 0) {
        /* I wait... */
    }

    if (*regFinish_reg21 == 1) {
        xil_printf("Bin1 value        : %u\r\n", *mydir_reg11);
        xil_printf("Bin2 value        : %u\r\n", *mydir_reg12);
        xil_printf("Bin3 value        : %u\r\n", *mydir_reg13);
        xil_printf("Bin4 value        : %u\r\n", *mydir_reg14);
        xil_printf("Bin5 value        : %u\r\n", *mydir_reg15);

        xil_printf("PW1 value W       : %u\r\n", *mydir_reg16);
        xil_printf("PW2 value W       : %u\r\n", *mydir_reg17);
        xil_printf("PW3 value W       : %u\r\n", *mydir_reg18);
        xil_printf("PW4 value W       : %u\r\n", *mydir_reg19);
        xil_printf("PW5 value W       : %u\r\n", *mydir_reg20);
        xil_printf("Pavg value        : %u\r\n", *mydir_reg7);
        xil_printf("PWmax value W     : %u\r\n", *mydir_reg5);
        xil_printf("PWmin value W     : %u\r\n", *mydir_reg6);
        if (*mydir_reg7 > 0) {
            xil_printf("Peak-to-Average Ratio : %u\r\n", (*mydir_reg5) / (*mydir_reg7));
        }
        xil_printf("BW1lobe value in bins  : %u\r\n", (*mydir_reg8));
        xil_printf("BW2lobeA value in bins : %u\r\n", (*mydir_reg9));
        xil_printf("BW2lobeB value in bins : %u\r\n", (*mydir_reg10));
        xil_printf("BW1lobe value in Hz    : %u\r\n", (*mydir_reg8) * FS / n_samples);
        xil_printf("BW2lobeA value in Hz   : %u\r\n", (*mydir_reg9) * FS / n_samples);
        xil_printf("BW2lobeB value in Hz   : %u\r\n", (*mydir_reg10) * FS / n_samples);

        /* I set to STOP before I reset the FSM */
        *mydir_reg0 = 0;
    }

    /* I reset values by reading Reg1 */
    if (*mydir_reg1 == 0) {
        xil_printf("\r\n--- After RESET ---\r\n");
        xil_printf("Bin1 RESET value        : %u\r\n", *mydir_reg11);
        xil_printf("Bin2 RESET value        : %u\r\n", *mydir_reg12);
        xil_printf("Bin3 RESET value        : %u\r\n", *mydir_reg13);
        xil_printf("Bin4 RESET value        : %u\r\n", *mydir_reg14);
        xil_printf("Bin5 RESET value        : %u\r\n", *mydir_reg15);

        xil_printf("PW1 RESET value         : %u\r\n", *mydir_reg16);
        xil_printf("PW2 RESET value         : %u\r\n", *mydir_reg17);
        xil_printf("PW3 RESET value         : %u\r\n", *mydir_reg18);
        xil_printf("PW4 RESET value         : %u\r\n", *mydir_reg19);
        xil_printf("PW5 RESET value         : %u\r\n", *mydir_reg20);

        xil_printf("PWmax RESET value       : %u\r\n", *mydir_reg5);
        xil_printf("PWmin RESET value       : %u\r\n", *mydir_reg6);
        xil_printf("Peak-to-Average Ratio RESET : %u\r\n", *mydir_reg7);
        xil_printf("BW1lobe RESET value     : %u\r\n", *mydir_reg8);
        xil_printf("BW2lobeA RESET value    : %u\r\n", *mydir_reg9);
        xil_printf("BW2lobeB RESET value    : %u\r\n", *mydir_reg10);
    }

    // HERE IT REMAINS IN STOP FROM THE LAST DATA READ

    xil_printf("\r\n--- I START Peak Finder SECOND TRANSFER ---\r\n");

    /* Initial configuration in STOP */
    *mydir_reg0 = 0;
    *mydir_reg2 = 512; // I change the number of samples here (e.g., 256, 512, 1024, 2048, 4096)
    *mydir_reg3 = 22;
    *mydir_reg4 = 500;
    n_samples = *mydir_reg2;
    tx_bytes  = (*mydir_reg2) * sizeof(uint32_t);
    center    = n_samples / 2;

    /* I fill the second buffer with a centered test pulse (16b Imag upper | 16b Real lower) */
    for (uint32_t y = 0; y < n_samples; y++) {
        int16_t real_part = 0;
        int16_t imag_part = 0;

        if (y >= (center - 16) && y < (center + 16)) {
            real_part = (y % 2 == 0) ? 16384 : -16384;
        }

        tx_buffer[y] = ((uint32_t)(uint16_t)imag_part << 16) | (uint16_t)real_part;
    }

    /* I flush the cache to memory before the transfer */
    Xil_DCacheFlushRange((UINTPTR)tx_buffer, tx_bytes);

    // I START THE SECOND ONE
    /* START */
    *mydir_reg0 = 1;

    /* I launch the MM2S transfer (Memory -> Peripheral) */
    status = XAxiDma_SimpleTransfer(&AxiDma, (UINTPTR)tx_buffer, tx_bytes, XAXIDMA_DMA_TO_DEVICE);
    if (status != XST_SUCCESS) {
        xil_printf("Error launching second MM2S transfer: %d\r\n", status);
        return XST_FAILURE;
    } else {
        xil_printf("OK without Error launching second transfer MM2S: %d\r\n", status);
    }

    /* I wait for the DMA transfer to finish */
    while (XAxiDma_Busy(&AxiDma, XAXIDMA_DMA_TO_DEVICE)) {
        /* I wait... */
    }

    xil_printf("DMA transfer completed.\r\n");

    /* I wait for the Peak Finder to finish */
    while (*regFinish_reg21 == 0) {
        /* I wait... */
    }

    if (*regFinish_reg21 == 1) {
        xil_printf("Bin1 value        : %u\r\n", *mydir_reg11);
        xil_printf("Bin2 value        : %u\r\n", *mydir_reg12);
        xil_printf("Bin3 value        : %u\r\n", *mydir_reg13);
        xil_printf("Bin4 value        : %u\r\n", *mydir_reg14);
        xil_printf("Bin5 value        : %u\r\n", *mydir_reg15);

        xil_printf("PW1 value W       : %u\r\n", *mydir_reg16);
        xil_printf("PW2 value W       : %u\r\n", *mydir_reg17);
        xil_printf("PW3 value W       : %u\r\n", *mydir_reg18);
        xil_printf("PW4 value W       : %u\r\n", *mydir_reg19);
        xil_printf("PW5 value W       : %u\r\n", *mydir_reg20);
        xil_printf("Pavg value        : %u\r\n", *mydir_reg7);
        xil_printf("PWmax value W     : %u\r\n", *mydir_reg5);
        xil_printf("PWmin value W     : %u\r\n", *mydir_reg6);
        if (*mydir_reg7 > 0) {
            xil_printf("Peak-to-Average Ratio : %u\r\n", (*mydir_reg5) / (*mydir_reg7));
        }
        xil_printf("BW1lobe value in bins  : %u\r\n", (*mydir_reg8));
        xil_printf("BW2lobeA value in bins : %u\r\n", (*mydir_reg9));
        xil_printf("BW2lobeB value in bins : %u\r\n", (*mydir_reg10));
        xil_printf("BW1lobe value in Hz    : %u\r\n", (*mydir_reg8) * FS / n_samples);
        xil_printf("BW2lobeA value in Hz   : %u\r\n", (*mydir_reg9) * FS / n_samples);
        xil_printf("BW2lobeB value in Hz   : %u\r\n", (*mydir_reg10) * FS / n_samples);

        /* I set to STOP before I reset the FSM */
        *mydir_reg0 = 0;
    }

    /* I reset values by reading Reg1 */
    if (*mydir_reg1 == 0) {
        xil_printf("\r\n--- After RESET ---\r\n");
        xil_printf("Bin1 RESET value        : %u\r\n", *mydir_reg11);
        xil_printf("Bin2 RESET value        : %u\r\n", *mydir_reg12);
        xil_printf("Bin3 RESET value        : %u\r\n", *mydir_reg13);
        xil_printf("Bin4 RESET value        : %u\r\n", *mydir_reg14);
        xil_printf("Bin5 RESET value        : %u\r\n", *mydir_reg15);

        xil_printf("PW1 RESET value         : %u\r\n", *mydir_reg16);
        xil_printf("PW2 RESET value         : %u\r\n", *mydir_reg17);
        xil_printf("PW3 RESET value         : %u\r\n", *mydir_reg18);
        xil_printf("PW4 RESET value         : %u\r\n", *mydir_reg19);
        xil_printf("PW5 RESET value         : %u\r\n", *mydir_reg20);

        xil_printf("PWmax RESET value       : %u\r\n", *mydir_reg5);
        xil_printf("PWmin RESET value       : %u\r\n", *mydir_reg6);
        xil_printf("Peak-to-Average Ratio RESET : %u\r\n", *mydir_reg7);
        xil_printf("BW1lobe RESET value     : %u\r\n", *mydir_reg8);
        xil_printf("BW2lobeA RESET value    : %u\r\n", *mydir_reg9);
        xil_printf("BW2lobeB RESET value    : %u\r\n", *mydir_reg10);
    }

    return 0;
}
