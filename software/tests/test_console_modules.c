#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "beat_sync_regs.h"
#include "hid_keyboard.h"
#include "sd_audio_stream.h"
#include "song_library.h"

static int g_failures = 0;

#define CHECK(cond, msg)                                                      \
    do {                                                                      \
        if (!(cond)) {                                                        \
            fprintf(stderr, "FAIL [%s:%d]: %s\n", __FILE__, __LINE__, (msg)); \
            g_failures++;                                                     \
            return;                                                           \
        }                                                                     \
    } while (0)

/* =========================================================================
 * 1. Song Library Manifest & Metadata Tests
 * ========================================================================= */
static void test_manifest_parsing(void)
{
    const char *csv =
        "\xEF\xBB\xBF"
        "# BEAT//SYNC library manifest\r\n"
        "id,title,artist,difficulty,duration_ms,chart_path,audio_path\r\n"
        "song_001,Tout Est Bien,Artist One,Easy,140490,songs/song_001/chart.bsyn,songs/song_001/audio.pcm\r\n"
        "malformed_only_two_cols,bad\r\n"
        "song_002,Demo Track,BEAT//SYNC,Hard,8000,0:/BEATSYNC/songs/song_002/chart.bsyn,\r\n"
        "song_003,Bad Duration,X,Easy,notanumber,a,b\r\n";

    song_library_t lib;
    song_lib_status_t st = song_library_parse_manifest(csv, strlen(csv), &lib);
    CHECK(st == SONG_LIB_OK, "valid manifest should return SONG_LIB_OK");
    CHECK(lib.count == 2u, "manifest should parse 2 valid songs and skip 2 malformed rows");

    CHECK(strcmp(lib.songs[0].id, "song_001") == 0, "song 0 id mismatch");
    CHECK(strcmp(lib.songs[0].title, "Tout Est Bien") == 0, "song 0 title mismatch");
    CHECK(strcmp(lib.songs[0].artist, "Artist One") == 0, "song 0 artist mismatch");
    CHECK(strcmp(lib.songs[0].difficulty, "Easy") == 0, "song 0 difficulty mismatch");
    CHECK(lib.songs[0].duration_ms == 140490u, "song 0 duration mismatch");
    CHECK(strcmp(lib.songs[0].chart_path, "0:/BEATSYNC/songs/song_001/chart.bsyn") == 0,
          "relative chart_path must be prefixed with 0:/BEATSYNC/");
    CHECK(strcmp(lib.songs[0].audio_path, "0:/BEATSYNC/songs/song_001/audio.pcm") == 0,
          "relative audio_path must be prefixed with 0:/BEATSYNC/");

    CHECK(strcmp(lib.songs[1].chart_path, "0:/BEATSYNC/songs/song_002/chart.bsyn") == 0,
          "absolute chart_path must be preserved");
    CHECK(lib.songs[1].audio_path[0] == '\0', "empty audio_path must remain empty");

    /* Metadata override test */
    {
        const char *meta = "title=Updated Title\nartist: New Artist\ndifficulty=Insane\nduration_ms=95000\n";
        song_library_apply_metadata_text(meta, strlen(meta), &lib.songs[1]);
        CHECK(strcmp(lib.songs[1].title, "Updated Title") == 0, "metadata title override failed");
        CHECK(strcmp(lib.songs[1].artist, "New Artist") == 0, "metadata artist override failed");
        CHECK(strcmp(lib.songs[1].difficulty, "Insane") == 0, "metadata difficulty override failed");
        CHECK(lib.songs[1].duration_ms == 95000u, "metadata duration override failed");
    }

    /* Empty manifest must return SONG_LIB_ERR_EMPTY */
    {
        const char *empty_csv = "id,title,artist,difficulty,duration_ms,chart_path,audio_path\n# empty\n";
        st = song_library_parse_manifest(empty_csv, strlen(empty_csv), &lib);
        CHECK(st == SONG_LIB_ERR_EMPTY && lib.count == 0u, "empty manifest must fail with SONG_LIB_ERR_EMPTY");
    }

    /* Menu ASCII packing & MM:SS BCD encoding */
    {
        uint32_t words[2];
        song_library_pack_menu_text("ABC", words, 2u);
        CHECK(words[0] == 0x20434241u, "packed LE word 0 should be 'ABC '");
        CHECK(words[1] == 0x20202020u, "packed LE word 1 should be space-padded");
        CHECK(song_library_encode_time_bcd(140490u) == 0x0220u, "140490 ms -> 02:20 BCD");
        CHECK(song_library_encode_time_bcd(65000u) == 0x0105u, "65000 ms -> 01:05 BCD");
    }
}

/* =========================================================================
 * 2. Continuous SD PCM Audio Streaming Tests
 * ========================================================================= */
typedef struct {
    const uint8_t *data;
    size_t total_bytes;
    size_t pos;
    size_t max_chunk_bytes;
    int fail_after_bytes;
    int closed;
} mock_sd_file_t;

typedef struct {
    uint32_t fifo_count;
    uint32_t pushed[32768];
    uint32_t pushed_count;
    int force_empty_bit;
} mock_audio_pl_t;

static int mock_sd_read(void *ctx, uint8_t *dst, size_t max_bytes)
{
    mock_sd_file_t *f = (mock_sd_file_t *)ctx;
    size_t avail;
    size_t n;

    if (f->fail_after_bytes >= 0 && (int)f->pos >= f->fail_after_bytes) {
        return -1;
    }
    if (f->pos >= f->total_bytes) {
        return 0;
    }
    avail = f->total_bytes - f->pos;
    n = (avail < max_bytes) ? avail : max_bytes;
    if (f->max_chunk_bytes > 0u && n > f->max_chunk_bytes) {
        n = f->max_chunk_bytes;
    }
    memcpy(dst, f->data + f->pos, n);
    f->pos += n;
    return (int)n;
}

static void mock_sd_close(void *ctx)
{
    mock_sd_file_t *f = (mock_sd_file_t *)ctx;
    f->closed = 1;
}

static void mock_audio_wr(void *ctx, uint32_t reg_offset, uint32_t value)
{
    mock_audio_pl_t *pl = (mock_audio_pl_t *)ctx;
    if (reg_offset == BEAT_SYNC_AUDIO_FIFO_DATA) {
        if (pl->pushed_count < 32768u) {
            pl->pushed[pl->pushed_count++] = value;
        }
        if (pl->fifo_count < BEAT_SYNC_AUDIO_FIFO_DEPTH) {
            pl->fifo_count++;
        }
        pl->force_empty_bit = 0;
    }
}

static uint32_t mock_audio_rd(void *ctx, uint32_t reg_offset)
{
    mock_audio_pl_t *pl = (mock_audio_pl_t *)ctx;
    if (reg_offset == BEAT_SYNC_AUDIO_FIFO_STATUS) {
        uint32_t st = pl->fifo_count & BEAT_SYNC_AUDIO_COUNT_MASK;
        if (pl->fifo_count == 0u || pl->force_empty_bit) {
            st |= BEAT_SYNC_AUDIO_EMPTY;
        }
        if (pl->fifo_count >= BEAT_SYNC_AUDIO_FIFO_DEPTH) {
            st |= BEAT_SYNC_AUDIO_FULL;
        }
        return st | BEAT_SYNC_AUDIO_INIT_DONE;
    }
    return 0u;
}

static void test_sd_audio_streaming_and_wraparound(void)
{
    /* Stream 20,000 stereo samples (> 16,384 ring capacity) using misaligned 1503-byte reads! */
    enum { TEST_SAMPS = 20000 };
    static uint8_t raw_pcm[TEST_SAMPS * 4];
    static uint32_t ring_buf[SD_AUDIO_RING_SAMPLES];
    sd_audio_stream_t stream;
    mock_sd_file_t file;
    mock_audio_pl_t pl;
    sd_audio_pl_io_t pl_io;
    uint32_t i;

    for (i = 0u; i < TEST_SAMPS; ++i) {
        uint32_t sample = 0xA0000000u | i;
        raw_pcm[i * 4u + 0u] = (uint8_t)(sample & 0xFFu);
        raw_pcm[i * 4u + 1u] = (uint8_t)((sample >> 8) & 0xFFu);
        raw_pcm[i * 4u + 2u] = (uint8_t)((sample >> 16) & 0xFFu);
        raw_pcm[i * 4u + 3u] = (uint8_t)((sample >> 24) & 0xFFu);
    }

    memset(&file, 0, sizeof(file));
    file.data = raw_pcm;
    file.total_bytes = sizeof(raw_pcm);
    file.max_chunk_bytes = 1503u; /* odd non-4-byte-aligned chunk size stresses partial-sample stitching */
    file.fail_after_bytes = -1;

    memset(&pl, 0, sizeof(pl));
    pl_io.ctx = &pl;
    pl_io.write_reg32 = mock_audio_wr;
    pl_io.read_reg32 = mock_audio_rd;

    sd_audio_stream_init(&stream, ring_buf, SD_AUDIO_RING_SAMPLES);
    CHECK(sd_audio_stream_attach_reader(&stream, mock_sd_read, mock_sd_close, &file) == 0,
          "attach_reader should succeed");
    CHECK(sd_audio_stream_prefill(&stream, &pl_io, SD_AUDIO_PREFILL_FIFO) == 0,
          "prefill should succeed");
    CHECK(pl.fifo_count == SD_AUDIO_PREFILL_FIFO, "FIFO should be prefilled to 512 samples");

    /* Simulate playback draining 48 samples (~1 ms) per iteration until clean EOF. */
    for (i = 0u; i < 600u && !sd_audio_stream_is_finished(&stream); ++i) {
        pl.fifo_count = (pl.fifo_count > 48u) ? (pl.fifo_count - 48u) : 0u;
        sd_audio_stream_service(&stream, &pl_io, SD_AUDIO_TARGET_FIFO);
    }

    CHECK(sd_audio_stream_is_finished(&stream), "stream must reach clean EOF");
    CHECK(stream.read_error == 0, "stream must have zero read errors");
    CHECK(stream.underrun_count == 0u, "stream must have zero underruns");
    CHECK(pl.pushed_count == TEST_SAMPS, "every single stereo sample must be pushed to PL FIFO");

    for (i = 0u; i < TEST_SAMPS; ++i) {
        if (pl.pushed[i] != (0xA0000000u | i)) {
            fprintf(stderr, "FAIL: sample %u mismatch (got 0x%08x expected 0x%08x)\n",
                    (unsigned)i, (unsigned)pl.pushed[i], (unsigned)(0xA0000000u | i));
            g_failures++;
            return;
        }
    }

    /* Verify clean close invokes callback. */
    sd_audio_stream_close(&stream);
    CHECK(file.closed == 1, "sd_audio_stream_close must invoke close callback");
}

static void test_sd_audio_errors_and_underrun(void)
{
    static uint8_t raw_pcm[16384];
    static uint32_t ring_buf[SD_AUDIO_RING_SAMPLES];
    sd_audio_stream_t stream;
    mock_sd_file_t file;
    mock_audio_pl_t pl;
    sd_audio_pl_io_t pl_io;

    memset(raw_pcm, 0x5Au, sizeof(raw_pcm));
    memset(&file, 0, sizeof(file));
    file.data = raw_pcm;
    file.total_bytes = sizeof(raw_pcm);
    file.max_chunk_bytes = 4096u;
    file.fail_after_bytes = 8192; /* trigger read error on 3rd chunk */

    memset(&pl, 0, sizeof(pl));
    pl_io.ctx = &pl;
    pl_io.write_reg32 = mock_audio_wr;
    pl_io.read_reg32 = mock_audio_rd;

    sd_audio_stream_init(&stream, ring_buf, SD_AUDIO_RING_SAMPLES);
    CHECK(sd_audio_stream_attach_reader(&stream, mock_sd_read, mock_sd_close, &file) == 0,
          "attach_reader for error test failed");
    CHECK(sd_audio_stream_prefill(&stream, &pl_io, SD_AUDIO_PREFILL_FIFO) < 0,
          "prefill must report SD read error");
    CHECK(stream.read_error == 1, "read_error flag must be set");

    /* Test underrun detection on memory-backed stream */
    {
        uint32_t mem_pcm[2048];
        memset(mem_pcm, 0x11, sizeof(mem_pcm));
        CHECK(sd_audio_stream_attach_memory(&stream, mem_pcm, 2048u) == 0, "attach_memory failed");
        CHECK(sd_audio_stream_prefill(&stream, &pl_io, 512u) == 0, "memory prefill failed");
        pl.fifo_count = 0u;
        pl.force_empty_bit = 1;
        sd_audio_stream_service(&stream, &pl_io, 896u);
        CHECK(stream.underrun_count == 1u, "FIFO empty while active must increment underrun_count");
        sd_audio_stream_close(&stream);
    }
}

/* =========================================================================
 * 3. USB HID Boot Protocol Keyboard Tests
 * ========================================================================= */
static void test_hid_keyboard_chords_holds_disconnect(void)
{
    hid_keyboard_state_t kbd;
    uint8_t rpt[8];
    uint8_t menu;

    hid_keyboard_init(&kbd);
    hid_keyboard_connect(&kbd);
    CHECK(kbd.connected == 1u && kbd.lane_mask == 0u, "initial connected state must have 0 lanes");

    /* Press D (lane 0) and K (lane 3) simultaneously (2-key chord) */
    memset(rpt, 0, sizeof(rpt));
    rpt[2] = HID_KEY_D;
    rpt[3] = HID_KEY_K;
    CHECK(hid_keyboard_process_report(&kbd, rpt, sizeof(rpt)) == 1, "D+K chord must report change");
    CHECK(kbd.lane_mask == 0x09u, "D+K must map to lanes 0 and 3 (0b1001)");
    CHECK(kbd.lane_pressed_edge == 0x09u && kbd.lane_released_edge == 0x00u, "D+K press edge mismatch");

    /* Add F (lane 1) and J (lane 2) while holding D+K -> 4-key chord! */
    rpt[4] = HID_KEY_F;
    rpt[5] = HID_KEY_J;
    CHECK(hid_keyboard_process_report(&kbd, rpt, sizeof(rpt)) == 1, "4-key chord must report change");
    CHECK(kbd.lane_mask == 0x0Fu, "D+F+J+K must set all 4 lane bits (0b1111)");
    CHECK(kbd.lane_pressed_edge == 0x06u && kbd.lane_released_edge == 0x00u, "F+J press edge mismatch");

    /* Phantom ErrorRollOver (0x01) must preserve held 4-key state */
    memset(rpt, 0x01, sizeof(rpt));
    rpt[0] = 0u;
    rpt[1] = 0u;
    CHECK(hid_keyboard_process_report(&kbd, rpt, sizeof(rpt)) == 0, "rollover error must not trigger false change");
    CHECK(kbd.lane_mask == 0x0Fu && kbd.rollover_errors == 1u, "rollover must preserve held lanes");

    /* Release D and J while keeping F and K held */
    memset(rpt, 0, sizeof(rpt));
    rpt[2] = HID_KEY_F;
    rpt[3] = HID_KEY_K;
    CHECK(hid_keyboard_process_report(&kbd, rpt, sizeof(rpt)) == 1, "partial release must report change");
    CHECK(kbd.lane_mask == 0x0Au, "F+K held must be 0b1010");
    CHECK(kbd.lane_released_edge == 0x05u && kbd.lane_pressed_edge == 0x00u, "D+J release edge mismatch");

    /* Menu keys: Enter + Right arrow */
    memset(rpt, 0, sizeof(rpt));
    rpt[2] = HID_KEY_F;
    rpt[3] = HID_KEY_K;
    rpt[4] = HID_KEY_ENTER;
    rpt[5] = HID_KEY_RIGHT;
    (void)hid_keyboard_process_report(&kbd, rpt, sizeof(rpt));
    menu = hid_keyboard_consume_menu_edges(&kbd);
    CHECK((menu & HID_MENU_CONFIRM) != 0u && (menu & HID_MENU_NEXT) != 0u, "Enter+Right menu edges missing");
    CHECK(hid_keyboard_consume_menu_edges(&kbd) == 0u, "menu edges must clear after consume");

    /* USB Disconnect while F+K are held must immediately release all lanes */
    hid_keyboard_disconnect(&kbd);
    CHECK(kbd.connected == 0u && kbd.lane_mask == 0u && kbd.lane_released_edge == 0x0Au,
          "disconnect must immediately release all held lanes");
}

/* =========================================================================
 * 4. Per-Song High Score Persistence & Menu Display Formatting Tests
 * ========================================================================= */
static void test_highscores_roundtrip_and_display(void)
{
    const char *manifest_csv =
        "id,title,artist,difficulty,duration_ms,chart_path,audio_path\n"
        "song_001,DEMO 4K,BEAT//SYNC,TUTORIAL,8000,songs/song_001/chart.bsyn,\n"
        "song_002,Schur,w_tre respect for AT&HU,Normal,100815,songs/song_002/chart.bsyn,songs/song_002/audio.pcm\n";
    song_library_t lib;
    song_library_t lib_reload;
    char csv_out[1024];
    char artist_row[33];
    size_t csv_len;

    CHECK(song_library_parse_manifest(manifest_csv, strlen(manifest_csv), &lib) == SONG_LIB_OK,
          "manifest parse failed");
    CHECK(lib.songs[0].high_score == 0u && lib.songs[0].best_combo == 0u,
          "initial high score must be 0");

    /* Update records */
    CHECK(song_library_update_highscore(&lib.songs[0], 12500u, 22u) == 1,
          "first score must improve high score");
    CHECK(song_library_update_highscore(&lib.songs[0], 9000u, 15u) == 0,
          "lower score and combo must not improve record");
    CHECK(lib.songs[0].high_score == 12500u && lib.songs[0].best_combo == 22u,
          "lower run must not overwrite record");
    CHECK(song_library_update_highscore(&lib.songs[0], 10000u, 30u) == 1,
          "higher combo alone must update best_combo");
    CHECK(lib.songs[0].high_score == 12500u && lib.songs[0].best_combo == 30u,
          "best_combo must update independently while keeping higher score");

    /* Format CSV and round-trip parse into fresh library */
    csv_len = song_library_format_highscores(&lib, csv_out, sizeof(csv_out));
    CHECK(csv_len > 0u && strstr(csv_out, "song_001,12500,30") != NULL,
          "formatted highscores CSV missing song_001 record");
    CHECK(strstr(csv_out, "song_002") == NULL,
          "zero-score songs should be omitted from scores.csv");

    CHECK(song_library_parse_manifest(manifest_csv, strlen(manifest_csv), &lib_reload) == SONG_LIB_OK,
          "reload manifest parse failed");
    CHECK(song_library_parse_highscores(csv_out, csv_len, &lib_reload) == SONG_LIB_OK,
          "parse_highscores roundtrip failed");
    CHECK(lib_reload.songs[0].high_score == 12500u && lib_reload.songs[0].best_combo == 30u,
          "reloaded song_001 high score mismatch");
    CHECK(lib_reload.songs[1].high_score == 0u,
          "reloaded song_002 high score must stay 0");

    /* Display row formatting (31 chars + NUL, fits 32-char MENU_ARTIST) */
    song_library_format_artist_with_hs(&lib_reload.songs[0], artist_row, sizeof(artist_row));
    CHECK(strlen(artist_row) == 31u, "artist_row width must be 31 chars");
    CHECK(strncmp(artist_row, "BEAT//SYNC", 10u) == 0, "artist must remain left-aligned");
    CHECK(strcmp(artist_row + 23, "HI:12500") == 0, "HI:12500 must be right-aligned");

    /* Long artist + 7-digit score must truncate cleanly with >=2 spaces gap */
    lib_reload.songs[1].high_score = 1234567u;
    song_library_format_artist_with_hs(&lib_reload.songs[1], artist_row, sizeof(artist_row));
    CHECK(strlen(artist_row) == 31u, "long artist row must stay 31 chars");
    CHECK(strcmp(artist_row + 21, "HI:1234567") == 0, "HI:1234567 must be right-aligned");
    CHECK(artist_row[19] == ' ' && artist_row[20] == ' ', "must keep 2 spaces before HI:");
}

int main(void)
{
    test_manifest_parsing();
    test_sd_audio_streaming_and_wraparound();
    test_sd_audio_errors_and_underrun();
    test_hid_keyboard_chords_holds_disconnect();
    test_highscores_roundtrip_and_display();

    if (g_failures != 0) {
        fprintf(stderr, "FAILED: %d console module test(s) failed.\n", g_failures);
        return 1;
    }

    printf("PASS: song_library (manifest+highscores), sd_audio_stream (ring wrap/EOF/errors/underrun), and hid_keyboard (chords/holds/rollover/disconnect)\n");
    return 0;
}
