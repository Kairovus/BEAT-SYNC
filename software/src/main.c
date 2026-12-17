#include "xil_cache.h"
#include "xil_io.h"
#include "xil_printf.h"
#include "xparameters.h"
#include "xiltimer.h"
#include "sleep.h"
#include "ff.h"

#include <string.h>

#include "beat_sync_regs.h"
#include "bsyn_loader.h"
#include "demo_chart_data.h"
#include "hid_keyboard.h"
#include "sd_audio_stream.h"
#include "song_library.h"
#include "zynq_ehci_kbd.h"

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

#ifndef BEAT_SYNC_USB0_BASE
#if defined(XPAR_XUSBPS_0_BASEADDR)
#define BEAT_SYNC_USB0_BASE XPAR_XUSBPS_0_BASEADDR
#elif defined(XPAR_USB0_BASEADDR)
#define BEAT_SYNC_USB0_BASE XPAR_USB0_BASEADDR
#else
#define BEAT_SYNC_USB0_BASE 0xE0002000u
#endif
#endif

#define BEAT_SYNC_CHART_BUF_BYTES \
    (BSYN_HEADER_BYTES + (BEAT_SYNC_DEFAULT_MAX_NOTES * BSYN_RECORD_BYTES))

/*
 * Optional DDR3 JTAG staging addresses preserved for development/debugging
 * (scripts/run_song_jtag.tcl). Standalone microSD boot does not use these.
 */
#define BEAT_SYNC_JTAG_HDR_ADDR    0x0FF00000u
#define BEAT_SYNC_JTAG_CHART_ADDR  0x0FF10000u
#define BEAT_SYNC_JTAG_AUDIO_ADDR  0x10000000u
#define BEAT_SYNC_JTAG_MAGIC       0x42534155u /* "BSAU" */
#define BEAT_SYNC_MAX_AUDIO_SAMPS  (64u * 1024u * 1024u)

typedef enum {
    APP_MENU = 0,
    APP_PLAYING = 1,
    APP_RESULTS = 2
} app_state_t;

/* Static buffers — zero dynamic memory allocation. */
static FATFS g_sd_fs;
static int g_sd_mounted = 0;
static song_library_t g_library;
static uint8_t g_chart_buffer[BEAT_SYNC_CHART_BUF_BYTES];
static uint32_t g_audio_ring[SD_AUDIO_RING_SAMPLES];
static sd_audio_stream_t g_audio_stream;
static zynq_ehci_kbd_t g_usb_kbd;

/* Optional JTAG DDR3 staged song override (dev workflow). */
static int g_has_jtag_song = 0;
static const uint8_t *g_jtag_chart_ptr = NULL;
static size_t g_jtag_chart_bytes = 0u;
static const uint32_t *g_jtag_audio_ptr = NULL;
static uint32_t g_jtag_audio_samps = 0u;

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

static uint32_t get_monotonic_ms(void)
{
    XTime t_now;
    XTime_GetTime(&t_now);
    return (uint32_t)(t_now / (COUNTS_PER_SECOND / 1000u));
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

static void clear_hw_btn_latches(void)
{
    ps_write_reg32(NULL, BEAT_SYNC_HW_INPUTS, BEAT_SYNC_HW_BTN_LATCH_MASK);
}

static uint32_t read_and_clear_btn_edges(uint32_t *out_sw)
{
    uint32_t hw = ps_read_reg32(NULL, BEAT_SYNC_HW_INPUTS);
    uint32_t latches = (hw & BEAT_SYNC_HW_BTN_LATCH_MASK) >> BEAT_SYNC_HW_BTN_LATCH_SHIFT;
    if (out_sw != NULL) {
        *out_sw = (hw & BEAT_SYNC_HW_SW_LEVEL_MASK) >> BEAT_SYNC_HW_SW_LEVEL_SHIFT;
    }
    if (latches != 0u) {
        ps_write_reg32(NULL, BEAT_SYNC_HW_INPUTS, latches << BEAT_SYNC_HW_BTN_LATCH_SHIFT);
    }
    return latches;
}

static void push_usb_kbd_to_pl(void)
{
    uint32_t val = (uint32_t)(zynq_ehci_kbd_get_lanes(&g_usb_kbd) & BEAT_SYNC_KBD_LANES_MASK);
    if (zynq_ehci_kbd_is_connected(&g_usb_kbd)) {
        val |= BEAT_SYNC_KBD_CONNECTED;
    }
    ps_write_reg32(NULL, BEAT_SYNC_KBD_LANES, val);
}

static void publish_menu_metadata(
    uint32_t ui_mode,
    uint32_t selected_idx,
    uint32_t error_code,
    const song_entry_t *song)
{
    uint32_t words[BEAT_SYNC_MENU_TITLE_WORDS];
    uint32_t ctrl;
    size_t i;

    if (song != NULL) {
        song_library_pack_menu_text(song->title, words, BEAT_SYNC_MENU_TITLE_WORDS);
        for (i = 0u; i < BEAT_SYNC_MENU_TITLE_WORDS; ++i) {
            ps_write_reg32(NULL, BEAT_SYNC_MENU_TITLE_BASE + (uint32_t)(i * 4u), words[i]);
        }

        song_library_pack_menu_text(song->artist, words, BEAT_SYNC_MENU_ARTIST_WORDS);
        for (i = 0u; i < BEAT_SYNC_MENU_ARTIST_WORDS; ++i) {
            ps_write_reg32(NULL, BEAT_SYNC_MENU_ARTIST_BASE + (uint32_t)(i * 4u), words[i]);
        }

        song_library_pack_menu_text(song->difficulty, words, BEAT_SYNC_MENU_DIFF_WORDS);
        for (i = 0u; i < BEAT_SYNC_MENU_DIFF_WORDS; ++i) {
            ps_write_reg32(NULL, BEAT_SYNC_MENU_DIFF_BASE + (uint32_t)(i * 4u), words[i]);
        }

        ps_write_reg32(NULL, BEAT_SYNC_MENU_TIME_INFO,
                       song_library_encode_time_bcd(song->duration_ms));
    } else {
        song_library_pack_menu_text("NO SONGS FOUND", words, BEAT_SYNC_MENU_TITLE_WORDS);
        for (i = 0u; i < BEAT_SYNC_MENU_TITLE_WORDS; ++i) {
            ps_write_reg32(NULL, BEAT_SYNC_MENU_TITLE_BASE + (uint32_t)(i * 4u), words[i]);
        }
        song_library_pack_menu_text("CHECK SD /BEATSYNC", words, BEAT_SYNC_MENU_ARTIST_WORDS);
        for (i = 0u; i < BEAT_SYNC_MENU_ARTIST_WORDS; ++i) {
            ps_write_reg32(NULL, BEAT_SYNC_MENU_ARTIST_BASE + (uint32_t)(i * 4u), words[i]);
        }
        song_library_pack_menu_text("---", words, BEAT_SYNC_MENU_DIFF_WORDS);
        for (i = 0u; i < BEAT_SYNC_MENU_DIFF_WORDS; ++i) {
            ps_write_reg32(NULL, BEAT_SYNC_MENU_DIFF_BASE + (uint32_t)(i * 4u), words[i]);
        }
        ps_write_reg32(NULL, BEAT_SYNC_MENU_TIME_INFO, 0u);
    }

    ctrl = ((ui_mode & 0x7u) << BEAT_SYNC_MENU_MODE_SHIFT) |
           ((selected_idx & 0xFu) << BEAT_SYNC_MENU_SEL_SHIFT) |
           ((g_library.count & 0xFFu) << BEAT_SYNC_MENU_COUNT_SHIFT) |
           ((error_code & 0xFu) << BEAT_SYNC_MENU_ERR_SHIFT);
    ps_write_reg32(NULL, BEAT_SYNC_MENU_CTRL, ctrl);
}

static void check_jtag_staging(void)
{
    const volatile uint32_t *jtag_hdr = (const volatile uint32_t *)BEAT_SYNC_JTAG_HDR_ADDR;

    Xil_DCacheInvalidateRange((INTPTR)BEAT_SYNC_JTAG_HDR_ADDR, 64u);
    if (jtag_hdr[0] != BEAT_SYNC_JTAG_MAGIC) {
        return;
    }

    {
        uint32_t staged_chart_bytes = jtag_hdr[1];
        uint32_t staged_audio_samps = jtag_hdr[2];

        if (staged_chart_bytes >= BSYN_HEADER_BYTES &&
            staged_chart_bytes <= sizeof(g_chart_buffer)) {
            Xil_DCacheInvalidateRange((INTPTR)BEAT_SYNC_JTAG_CHART_ADDR, staged_chart_bytes);
            g_jtag_chart_ptr = (const uint8_t *)BEAT_SYNC_JTAG_CHART_ADDR;
            g_jtag_chart_bytes = (size_t)staged_chart_bytes;
            g_has_jtag_song = 1;
            xil_printf("JTAG DDR3 chart staged (%lu bytes)\r\n",
                       (unsigned long)g_jtag_chart_bytes);
        }

        if (staged_audio_samps > 0u && staged_audio_samps <= BEAT_SYNC_MAX_AUDIO_SAMPS) {
            Xil_DCacheInvalidateRange((INTPTR)BEAT_SYNC_JTAG_AUDIO_ADDR, staged_audio_samps * 4u);
            g_jtag_audio_ptr = (const uint32_t *)BEAT_SYNC_JTAG_AUDIO_ADDR;
            g_jtag_audio_samps = staged_audio_samps;
            xil_printf("JTAG DDR3 PCM staged (%lu stereo samples @ 48828 Hz)\r\n",
                       (unsigned long)g_jtag_audio_samps);
        }
    }
}

static void add_embedded_demo_entry(void)
{
    song_entry_t *e;
    if (g_library.count >= BEAT_SYNC_MAX_SONGS) {
        return;
    }
    e = &g_library.songs[g_library.count++];
    memset(e, 0, sizeof(*e));
    strcpy(e->id, "demo_000");
    strcpy(e->title, "DEMO 4K (EMBEDDED)");
    strcpy(e->artist, "BEAT//SYNC");
    strcpy(e->difficulty, "TUTORIAL");
    e->duration_ms = 8000u;
    strcpy(e->chart_path, "@embedded");
    e->audio_path[0] = '\0';
}

static uint32_t init_sd_and_library(void)
{
    FRESULT res;
    song_lib_status_t lib_st;

    song_library_init(&g_library);

    res = f_mount(&g_sd_fs, "0:", 1);
    if (res != FR_OK) {
        g_sd_mounted = 0;
        xil_printf("SD mount failed (FRESULT=%d); adding embedded demo fallback\r\n", (int)res);
        add_embedded_demo_entry();
        return BEAT_SYNC_UI_ERR_NO_SD;
    }

    g_sd_mounted = 1;
    lib_st = song_library_load_from_sd(BEAT_SYNC_MANIFEST_PATH, &g_library);
    if (lib_st == SONG_LIB_OK && g_library.count > 0u) {
        uint32_t i;
        xil_printf("SD library loaded: %lu songs from %s\r\n",
                   (unsigned long)g_library.count, BEAT_SYNC_MANIFEST_PATH);
        for (i = 0u; i < g_library.count; ++i) {
            xil_printf("  [%lu] %s - %s (%s, %lu ms)\r\n",
                       (unsigned long)i,
                       g_library.songs[i].title,
                       g_library.songs[i].artist,
                       g_library.songs[i].difficulty,
                       (unsigned long)g_library.songs[i].duration_ms);
        }
        return BEAT_SYNC_UI_ERR_NONE;
    }

    /* Legacy single-file SD fallback: 0:/song.bsyn */
    {
        FIL legacy_f;
        if (f_open(&legacy_f, "0:/song.bsyn", FA_READ) == FR_OK) {
            song_entry_t *e = &g_library.songs[g_library.count++];
            f_close(&legacy_f);
            memset(e, 0, sizeof(*e));
            strcpy(e->id, "sd_legacy");
            strcpy(e->title, "SD SONG");
            strcpy(e->artist, "MICROSD");
            strcpy(e->difficulty, "4K");
            e->duration_ms = 0u;
            strcpy(e->chart_path, "0:/song.bsyn");
            strcpy(e->audio_path, "0:/song.pcm");
            xil_printf("No manifest.csv; using legacy 0:/song.bsyn\r\n");
            return BEAT_SYNC_UI_ERR_NONE;
        }
    }

    xil_printf("SD mounted, but %s missing/empty (status=%d); using embedded demo fallback\r\n",
               BEAT_SYNC_MANIFEST_PATH, (int)lib_st);
    add_embedded_demo_entry();
    return BEAT_SYNC_UI_ERR_NO_MANIFEST;
}

static uint32_t load_and_start_song(
    uint32_t selected_idx,
    const song_entry_t *song,
    const bsyn_pl_io_t *pl_io,
    const sd_audio_pl_io_t *audio_pl_io)
{
    const uint8_t *chart_ptr = NULL;
    size_t chart_len = 0u;
    bsyn_header_t header;
    bsyn_status_t st;

    publish_menu_metadata(BEAT_SYNC_UI_MODE_LOADING, selected_idx, BEAT_SYNC_UI_ERR_NONE, song);

    /* 1. Stop any active level and close previous SD audio stream. */
    ps_write_reg32(NULL, BEAT_SYNC_CONTROL, BEAT_SYNC_CONTROL_STOP | BEAT_SYNC_CONTROL_LOAD_BEGIN);
    sd_audio_stream_close(&g_audio_stream);

    /* 2. Load chart bytes from embedded demo, JTAG DDR3, or microSD FatFs. */
    if (strcmp(song->chart_path, "@embedded") == 0) {
        chart_ptr = g_demo_chart_bsyn;
        chart_len = sizeof(g_demo_chart_bsyn);
    } else if (strcmp(song->chart_path, "@jtag") == 0 && g_has_jtag_song) {
        chart_ptr = g_jtag_chart_ptr;
        chart_len = g_jtag_chart_bytes;
    } else {
        FIL chart_file;
        bsyn_status_t rd_st;
        if (!g_sd_mounted) {
            return BEAT_SYNC_UI_ERR_NO_SD;
        }
        if (f_open(&chart_file, song->chart_path, FA_READ) != FR_OK) {
            xil_printf("ERROR: unable to open chart %s\r\n", song->chart_path);
            return BEAT_SYNC_UI_ERR_BAD_CHART;
        }
        rd_st = bsyn_read_file_all(&chart_file, g_chart_buffer, sizeof(g_chart_buffer), &chart_len);
        f_close(&chart_file);
        if (rd_st != BSYN_OK) {
            xil_printf("ERROR: reading chart %s failed (%d)\r\n", song->chart_path, (int)rd_st);
            return BEAT_SYNC_UI_ERR_SD_READ;
        }
        chart_ptr = g_chart_buffer;
    }

    /* 3. Validate BSYN header/CRC/records and commit into PL Chart BRAM. */
    st = bsyn_load_chart_to_pl(
        chart_ptr,
        chart_len,
        pl_io,
        BEAT_SYNC_DEFAULT_MAX_NOTES,
        BEAT_SYNC_DEFAULT_POLL_LIMIT,
        0,
        &header);
    if (st != BSYN_OK) {
        xil_printf("ERROR: bsyn_load_chart_to_pl failed (%d) for %s\r\n",
                   (int)st, song->chart_path);
        return BEAT_SYNC_UI_ERR_BAD_CHART;
    }

    /* 4. Open & prefill continuous PCM audio stream (SD card or JTAG DDR3). */
    if (strcmp(song->audio_path, "@jtag") == 0 && g_jtag_audio_ptr != NULL && g_jtag_audio_samps > 0u) {
        sd_audio_stream_attach_memory(&g_audio_stream, g_jtag_audio_ptr, g_jtag_audio_samps);
        (void)sd_audio_stream_prefill(&g_audio_stream, audio_pl_io, SD_AUDIO_PREFILL_FIFO);
    } else if (song->audio_path[0] != '\0') {
        if (sd_audio_stream_open_sd(&g_audio_stream, song->audio_path) != 0) {
            xil_printf("WARNING: missing audio %s; playing hitsound-only\r\n", song->audio_path);
        } else if (sd_audio_stream_prefill(&g_audio_stream, audio_pl_io, SD_AUDIO_PREFILL_FIFO) != 0) {
            xil_printf("ERROR: SD audio prefill read error for %s\r\n", song->audio_path);
            sd_audio_stream_close(&g_audio_stream);
            return BEAT_SYNC_UI_ERR_SD_READ;
        }
    }

    /* 5. Switch HDMI renderer to gameplay view and start synchronized playback. */
    publish_menu_metadata(BEAT_SYNC_UI_MODE_GAMEPLAY, selected_idx, BEAT_SYNC_UI_ERR_NONE, song);
    clear_hw_btn_latches();
    (void)hid_keyboard_consume_menu_edges(&g_usb_kbd.hid);
    ps_write_reg32(NULL, BEAT_SYNC_CONTROL, BEAT_SYNC_CONTROL_START);

    xil_printf("PLAYING [%lu] %s (%lu notes, %lu ms, audio=%s)\r\n",
               (unsigned long)selected_idx,
               song->title,
               (unsigned long)header.note_count,
               (unsigned long)header.duration_ms,
               g_audio_stream.active ? song->audio_path : "hitsound-only");
    return BEAT_SYNC_UI_ERR_NONE;
}

int main(void)
{
    bsyn_pl_io_t pl_io;
    sd_audio_pl_io_t audio_pl_io;
    app_state_t app_state = APP_MENU;
    uint32_t ui_error = BEAT_SYNC_UI_ERR_NONE;
    uint32_t selected_idx = 0u;
    uint32_t last_sw = 0xFFFFFFFFu;
    uint32_t last_published_idx = 0xFFFFFFFFu;
    uint32_t last_published_err = 0xFFFFFFFFu;
    int last_kbd_conn = -1;

    xil_printf("\r\n=================================================\r\n");
    xil_printf("  BEAT//SYNC Standalone Console (Zybo Z7-10)\r\n");
    xil_printf("  REGS=0x%08lx BRAM=0x%08lx USB0=0x%08lx\r\n",
               (unsigned long)BEAT_SYNC_REGS_BASE,
               (unsigned long)BEAT_SYNC_BRAM_BASE,
               (unsigned long)BEAT_SYNC_USB0_BASE);
    xil_printf("=================================================\r\n");

    pl_io.ctx = NULL;
    pl_io.write_reg32 = ps_write_reg32;
    pl_io.read_reg32 = ps_read_reg32;
    pl_io.write_bram32 = ps_write_bram32;

    audio_pl_io.ctx = NULL;
    audio_pl_io.write_reg32 = ps_write_reg32;
    audio_pl_io.read_reg32 = ps_read_reg32;

    sd_audio_stream_init(&g_audio_stream, g_audio_ring, SD_AUDIO_RING_SAMPLES);

    /* Hold PL cleanly in MENU while initializing codec, USB0 host, and SD library. */
    ps_write_reg32(NULL, BEAT_SYNC_CONTROL, BEAT_SYNC_CONTROL_STOP | BEAT_SYNC_CONTROL_LOAD_BEGIN);
    ps_write_reg32(NULL, BEAT_SYNC_KBD_LANES, 0u);
    wait_audio_codec_ready();

    /* Initialize bare-metal Zynq USB0 EHCI Host for USB HID Boot Keyboard (D/F/J/K). */
    (void)zynq_ehci_kbd_init(&g_usb_kbd, (uintptr_t)BEAT_SYNC_USB0_BASE);

    /* Preserve JTAG DDR3 staging path for fast development/debugging. */
    check_jtag_staging();
    if (g_has_jtag_song) {
        song_entry_t *e;
        song_library_init(&g_library);
        e = &g_library.songs[g_library.count++];
        memset(e, 0, sizeof(*e));
        strcpy(e->id, "jtag_000");
        strcpy(e->title, "JTAG STAGED SONG");
        strcpy(e->artist, "XSDB DDR3");
        strcpy(e->difficulty, "DEV");
        e->duration_ms = (g_jtag_audio_samps > 0u) ? (uint32_t)((uint64_t)g_jtag_audio_samps * 1000u / 48828u) : 0u;
        strcpy(e->chart_path, "@jtag");
        strcpy(e->audio_path, (g_jtag_audio_samps > 0u) ? "@jtag" : "");

        ui_error = load_and_start_song(0u, e, &pl_io, &audio_pl_io);
        if (ui_error == BEAT_SYNC_UI_ERR_NONE) {
            app_state = APP_PLAYING;
        }
    } else {
        ui_error = init_sd_and_library();
    }

    clear_hw_btn_latches();

    /* Main non-blocking console loop (~250 us cadence during gameplay). */
    while (1) {
        uint32_t now_ms = get_monotonic_ms();
        int kbd_changed = zynq_ehci_kbd_poll(&g_usb_kbd, now_ms);
        int kbd_conn = zynq_ehci_kbd_is_connected(&g_usb_kbd);

        if (kbd_changed || kbd_conn != last_kbd_conn) {
            push_usb_kbd_to_pl();
            last_kbd_conn = kbd_conn;
        }

        if (app_state == APP_MENU) {
            uint32_t sw = 0u;
            uint32_t btn_edges = read_and_clear_btn_edges(&sw);
            uint8_t kbd_menu = hid_keyboard_consume_menu_edges(&g_usb_kbd.hid);

            /* SW0..SW3 directly address levels 0..15 whenever switches change. */
            if (sw != last_sw) {
                last_sw = sw;
                if (g_library.count > 0u) {
                    selected_idx = (sw < g_library.count) ? sw : (g_library.count - 1u);
                } else {
                    selected_idx = 0u;
                }
            }

            /* Optional keyboard Left/Right navigation for >16 songs or keyboard-only use. */
            if (g_library.count > 0u) {
                if ((kbd_menu & HID_MENU_NEXT) != 0u) {
                    selected_idx = (selected_idx + 1u) % g_library.count;
                } else if ((kbd_menu & HID_MENU_PREV) != 0u) {
                    selected_idx = (selected_idx == 0u) ? (g_library.count - 1u) : (selected_idx - 1u);
                }
            }

            /* BTN1 or Esc: clear error & re-mount/rescan microSD library. */
            if ((btn_edges & (1u << 1)) != 0u || (kbd_menu & HID_MENU_BACK) != 0u) {
                xil_printf("Rescanning microSD library...\r\n");
                ui_error = init_sd_and_library();
                if (g_library.count > 0u && selected_idx >= g_library.count) {
                    selected_idx = g_library.count - 1u;
                }
                last_published_idx = 0xFFFFFFFFu;
            }

            if (selected_idx != last_published_idx || ui_error != last_published_err) {
                uint32_t mode = (ui_error != BEAT_SYNC_UI_ERR_NONE)
                                    ? BEAT_SYNC_UI_MODE_ERROR
                                    : BEAT_SYNC_UI_MODE_MENU;
                const song_entry_t *cur = (g_library.count > 0u) ? &g_library.songs[selected_idx] : NULL;
                publish_menu_metadata(mode, selected_idx, ui_error, cur);
                last_published_idx = selected_idx;
                last_published_err = ui_error;
            }

            /* BTN0 or Enter/Space: load selected level and start gameplay. */
            if (g_library.count > 0u &&
                ((btn_edges & (1u << 0)) != 0u || (kbd_menu & HID_MENU_CONFIRM) != 0u)) {
                ui_error = load_and_start_song(selected_idx, &g_library.songs[selected_idx],
                                               &pl_io, &audio_pl_io);
                if (ui_error == BEAT_SYNC_UI_ERR_NONE) {
                    app_state = APP_PLAYING;
                } else {
                    last_published_err = 0xFFFFFFFFu;
                }
            }

            usleep(2000);
        } else if (app_state == APP_PLAYING) {
            uint32_t pl_status = ps_read_reg32(NULL, BEAT_SYNC_STATUS);
            uint32_t pl_state = pl_status & BEAT_SYNC_STATUS_STATE_MASK;
            uint8_t kbd_menu = hid_keyboard_consume_menu_edges(&g_usb_kbd.hid);

            /* Service continuous SD audio streaming into PL FIFO. */
            sd_audio_stream_service(&g_audio_stream, &audio_pl_io, SD_AUDIO_TARGET_FIFO);

            if (g_audio_stream.read_error) {
                xil_printf("ERROR: SD audio read error mid-song; returning to menu\r\n");
                sd_audio_stream_close(&g_audio_stream);
                ps_write_reg32(NULL, BEAT_SYNC_CONTROL, BEAT_SYNC_CONTROL_STOP);
                ui_error = BEAT_SYNC_UI_ERR_SD_READ;
                last_published_err = 0xFFFFFFFFu;
                app_state = APP_MENU;
                continue;
            }

            /* Allow keyboard Esc to abort back to menu cleanly. */
            if ((kbd_menu & HID_MENU_BACK) != 0u) {
                xil_printf("Aborted song via ESC; returning to menu\r\n");
                sd_audio_stream_close(&g_audio_stream);
                ps_write_reg32(NULL, BEAT_SYNC_CONTROL, BEAT_SYNC_CONTROL_STOP);
                clear_hw_btn_latches();
                last_published_idx = 0xFFFFFFFFu;
                app_state = APP_MENU;
                continue;
            }

            if (pl_state == BEAT_SYNC_STATE_RESULTS) {
                uint32_t score = ps_read_reg32(NULL, BEAT_SYNC_SCORE);
                uint32_t combo_info = ps_read_reg32(NULL, BEAT_SYNC_COMBO_INFO);
                uint32_t combo = combo_info & 0xFFFFu;
                uint32_t max_combo = (combo_info >> 16) & 0xFFFFu;

                xil_printf("RESULTS: SCORE=%lu COMBO=%lu MAX_COMBO=%lu | AUDIO_SAMPS=%lu UNDERRUNS=%lu | USB_MAX_POLL_US=%lu\r\n",
                           (unsigned long)score,
                           (unsigned long)combo,
                           (unsigned long)max_combo,
                           (unsigned long)g_audio_stream.samples_pushed,
                           (unsigned long)g_audio_stream.underrun_count,
                           (unsigned long)g_usb_kbd.max_poll_latency_us);

                sd_audio_stream_close(&g_audio_stream);
                clear_hw_btn_latches();
                (void)hid_keyboard_consume_menu_edges(&g_usb_kbd.hid);
                app_state = APP_RESULTS;
                continue;
            }

            /* Tight 250 us loop keeps both USB HID latency and 21 ms audio FIFO safe. */
            usleep(250);
        } else { /* APP_RESULTS */
            uint32_t btn_edges = read_and_clear_btn_edges(NULL);
            uint8_t kbd_menu = hid_keyboard_consume_menu_edges(&g_usb_kbd.hid);

            /* Return to level-selection menu on BTN0, BTN1, Enter, Space, or Esc (no auto-replay). */
            if ((btn_edges & 0x03u) != 0u ||
                (kbd_menu & (HID_MENU_CONFIRM | HID_MENU_BACK)) != 0u) {
                ps_write_reg32(NULL, BEAT_SYNC_CONTROL, BEAT_SYNC_CONTROL_STOP);
                clear_hw_btn_latches();
                ui_error = BEAT_SYNC_UI_ERR_NONE;
                last_published_idx = 0xFFFFFFFFu;
                app_state = APP_MENU;
                xil_printf("Returned to level selection menu\r\n");
            }
            usleep(2000);
        }
    }

    return 0;
}
