#include "xil_cache.h"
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

/*
 * DDR3 JTAG staging addresses (512 MB Zybo Z7-10 DDR3, well above ELF code/heap).
 * scripts/run_song_jtag.tcl stages optional BSYN chart and raw 48828 Hz 16-bit
 * packed stereo PCM samples here before starting ARM#0.
 */
#define BEAT_SYNC_JTAG_HDR_ADDR    0x0FF00000u
#define BEAT_SYNC_JTAG_CHART_ADDR  0x0FF10000u
#define BEAT_SYNC_JTAG_AUDIO_ADDR  0x10000000u
#define BEAT_SYNC_JTAG_MAGIC       0x42534155u /* "BSAU" */
#define BEAT_SYNC_MAX_AUDIO_SAMPS  (64u * 1024u * 1024u) /* up to 256 MB (~22 min) */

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

static void wait_audio_codec_ready(void)
{
    uint32_t waited_ms = 0u;
    while (waited_ms < 250u) {
        uint32_t st = ps_read_reg32(NULL, BEAT_SYNC_AUDIO_FIFO_STATUS);
        if ((st & BEAT_SYNC_AUDIO_INIT_DONE) != 0u) {
            xil_printf("SSM2603 codec ready (err=%lu)\r\n",
                       (unsigned long)((st & BEAT_SYNC_AUDIO_INIT_ERR) != 0u));
            return;
        }
        usleep(1000);
        waited_ms++;
    }
    xil_printf("WARNING: SSM2603 codec init timeout\r\n");
}

static void feed_audio_fifo(
    const uint32_t *audio_buf,
    uint32_t total_samples,
    uint32_t *cursor,
    uint32_t target_fill)
{
    uint32_t st;
    uint32_t count;

    if (audio_buf == NULL || *cursor >= total_samples) {
        return;
    }

    st = ps_read_reg32(NULL, BEAT_SYNC_AUDIO_FIFO_STATUS);
    count = st & BEAT_SYNC_AUDIO_COUNT_MASK;
    while (count < target_fill && *cursor < total_samples) {
        ps_write_reg32(NULL, BEAT_SYNC_AUDIO_FIFO_DATA, audio_buf[*cursor]);
        (*cursor)++;
        count++;
    }
}

int main(void)
{
    const uint8_t *chart_ptr = g_demo_chart_bsyn;
    size_t chart_bytes = sizeof(g_demo_chart_bsyn);
    const uint32_t *audio_buf = NULL;
    uint32_t audio_total_samples = 0u;
    uint32_t audio_cursor = 0u;
    int chart_loaded_from_jtag = 0;

    bsyn_header_t header;
    bsyn_pl_io_t pl_io;
    bsyn_status_t load_status;
    uint32_t last_state = 0xFFFFFFFFu;
    uint32_t status_poll_div = 0u;

    xil_printf("\r\n=== BEAT//SYNC PS Loader + DDR3 PCM Audio ===\r\n");
    xil_printf("REGS=0x%08lx BRAM=0x%08lx\r\n",
               (unsigned long)BEAT_SYNC_REGS_BASE,
               (unsigned long)BEAT_SYNC_BRAM_BASE);

    /* Check DDR3 JTAG staging header first (no microSD needed). */
    Xil_DCacheInvalidateRange((INTPTR)BEAT_SYNC_JTAG_HDR_ADDR, 64u);
    {
        const volatile uint32_t *jtag_hdr = (const volatile uint32_t *)BEAT_SYNC_JTAG_HDR_ADDR;
        if (jtag_hdr[0] == BEAT_SYNC_JTAG_MAGIC) {
            uint32_t staged_chart_bytes = jtag_hdr[1];
            uint32_t staged_audio_samps = jtag_hdr[2];

            if (staged_chart_bytes >= BSYN_HEADER_BYTES &&
                staged_chart_bytes <= sizeof(g_chart_buffer)) {
                Xil_DCacheInvalidateRange((INTPTR)BEAT_SYNC_JTAG_CHART_ADDR, staged_chart_bytes);
                chart_ptr = (const uint8_t *)BEAT_SYNC_JTAG_CHART_ADDR;
                chart_bytes = (size_t)staged_chart_bytes;
                chart_loaded_from_jtag = 1;
                xil_printf("Using JTAG DDR3 chart (%lu bytes)\r\n", (unsigned long)chart_bytes);
            }

            if (staged_audio_samps > 0u && staged_audio_samps <= BEAT_SYNC_MAX_AUDIO_SAMPS) {
                Xil_DCacheInvalidateRange((INTPTR)BEAT_SYNC_JTAG_AUDIO_ADDR, staged_audio_samps * 4u);
                audio_buf = (const uint32_t *)BEAT_SYNC_JTAG_AUDIO_ADDR;
                audio_total_samples = staged_audio_samps;
                xil_printf("Using JTAG DDR3 PCM audio (%lu stereo samples @ 48828 Hz)\r\n",
                           (unsigned long)audio_total_samples);
            }
        }
    }

    if (!chart_loaded_from_jtag) {
        if (try_load_sd_chart(&chart_bytes)) {
            chart_ptr = g_chart_buffer;
            xil_printf("Loaded 0:/song.bsyn from SD card (%lu bytes)\r\n", (unsigned long)chart_bytes);
        } else {
            xil_printf("SD 0:/song.bsyn unavailable; using embedded demo_4k.bsyn (%lu bytes)\r\n",
                       (unsigned long)chart_bytes);
        }
    }

    pl_io.ctx = NULL;
    pl_io.write_reg32 = ps_write_reg32;
    pl_io.read_reg32 = ps_read_reg32;
    pl_io.write_bram32 = ps_write_bram32;

    /* Commit chart without starting yet so audio codec + FIFO prefill align with t=0. */
    load_status = bsyn_load_chart_to_pl(
        chart_ptr,
        chart_bytes,
        &pl_io,
        BEAT_SYNC_DEFAULT_MAX_NOTES,
        BEAT_SYNC_DEFAULT_POLL_LIMIT,
        0,
        &header);

    if (load_status != BSYN_OK) {
        xil_printf("ERROR: bsyn_load_chart_to_pl failed with code %d\r\n", (int)load_status);
        return (int)load_status;
    }

    wait_audio_codec_ready();
    audio_cursor = 0u;
    feed_audio_fifo(audio_buf, audio_total_samples, &audio_cursor, 512u);

    ps_write_reg32(NULL, BEAT_SYNC_CONTROL, BEAT_SYNC_CONTROL_START);
    xil_printf("Chart & audio started: %lu notes, %lu ms\r\n",
               (unsigned long)header.note_count,
               (unsigned long)header.duration_ms);

    /* Continuously stream PCM audio to PL FIFO (~1 ms cadence) and monitor gameplay state. */
    while (1) {
        uint32_t status = ps_read_reg32(NULL, BEAT_SYNC_STATUS);
        uint32_t state = status & BEAT_SYNC_STATUS_STATE_MASK;

        if (state == 2u) { /* STATE_PLAYING */
            feed_audio_fifo(audio_buf, audio_total_samples, &audio_cursor, 896u);
        }

        if (state != last_state) {
            uint32_t score = ps_read_reg32(NULL, BEAT_SYNC_SCORE);
            uint32_t combo_info = ps_read_reg32(NULL, BEAT_SYNC_COMBO_INFO);
            uint32_t combo = combo_info & 0xFFFFu;
            uint32_t max_combo = (combo_info >> 16) & 0xFFFFu;

            xil_printf("STATE=%lu SCORE=%lu COMBO=%lu MAX_COMBO=%lu\r\n",
                       (unsigned long)state,
                       (unsigned long)score,
                       (unsigned long)combo,
                       (unsigned long)max_combo);
            last_state = state;

            if (state == 4u) { /* STATE_RESULTS */
                sleep(3);
                xil_printf("Replaying chart & audio...\r\n");
                ps_write_reg32(NULL, BEAT_SYNC_CONTROL, BEAT_SYNC_CONTROL_LOAD_COMMIT);
                usleep(1000);
                audio_cursor = 0u;
                feed_audio_fifo(audio_buf, audio_total_samples, &audio_cursor, 512u);
                ps_write_reg32(NULL, BEAT_SYNC_CONTROL, BEAT_SYNC_CONTROL_START);
            }
        }

        if ((++status_poll_div & 0x3Fu) == 0u) {
            /* Keep polling loop responsive without starving the 21 ms audio FIFO. */
        }
        usleep(1000);
    }

    return 0;
}
