#include "xil_io.h"
#include "xparameters.h"
#include "ff.h"

#include "beat_sync_regs.h"
#include "bsyn_loader.h"

#ifndef XPAR_BEAT_SYNC_REGS_0_S00_AXI_BASEADDR
#error "Create the custom AXI-Lite register block or update the generated base-address macro before building."
#endif

#define BEAT_SYNC_BASE XPAR_BEAT_SYNC_REGS_0_S00_AXI_BASEADDR

int main(void)
{
    FATFS filesystem;
    FIL chart_file;
    bsyn_header_t header;
    FRESULT result;

    result = f_mount(&filesystem, "0:", 1);
    if (result != FR_OK) {
        return (int)result;
    }

    result = f_open(&chart_file, "0:/song.bsyn", FA_READ);
    if (result != FR_OK) {
        return (int)result;
    }

    result = bsy_load_header(&chart_file, &header);
    if (result != FR_OK || !bsy_header_valid(&header)) {
        f_close(&chart_file);
        return -2;
    }

    /* Stage 1 placeholder: replace with BRAM/DMA transfer and audio prefetch. */
    Xil_Out32(BEAT_SYNC_BASE + BEAT_SYNC_CHART_COUNT, header.note_count);
    Xil_Out32(BEAT_SYNC_BASE + BEAT_SYNC_CONTROL, BEAT_SYNC_CONTROL_START);

    f_close(&chart_file);
    return 0;
}
