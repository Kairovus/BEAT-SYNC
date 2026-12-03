#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "beat_sync_regs.h"
#include "bsyn_loader.h"

#define MAX_MOCK_BRAM_WORDS 256u
#define MAX_LOG_EVENTS      64u

typedef struct {
    uint32_t reg_offset;
    uint32_t value;
} reg_write_event_t;

typedef struct {
    uint32_t bram_words[MAX_MOCK_BRAM_WORDS];
    uint32_t bram_write_count;
    reg_write_event_t reg_writes[MAX_LOG_EVENTS];
    uint32_t reg_write_count;
    uint32_t chart_count_reg;
    uint32_t status_sequence[16];
    uint32_t status_seq_len;
    uint32_t status_reads;
    int started;
} mock_pl_t;

static int g_failures = 0;

#define CHECK(cond, msg)                                                      \
    do {                                                                      \
        if (!(cond)) {                                                        \
            fprintf(stderr, "FAIL [%s:%d]: %s\n", __FILE__, __LINE__, (msg)); \
            g_failures++;                                                     \
            return;                                                           \
        }                                                                     \
    } while (0)

static void write_u16_le(uint8_t *p, uint16_t v)
{
    p[0] = (uint8_t)(v & 0xFFu);
    p[1] = (uint8_t)((v >> 8) & 0xFFu);
}

static void write_u32_le(uint8_t *p, uint32_t v)
{
    p[0] = (uint8_t)(v & 0xFFu);
    p[1] = (uint8_t)((v >> 8) & 0xFFu);
    p[2] = (uint8_t)((v >> 16) & 0xFFu);
    p[3] = (uint8_t)((v >> 24) & 0xFFu);
}

static void mock_write_reg32(void *ctx, uint32_t reg_offset, uint32_t value)
{
    mock_pl_t *pl = (mock_pl_t *)ctx;
    if (pl->reg_write_count < MAX_LOG_EVENTS) {
        pl->reg_writes[pl->reg_write_count].reg_offset = reg_offset;
        pl->reg_writes[pl->reg_write_count].value = value;
    }
    pl->reg_write_count++;
    if (reg_offset == BEAT_SYNC_CHART_COUNT) {
        pl->chart_count_reg = value;
    }
    if (reg_offset == BEAT_SYNC_CONTROL && (value & BEAT_SYNC_CONTROL_START) != 0u) {
        pl->started = 1;
    }
}

static uint32_t mock_read_reg32(void *ctx, uint32_t reg_offset)
{
    mock_pl_t *pl = (mock_pl_t *)ctx;
    uint32_t idx;
    if (reg_offset != BEAT_SYNC_STATUS) {
        return 0u;
    }
    idx = pl->status_reads++;
    if (pl->status_seq_len == 0u) {
        return BEAT_SYNC_STATUS_CHART_READY;
    }
    if (idx >= pl->status_seq_len) {
        return pl->status_sequence[pl->status_seq_len - 1u];
    }
    return pl->status_sequence[idx];
}

static void mock_write_bram32(void *ctx, uint32_t byte_offset, uint32_t value)
{
    mock_pl_t *pl = (mock_pl_t *)ctx;
    uint32_t word_index = byte_offset / 4u;
    if ((byte_offset % 4u) == 0u && word_index < MAX_MOCK_BRAM_WORDS) {
        pl->bram_words[word_index] = value;
    }
    pl->bram_write_count++;
}

static bsyn_pl_io_t make_mock_io(mock_pl_t *pl)
{
    bsyn_pl_io_t io;
    io.ctx = pl;
    io.write_reg32 = mock_write_reg32;
    io.read_reg32 = mock_read_reg32;
    io.write_bram32 = mock_write_bram32;
    return io;
}

static size_t build_sample_chart(uint8_t *buf, size_t cap, const bsyn_note_t *notes, uint32_t count)
{
    size_t total = BSYN_HEADER_BYTES + ((size_t)count * BSYN_RECORD_BYTES);
    uint32_t flags = BSYN_FLAG_MANIA | BSYN_FLAG_SORTED;
    uint32_t duration_ms = 0u;
    uint32_t i;
    uint32_t crc;

    if (total > cap) {
        return 0u;
    }
    memset(buf, 0, total);

    for (i = 0u; i < count; ++i) {
        uint8_t *rec = buf + BSYN_HEADER_BYTES + ((size_t)i * BSYN_RECORD_BYTES);
        write_u32_le(rec + 0, notes[i].start_ms);
        write_u32_le(rec + 4, notes[i].end_ms);
        rec[8] = notes[i].lane;
        rec[9] = notes[i].kind;
        write_u16_le(rec + 10, notes[i].flags);
        write_u32_le(rec + 12, notes[i].note_id);
        if (notes[i].kind == BSYN_NOTE_KIND_HOLD) {
            flags |= BSYN_FLAG_HAS_HOLDS;
        }
        if (notes[i].end_ms > duration_ms) {
            duration_ms = notes[i].end_ms;
        }
    }

    crc = bsyn_crc32(buf + BSYN_HEADER_BYTES, (size_t)count * BSYN_RECORD_BYTES);

    memcpy(buf + 0, "BSYN", 4);
    write_u16_le(buf + 4, BSYN_VERSION_1);
    write_u16_le(buf + 6, BSYN_HEADER_BYTES);
    write_u32_le(buf + 8, flags);
    buf[12] = BSYN_KEY_COUNT;
    buf[13] = BSYN_RECORD_BYTES;
    write_u16_le(buf + 14, 0u);
    write_u32_le(buf + 16, count);
    write_u32_le(buf + 20, duration_ms);
    write_u32_le(buf + 24, 0u);
    write_u32_le(buf + 28, 48000u);
    memcpy(buf + 32, "audio.wav", 10);
    write_u32_le(buf + 56, crc);
    write_u32_le(buf + 60, 0u);
    return total;
}

static void test_valid_load_sequence(void)
{
    bsyn_note_t notes[3] = {
        {1000u, 1000u, 0u, BSYN_NOTE_KIND_TAP, 0u, 0u},
        {1000u, 1000u, 3u, BSYN_NOTE_KIND_TAP, 0u, 1u},
        {1500u, 2200u, 1u, BSYN_NOTE_KIND_HOLD, 0u, 2u}
    };
    uint8_t buf[BSYN_HEADER_BYTES + (3u * BSYN_RECORD_BYTES)];
    size_t len = build_sample_chart(buf, sizeof(buf), notes, 3u);
    mock_pl_t pl;
    bsyn_pl_io_t io = make_mock_io(&pl);
    bsyn_header_t hdr;
    bsyn_status_t st;

    memset(&pl, 0, sizeof(pl));
    pl.status_sequence[0] = BEAT_SYNC_STATUS_LOAD_BUSY;
    pl.status_sequence[1] = BEAT_SYNC_STATUS_LOAD_BUSY;
    pl.status_sequence[2] = BEAT_SYNC_STATUS_CHART_READY;
    pl.status_seq_len = 3u;

    st = bsyn_load_chart_to_pl(buf, len, &io, 16u, 10u, 1, &hdr);
    CHECK(st == BSYN_OK, "Valid chart load should succeed");
    CHECK(hdr.note_count == 3u && hdr.duration_ms == 2200u, "Decoded header mismatch");
    CHECK(pl.bram_write_count == 12u, "Expected 3 notes * 4 words written to BRAM");
    CHECK(pl.bram_words[0] == 1000u && pl.bram_words[1] == 1000u, "Record 0 timestamps mismatch");
    CHECK(pl.bram_words[2] == 0x00000000u && pl.bram_words[3] == 0u, "Record 0 metadata mismatch");
    CHECK(pl.bram_words[8] == 1500u && pl.bram_words[9] == 2200u, "Record 2 hold timestamps mismatch");
    CHECK((pl.bram_words[10] & 0xFFFFu) == 0x0101u, "Record 2 lane=1 kind=1 packing mismatch");
    CHECK(pl.chart_count_reg == 3u, "CHART_COUNT register mismatch");
    CHECK(pl.reg_write_count == 4u, "Expected STOP|LOAD_BEGIN, CHART_COUNT, LOAD_COMMIT, START");
    CHECK(pl.reg_writes[0].reg_offset == BEAT_SYNC_CONTROL &&
          pl.reg_writes[0].value == (BEAT_SYNC_CONTROL_STOP | BEAT_SYNC_CONTROL_LOAD_BEGIN),
          "First write must be STOP|LOAD_BEGIN");
    CHECK(pl.reg_writes[1].reg_offset == BEAT_SYNC_CHART_COUNT && pl.reg_writes[1].value == 3u,
          "Second write must publish CHART_COUNT");
    CHECK(pl.reg_writes[2].reg_offset == BEAT_SYNC_CONTROL &&
          pl.reg_writes[2].value == BEAT_SYNC_CONTROL_LOAD_COMMIT,
          "Third write must be LOAD_COMMIT");
    CHECK(pl.reg_writes[3].reg_offset == BEAT_SYNC_CONTROL &&
          pl.reg_writes[3].value == BEAT_SYNC_CONTROL_START,
          "Fourth write must be START after CHART_READY");
    CHECK(pl.status_reads == 3u, "Expected 3 STATUS polls until CHART_READY");
    CHECK(pl.started == 1, "Expected gameplay started");
}

static void test_corrupted_crc_rejected_before_pl_writes(void)
{
    bsyn_note_t notes[1] = {{500u, 500u, 2u, BSYN_NOTE_KIND_TAP, 0u, 0u}};
    uint8_t buf[BSYN_HEADER_BYTES + BSYN_RECORD_BYTES];
    size_t len = build_sample_chart(buf, sizeof(buf), notes, 1u);
    mock_pl_t pl;
    bsyn_pl_io_t io = make_mock_io(&pl);
    bsyn_status_t st;

    memset(&pl, 0, sizeof(pl));
    buf[BSYN_HEADER_BYTES] ^= 0x01u; /* Corrupt payload byte. */

    st = bsyn_load_chart_to_pl(buf, len, &io, 16u, 10u, 1, NULL);
    CHECK(st == BSYN_ERR_CRC_MISMATCH, "Corrupted payload must fail CRC");
    CHECK(pl.bram_write_count == 0u && pl.reg_write_count == 0u && pl.started == 0,
          "Corrupted chart must not touch PL registers or BRAM");
}

static void test_truncated_and_trailing_bytes_rejected(void)
{
    bsyn_note_t notes[2] = {
        {500u, 500u, 0u, BSYN_NOTE_KIND_TAP, 0u, 0u},
        {800u, 800u, 1u, BSYN_NOTE_KIND_TAP, 0u, 1u}
    };
    uint8_t buf[BSYN_HEADER_BYTES + (2u * BSYN_RECORD_BYTES) + 4u];
    size_t len = build_sample_chart(buf, sizeof(buf), notes, 2u);
    mock_pl_t pl;
    bsyn_pl_io_t io = make_mock_io(&pl);

    memset(&pl, 0, sizeof(pl));
    CHECK(bsyn_load_chart_to_pl(buf, len - 1u, &io, 16u, 10u, 1, NULL) == BSYN_ERR_LENGTH_MISMATCH,
          "Truncated file must fail length check");
    CHECK(bsyn_load_chart_to_pl(buf, len + 4u, &io, 16u, 10u, 1, NULL) == BSYN_ERR_LENGTH_MISMATCH,
          "Trailing bytes must fail length check");
    CHECK(bsyn_load_chart_to_pl(buf, BSYN_HEADER_BYTES - 1u, &io, 16u, 10u, 1, NULL) == BSYN_ERR_TOO_SMALL,
          "Short header must return BSYN_ERR_TOO_SMALL");
    CHECK(pl.bram_write_count == 0u && pl.reg_write_count == 0u,
          "Invalid lengths must not touch PL");
}

static void test_bad_records_and_order_rejected(void)
{
    bsyn_note_t bad_lane[1] = {{100u, 100u, 4u, BSYN_NOTE_KIND_TAP, 0u, 0u}};
    bsyn_note_t bad_hold[1] = {{500u, 400u, 1u, BSYN_NOTE_KIND_HOLD, 0u, 0u}};
    bsyn_note_t unsorted[2] = {
        {900u, 900u, 0u, BSYN_NOTE_KIND_TAP, 0u, 0u},
        {800u, 800u, 0u, BSYN_NOTE_KIND_TAP, 0u, 1u}
    };
    uint8_t buf[BSYN_HEADER_BYTES + (2u * BSYN_RECORD_BYTES)];
    size_t len;

    len = build_sample_chart(buf, sizeof(buf), bad_lane, 1u);
    CHECK(bsyn_validate_chart_buffer(buf, len, 16u, NULL) == BSYN_ERR_BAD_RECORD,
          "Lane >= 4 must be rejected");

    len = build_sample_chart(buf, sizeof(buf), bad_hold, 1u);
    CHECK(bsyn_validate_chart_buffer(buf, len, 16u, NULL) == BSYN_ERR_BAD_RECORD,
          "Hold ending before start must be rejected");

    len = build_sample_chart(buf, sizeof(buf), unsorted, 2u);
    CHECK(bsyn_validate_chart_buffer(buf, len, 16u, NULL) == BSYN_ERR_UNSORTED,
          "Unsorted chart with BSYN_FLAG_SORTED must be rejected");

    len = build_sample_chart(buf, sizeof(buf), unsorted, 1u);
    CHECK(bsyn_validate_chart_buffer(buf, len, 0u, NULL) == BSYN_ERR_TOO_MANY_NOTES,
          "Chart exceeding max_notes must be rejected");
}

static void test_pl_error_and_timeout_prevent_start(void)
{
    bsyn_note_t notes[1] = {{250u, 250u, 0u, BSYN_NOTE_KIND_TAP, 0u, 0u}};
    uint8_t buf[BSYN_HEADER_BYTES + BSYN_RECORD_BYTES];
    size_t len = build_sample_chart(buf, sizeof(buf), notes, 1u);
    mock_pl_t pl;
    bsyn_pl_io_t io = make_mock_io(&pl);

    memset(&pl, 0, sizeof(pl));
    pl.status_sequence[0] = BEAT_SYNC_STATUS_LOAD_ERROR;
    pl.status_seq_len = 1u;
    CHECK(bsyn_load_chart_to_pl(buf, len, &io, 16u, 5u, 1, NULL) == BSYN_ERR_PL_REJECTED,
          "LOAD_ERROR must return BSYN_ERR_PL_REJECTED");
    CHECK(pl.started == 0, "START must never be asserted after LOAD_ERROR");

    memset(&pl, 0, sizeof(pl));
    pl.status_sequence[0] = BEAT_SYNC_STATUS_LOAD_BUSY;
    pl.status_seq_len = 1u;
    CHECK(bsyn_load_chart_to_pl(buf, len, &io, 16u, 5u, 1, NULL) == BSYN_ERR_PL_TIMEOUT,
          "Stuck LOAD_BUSY must return BSYN_ERR_PL_TIMEOUT");
    CHECK(pl.status_reads == 5u && pl.started == 0,
          "START must never be asserted on timeout");
}

static void test_empty_valid_chart_and_crc_vector(void)
{
    const uint8_t check_vec[] = "123456789";
    uint8_t buf[BSYN_HEADER_BYTES];
    size_t len = build_sample_chart(buf, sizeof(buf), NULL, 0u);
    mock_pl_t pl;
    bsyn_pl_io_t io = make_mock_io(&pl);

    CHECK(bsyn_crc32(check_vec, 9u) == 0xCBF43926u, "IEEE CRC-32 test vector mismatch");
    CHECK(bsyn_crc32(NULL, 0u) == 0u, "Empty CRC-32 must be 0");

    memset(&pl, 0, sizeof(pl));
    pl.status_sequence[0] = BEAT_SYNC_STATUS_CHART_READY;
    pl.status_seq_len = 1u;
    CHECK(bsyn_load_chart_to_pl(buf, len, &io, 16u, 5u, 0, NULL) == BSYN_OK,
          "Empty valid chart should load cleanly");
    CHECK(pl.bram_write_count == 0u && pl.chart_count_reg == 0u && pl.started == 0,
          "Empty chart load-only should write 0 notes and not start");
}

int main(void)
{
    test_valid_load_sequence();
    test_corrupted_crc_rejected_before_pl_writes();
    test_truncated_and_trailing_bytes_rejected();
    test_bad_records_and_order_rejected();
    test_pl_error_and_timeout_prevent_start();
    test_empty_valid_chart_and_crc_vector();

    if (g_failures != 0) {
        fprintf(stderr, "FAILED: %d test assertion(s)\n", g_failures);
        return 1;
    }
    printf("PASS: all bsyn_loader C unit tests passed\n");
    return 0;
}
