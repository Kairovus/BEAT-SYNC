#include "xil_io.h"
#include "xil_printf.h"
#include "xparameters.h"
#include "sleep.h"
#include "ff.h"

#include "beat_sync_regs.h"
#include "bsyn_loader.h"
#include "demo_chart_data.h"

/*
 * Resolve AXI-Lite control/status and chart BRAM base addresses from Vivado/Vitis
 * xparameters.h (supporting both SDT and legacy macro naming conventions).
 */
#ifndef BEAT_SYNC_REGS_BASE
#if defined(XPAR_BEAT_SYNC_CORE_0_BASEADDR)
#define BEAT_SYNC_REGS_BASE XPAR_BEAT_SYNC_CORE_0_BASEADDR
#elif defined(XPAR_BEAT_SYNC_REGS_0_S00_AXI_BASEADDR)
#define BEAT_SYNC_REGS_BASE XPAR_BEAT_SYNC_REGS_0_S00_AXI_BASEADDR
#else
#error "Generate beat_sync_core_0 in Vivado (XPAR_BEAT_SYNC_CORE_0_BASEADDR) or define BEAT_SYNC_REGS_BASE."
#endif
#endif

#ifndef BEAT_SYNC_BRAM_BASE
#if defined(XPAR_AXI_BRAM_CTRL_0_BASEADDR)
#define BEAT_SYNC_BRAM_BASE XPAR_AXI_BRAM_CTRL_0_BASEADDR
#elif defined(XPAR_AXI_BRAM_CTRL_0_S_AXI_BASEADDR)
#define BEAT_SYNC_BRAM_BASE XPAR_AXI_BRAM_CTRL_0_S_AXI_BASEADDR
#elif defined(XPAR_BEAT_SYNC_CHART_BRAM_CTRL_S_AXI_BASEADDR)
#define BEAT_SYNC_BRAM_BASE XPAR_BEAT_SYNC_CHART_BRAM_CTRL_S_AXI_BASEADDR
#else
#error "Generate axi_bram_ctrl_0 in Vivado (XPAR_AXI_BRAM_CTRL_0_BASEADDR) or define BEAT_SYNC_BRAM_BASE."
#endif
#endif

#define BEAT_SYNC_CHART_BUF_BYTES \
    (BSYN_HEADER_BYTES + (BEAT_SYNC_DEFAULT_MAX_NOTES * BSYN_RECORD_BYTES))

static uint8_t g_chart_buffer[BEAT_SYNC_CHART_BUF_BYTES];

static void ps_write_reg32(void *ctx, uint32_t reg_offset, uint32_t value)
{
    (void)ctx;
    Xil_Out32((UINTPTR)(BEAT_SYNC_REGS_BASE + reg_offset), value);
}

static uint32_t ps_read_reg32(void *ctx, uint32_t reg_offset)
{
    (void)ctx;
    return Xil_In32((UINTPTR)(BEAT_SYNC_REGS_BASE + reg_offset));
}

static void ps_write_bram32(void *ctx, uint32_t byte_offset, uint32_t value)
{
    (void)ctx;
    Xil_Out32((UINTPTR)(BEAT_SYNC_BRAM_BASE + byte_offset), value);
}

static int try_load_sd_chart(size_t *out_len)
{
    FATFS filesystem;
    FIL chart_file;
    FRESULT fs_result;
    bsyn_status_t read_status;

    fs_result = f_mount(&filesystem, "0:", 1);
    if (fs_result != FR_OK) {
        return 0;
    }

    fs_result = f_open(&chart_file, "0:/song.bsyn", FA_READ);
    if (fs_result != FR_OK) {
        return 0;
    }

    read_status = bsyn_read_file_all(&chart_file, g_chart_buffer, sizeof(g_chart_buffer), out_len);
    f_close(&chart_file);
    return (read_status == BSYN_OK);
}

int main(void)
{
    const uint8_t *chart_ptr = g_demo_chart_bsyn;
    size_t chart_bytes = sizeof(g_demo_chart_bsyn);
    bsyn_header_t header;
    bsyn_pl_io_t pl_io;
    bsyn_status_t load_status;
    uint32_t last_state = 0xFFFFFFFFu;

    xil_printf("\r\n=== BEAT//SYNC PS Loader ===\r\n");
    xil_printf("REGS=0x%08lx BRAM=0x%08lx\r\n",
               (unsigned long)BEAT_SYNC_REGS_BASE,
               (unsigned long)BEAT_SYNC_BRAM_BASE);

    if (try_load_sd_chart(&chart_bytes)) {
        chart_ptr = g_chart_buffer;
        xil_printf("Loaded 0:/song.bsyn from SD card (%lu bytes)\r\n", (unsigned long)chart_bytes);
    } else {
        xil_printf("SD 0:/song.bsyn unavailable; using embedded demo_4k.bsyn (%lu bytes)\r\n",
                   (unsigned long)chart_bytes);
    }

    pl_io.ctx = NULL;
    pl_io.write_reg32 = ps_write_reg32;
    pl_io.read_reg32 = ps_read_reg32;
    pl_io.write_bram32 = ps_write_bram32;

    load_status = bsyn_load_chart_to_pl(
        chart_ptr,
        chart_bytes,
        &pl_io,
        BEAT_SYNC_DEFAULT_MAX_NOTES,
        BEAT_SYNC_DEFAULT_POLL_LIMIT,
        1,
        &header);

    if (load_status != BSYN_OK) {
        xil_printf("ERROR: bsyn_load_chart_to_pl failed with code %d\r\n", (int)load_status);
        return (int)load_status;
    }

    xil_printf("Chart committed & started: %lu notes, %lu ms\r\n",
               (unsigned long)header.note_count,
               (unsigned long)header.duration_ms);

    /* Monitor gameplay telemetry and automatically replay after results pause. */
    while (1) {
        uint32_t status = ps_read_reg32(NULL, BEAT_SYNC_STATUS);
        uint32_t state = status & BEAT_SYNC_STATUS_STATE_MASK;
        uint32_t score = ps_read_reg32(NULL, BEAT_SYNC_SCORE);
        uint32_t combo_info = ps_read_reg32(NULL, BEAT_SYNC_COMBO_INFO);
        uint32_t combo = combo_info & 0xFFFFu;
        uint32_t max_combo = (combo_info >> 16) & 0xFFFFu;

        if (state != last_state) {
            xil_printf("STATE=%lu SCORE=%lu COMBO=%lu MAX_COMBO=%lu\r\n",
                       (unsigned long)state,
                       (unsigned long)score,
                       (unsigned long)combo,
                       (unsigned long)max_combo);
            last_state = state;

            if (state == 4u) { /* STATE_RESULTS */
                sleep(3);
                xil_printf("Replaying chart...\r\n");
                ps_write_reg32(NULL, BEAT_SYNC_CONTROL, BEAT_SYNC_CONTROL_LOAD_COMMIT);
                usleep(1000);
                ps_write_reg32(NULL, BEAT_SYNC_CONTROL, BEAT_SYNC_CONTROL_START);
            }
        }
        usleep(50000);
    }

    return 0;
}
