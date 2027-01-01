


#include <stdint.h>
#include "xparameters.h"
#include "xaxidma.h"
#include "xil_cache.h"
#include "xil_printf.h"
#include <math.h>





/* Dirección base del AXI DMA */
#define DMA_BASEADDR    XPAR_XAXIDMA_0_BASEADDR



/* Buffer en BRAM compartida para el DMA */
volatile uint32_t *tx_buffer = (volatile uint32_t *)0xC0000000;
XAxiDma AxiDma;
int FS = 1500;
int FM = 500;

/* Registros AXI4-Lite del Peak Finder (base 0x44A00000, mapa de 22 registros) */
volatile uint32_t *mydir_reg0  = (volatile uint32_t *)0x44A00000; // Reg0  Start/Stop
volatile uint32_t *mydir_reg1  = (volatile uint32_t *)0x44A00004; // Reg1  Reset (escritura), cuando se escribe en el se pone a 1 
volatile uint32_t *mydir_reg2  = (volatile uint32_t *)0x44A00008; // Reg2  N_Muestras
volatile uint32_t *mydir_reg3  = (volatile uint32_t *)0x44A0000C; // Reg3  Min_Sep
volatile uint32_t *mydir_reg4  = (volatile uint32_t *)0x44A00010; // Reg4  Umbral
volatile uint32_t *mydir_reg5  = (volatile uint32_t *)0x44A00014; // Reg5  PWmax
volatile uint32_t *mydir_reg6  = (volatile uint32_t *)0x44A00018; // Reg6  PWmin
volatile uint32_t *mydir_reg7  = (volatile uint32_t *)0x44A0001C; // Reg7  Pmedia
volatile uint32_t *mydir_reg8  = (volatile uint32_t *)0x44A00020; // Reg8  BW1lobulo
volatile uint32_t *mydir_reg9  = (volatile uint32_t *)0x44A00024; // Reg9  BW2lobuloA
volatile uint32_t *mydir_reg10 = (volatile uint32_t *)0x44A00028; // Reg10 BW2lobuloB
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
volatile uint32_t *regFinish   = (volatile uint32_t *)0x44A00054; // Reg21 Finish

int init_dma(void) {
    XAxiDma_Config *CfgPtr;
    int status;

    CfgPtr = XAxiDma_LookupConfig(DMA_BASEADDR);
    if (!CfgPtr) {
        xil_printf("Error: No se encontro el DMA en 0x%08x\r\n", DMA_BASEADDR);
        return XST_FAILURE;
    }

    status = XAxiDma_CfgInitialize(&AxiDma, CfgPtr);
    if (status != XST_SUCCESS) {
        xil_printf("Error inicializando el DMA: %d\r\n", status);
        return XST_FAILURE;
    }

    if (XAxiDma_HasSg(&AxiDma)) {
        xil_printf("Error: El DMA esta en modo Scatter-Gather.\r\n");
        return XST_FAILURE;
    }

    XAxiDma_IntrDisable(&AxiDma, XAXIDMA_IRQ_ALL_MASK, XAXIDMA_DMA_TO_DEVICE);
    XAxiDma_IntrDisable(&AxiDma, XAXIDMA_IRQ_ALL_MASK, XAXIDMA_DEVICE_TO_DMA);

    return XST_SUCCESS;
}

int main(void) {
    int status;

    


    xil_printf("\r\n--- Iniciando Peak Finder PRIMERA TRANSFERENCIA ---\r\n");

    
    /* Configuración inicial en STOP */
    *mydir_reg0 = 0;
    *mydir_reg2 = 1024; // Número de muestras (ej. 256, 512, 1024, 2048, 4096)
    *mydir_reg3 = 22;
    *mydir_reg4 = 500;
    /* Variables dinámicas dependientes de Reg2 (N_Muestras) */
     uint32_t n_samples = *mydir_reg2;
     uint32_t tx_bytes  = (*mydir_reg2) * sizeof(uint32_t);
     uint32_t centro    = n_samples / 2;


       /* Rellenar el buffer con pulso de prueba centrado (16b Imag arriba | 16b Real abajo) */
    for (uint32_t y = 0; y < n_samples; y++) {
        int16_t real_part = 0;
        int16_t imag_part = 0;

        if (y >= (centro - 16) && y < (centro + 16)) {
            real_part = (y % 2 == 0) ? 16384 : -16384;
        }

        tx_buffer[y] = ((uint32_t)(uint16_t)imag_part << 16) | (uint16_t)real_part;
    }

    /* Inicializar el AXI DMA */
    if (init_dma() != XST_SUCCESS) {
        return XST_FAILURE;
    }

    /* Volcar caché a memoria antes de la transferencia */
    Xil_DCacheFlushRange((UINTPTR)tx_buffer, tx_bytes);

    /* START */
    *mydir_reg0 = 1;

    /* Lanzar transferencia MM2S (Memoria -> Periférico) */
    status = XAxiDma_SimpleTransfer(&AxiDma, (UINTPTR)tx_buffer, tx_bytes, XAXIDMA_DMA_TO_DEVICE);
    if (status != XST_SUCCESS) {
        xil_printf("Error al lanzar transferencia MM2S: %d\r\n", status);
        return XST_FAILURE;
    } else {
        xil_printf("BIEN sin Error al lanzar transferencia MM2S: %d\r\n", status);
    }

    /* Esperar a que termine la transferencia DMA */
    while (XAxiDma_Busy(&AxiDma, XAXIDMA_DMA_TO_DEVICE)) {
        /* Esperando... */
    }

    xil_printf("Transferencia DMA completada.\r\n");

    /* Esperar a que el Peak Finder termine */
    while (*regFinish == 0) {
        /* Esperando... */
    }

    if (*regFinish == 1) {

        xil_printf("Valor de Bin1       : %u\r\n", *mydir_reg11);
        xil_printf("Valor de Bin2       : %u\r\n", *mydir_reg12);
        xil_printf("Valor de Bin3       : %u\r\n", *mydir_reg13);
        xil_printf("Valor de Bin4       : %u\r\n", *mydir_reg14);
        xil_printf("Valor de Bin5       : %u\r\n", *mydir_reg15);

        xil_printf("Valor de PW1 W      : %u\r\n", *mydir_reg16);
        xil_printf("Valor de PW2 W      : %u\r\n", *mydir_reg17);
        xil_printf("Valor de PW3 W      : %u\r\n", *mydir_reg18);
        xil_printf("Valor de PW4 W      : %u\r\n", *mydir_reg19);
        xil_printf("Valor de PW5 W      : %u\r\n", *mydir_reg20);
        xil_printf("Valor de Pmedia     : %u\r\n", *mydir_reg7);
        xil_printf("Valor de PWmax  W   : %u\r\n", *mydir_reg5);
        xil_printf("Valor de PWmin  W   : %u\r\n", *mydir_reg6);
        if (*mydir_reg7 > 0) {
            xil_printf("Relacion PICO MEDIA          : %u\r\n", (*mydir_reg5) / (*mydir_reg7));
        }
        xil_printf("Valor de BW1lobulo  en bines : %u\r\n", *mydir_reg8);
        xil_printf("Valor de BW2lobuloA en bines : %u\r\n", *mydir_reg9);
        xil_printf("Valor de BW2lobuloB en bines : %u\r\n", *mydir_reg10);
        xil_printf("Valor de BW1lobulo  en Hz    : %u\r\n", (*mydir_reg8) * FS / n_samples);
        xil_printf("Valor de BW2lobuloA en Hz    : %u\r\n", (*mydir_reg9) * FS / n_samples);
        xil_printf("Valor de BW2lobuloB en Hz    : %u\r\n", (*mydir_reg10) * FS / n_samples);

        /* Poner en STOP antes de resetear la FSM */
            *mydir_reg0 = 0;

        
    }

    /* Reset de valores escribiendo  Reg1 */
	*mydir_reg1 = 24;    // Valor claramente random 
        xil_printf("\r\n--- Despues de RESET ---\r\n");
        xil_printf("Valor de Bin1 RESET       : %u\r\n", *mydir_reg11);
        xil_printf("Valor de Bin2 RESET       : %u\r\n", *mydir_reg12);
        xil_printf("Valor de Bin3 RESET       : %u\r\n", *mydir_reg13);
        xil_printf("Valor de Bin4 RESET       : %u\r\n", *mydir_reg14);
        xil_printf("Valor de Bin5 RESET       : %u\r\n", *mydir_reg15);

        xil_printf("Valor de PW1 RESET        : %u\r\n", *mydir_reg16);
        xil_printf("Valor de PW2 RESET        : %u\r\n", *mydir_reg17);
        xil_printf("Valor de PW3 RESET        : %u\r\n", *mydir_reg18);
        xil_printf("Valor de PW4 RESET        : %u\r\n", *mydir_reg19);
        xil_printf("Valor de PW5 RESET        : %u\r\n", *mydir_reg20);

        xil_printf("Valor de PWmax RESET      : %u\r\n", *mydir_reg5);
        xil_printf("Valor de PWmin RESET      : %u\r\n", *mydir_reg6);
        xil_printf("Valor de Pmedia RESET     : %u\r\n", *mydir_reg7);
        xil_printf("Valor de BW1lobulo RESET  : %u\r\n", *mydir_reg8);
        xil_printf("Valor de BW2lobuloA RESET : %u\r\n", *mydir_reg9);
        xil_printf("Valor de BW2lobuloB RESET : %u\r\n", *mydir_reg10);

    // ya tengo el stop de la primera
    
    // conf
    /* Configuración inicial en STOP */
    *mydir_reg0 = 0;
    *mydir_reg2 = 512; // Número de muestras (ej. 256, 512, 1024, 2048, 4096)
    *mydir_reg3 = 22;
    *mydir_reg4 = 500;
    /* Variables dinámicas dependientes de Reg2 (N_Muestras) */
      n_samples = *mydir_reg2;
      tx_bytes  = (*mydir_reg2) * sizeof(uint32_t);
      centro    = n_samples / 2;


       /* Rellenar el buffer con pulso de prueba centrado (16b Imag arriba | 16b Real abajo) */
    for (uint32_t y = 0; y < n_samples; y++) {
        int16_t real_part = 0;
        int16_t imag_part = 0;

        if (y >= (centro - 16) && y < (centro + 16)) {
            real_part = (y % 2 == 0) ? 16384 : -16384;
        }

        tx_buffer[y] = ((uint32_t)(uint16_t)imag_part << 16) | (uint16_t)real_part;
    }

    /* Inicializar el AXI DMA */
    if (init_dma() != XST_SUCCESS) {
        return XST_FAILURE;
    }

    /* Volcar caché a memoria antes de la transferencia */
    Xil_DCacheFlushRange((UINTPTR)tx_buffer, tx_bytes);
    /* START */
    *mydir_reg0 = 1;
        xil_printf("\r\n--- Iniciando Peak Finder Segunda TRANSFERENCIA ---\r\n");


    /* Lanzar transferencia MM2S (Memoria -> Periférico) */
    status = XAxiDma_SimpleTransfer(&AxiDma, (UINTPTR)tx_buffer, tx_bytes, XAXIDMA_DMA_TO_DEVICE);
    if (status != XST_SUCCESS) {
        xil_printf("Error al lanzar transferencia MM2S: %d\r\n", status);
        return XST_FAILURE;
    } else {
        xil_printf("BIEN sin Error al lanzar transferencia MM2S: %d\r\n", status);
    }

    /* Esperar a que termine la transferencia DMA */
    while (XAxiDma_Busy(&AxiDma, XAXIDMA_DMA_TO_DEVICE)) {
        /* Esperando... */
    }

    xil_printf("Transferencia DMA completada.\r\n");

    /* Esperar a que el Peak Finder termine */
    while (*regFinish == 0) {
        /* Esperando... */
    }

    if (*regFinish == 1) {

        xil_printf("Valor de Bin1       : %u\r\n", *mydir_reg11);
        xil_printf("Valor de Bin2       : %u\r\n", *mydir_reg12);
        xil_printf("Valor de Bin3       : %u\r\n", *mydir_reg13);
        xil_printf("Valor de Bin4       : %u\r\n", *mydir_reg14);
        xil_printf("Valor de Bin5       : %u\r\n", *mydir_reg15);

        xil_printf("Valor de PW1 W      : %u\r\n", *mydir_reg16);
        xil_printf("Valor de PW2 W      : %u\r\n", *mydir_reg17);
        xil_printf("Valor de PW3 W      : %u\r\n", *mydir_reg18);
        xil_printf("Valor de PW4 W      : %u\r\n", *mydir_reg19);
        xil_printf("Valor de PW5 W      : %u\r\n", *mydir_reg20);
        xil_printf("Valor de Pmedia     : %u\r\n", *mydir_reg7);
        xil_printf("Valor de PWmax  W   : %u\r\n", *mydir_reg5);
        xil_printf("Valor de PWmin  W   : %u\r\n", *mydir_reg6);
        if (*mydir_reg7 > 0) {
            xil_printf("Relacion PICO MEDIA          : %u\r\n", (*mydir_reg5) / (*mydir_reg7));
        }
        xil_printf("Valor de BW1lobulo  en bines : %u\r\n", *mydir_reg8);
        xil_printf("Valor de BW2lobuloA en bines : %u\r\n", *mydir_reg9);
        xil_printf("Valor de BW2lobuloB en bines : %u\r\n", *mydir_reg10);
        xil_printf("Valor de BW1lobulo  en Hz    : %u\r\n", (*mydir_reg8) * FS / n_samples);
        xil_printf("Valor de BW2lobuloA en Hz    : %u\r\n", (*mydir_reg9) * FS / n_samples);
        xil_printf("Valor de BW2lobuloB en Hz    : %u\r\n", (*mydir_reg10) * FS / n_samples);

        /* Poner en STOP antes de resetear la FSM */
            *mydir_reg0 = 0;

        
    }

    /* Reset de valores escribiendo  Reg1 */
	*mydir_reg1 = 24;    // Valor claramente random 
        xil_printf("\r\n--- Despues de RESET ---\r\n");
        xil_printf("Valor de Bin1 RESET       : %u\r\n", *mydir_reg11);
        xil_printf("Valor de Bin2 RESET       : %u\r\n", *mydir_reg12);
        xil_printf("Valor de Bin3 RESET       : %u\r\n", *mydir_reg13);
        xil_printf("Valor de Bin4 RESET       : %u\r\n", *mydir_reg14);
        xil_printf("Valor de Bin5 RESET       : %u\r\n", *mydir_reg15);

        xil_printf("Valor de PW1 RESET        : %u\r\n", *mydir_reg16);
        xil_printf("Valor de PW2 RESET        : %u\r\n", *mydir_reg17);
        xil_printf("Valor de PW3 RESET        : %u\r\n", *mydir_reg18);
        xil_printf("Valor de PW4 RESET        : %u\r\n", *mydir_reg19);
        xil_printf("Valor de PW5 RESET        : %u\r\n", *mydir_reg20);

        xil_printf("Valor de PWmax RESET      : %u\r\n", *mydir_reg5);
        xil_printf("Valor de PWmin RESET      : %u\r\n", *mydir_reg6);
        xil_printf("Valor de Pmedia RESET     : %u\r\n", *mydir_reg7);
        xil_printf("Valor de BW1lobulo RESET  : %u\r\n", *mydir_reg8);
        xil_printf("Valor de BW2lobuloA RESET : %u\r\n", *mydir_reg9);
        xil_printf("Valor de BW2lobuloB RESET : %u\r\n", *mydir_reg10);


    
}
