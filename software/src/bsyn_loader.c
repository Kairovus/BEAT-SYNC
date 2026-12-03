#include "bsyn_loader.h"

#include <string.h>

#include "beat_sync_regs.h"

static uint16_t read_u16_le(const uint8_t *p)
{
    return (uint16_t)((uint16_t)p[0] | ((uint16_t)p[1] << 8));
}

static uint32_t read_u32_le(const uint8_t *p)
{
    return (uint32_t)p[0] |
           ((uint32_t)p[1] << 8) |
           ((uint32_t)p[2] << 16) |
           ((uint32_t)p[3] << 24);
}

static void decode_header(const uint8_t *buf, bsyn_header_t *header)
{
    memcpy(header->magic, buf + 0, 4);
    header->version = read_u16_le(buf + 4);
    header->header_bytes = read_u16_le(buf + 6);
    header->flags = read_u32_le(buf + 8);
    header->key_count = buf[12];
    header->record_bytes = buf[13];
    header->reserved0 = read_u16_le(buf + 14);
    header->note_count = read_u32_le(buf + 16);
    header->duration_ms = read_u32_le(buf + 20);
    header->lead_in_us = (int32_t)read_u32_le(buf + 24);
    header->audio_rate_hz = read_u32_le(buf + 28);
    memcpy(header->audio_name, buf + 32, BSYN_AUDIO_NAME_BYTES);
    header->chart_crc32 = read_u32_le(buf + 56);
    header->reserved1 = read_u32_le(buf + 60);
}

static void decode_note(const uint8_t *buf, bsyn_note_t *note)
{
    note->start_ms = read_u32_le(buf + 0);
    note->end_ms = read_u32_le(buf + 4);
    note->lane = buf[8];
    note->kind = buf[9];
    note->flags = read_u16_le(buf + 10);
    note->note_id = read_u32_le(buf + 12);
}

static int note_order_valid(const bsyn_note_t *prev, const bsyn_note_t *curr)
{
    if (curr->start_ms != prev->start_ms) {
        return curr->start_ms > prev->start_ms;
    }
    if (curr->lane != prev->lane) {
        return curr->lane > prev->lane;
    }
    if (curr->end_ms != prev->end_ms) {
        return curr->end_ms > prev->end_ms;
    }
    return curr->note_id >= prev->note_id;
}

uint32_t bsyn_crc32(const uint8_t *data, size_t length)
{
    uint32_t crc = 0xFFFFFFFFu;
    size_t i;

    if (data == NULL && length > 0u) {
        return 0u;
    }

    for (i = 0u; i < length; ++i) {
        uint32_t bit;
        crc ^= (uint32_t)data[i];
        for (bit = 0u; bit < 8u; ++bit) {
            if ((crc & 1u) != 0u) {
                crc = (crc >> 1) ^ 0xEDB88320u;
            } else {
                crc >>= 1;
            }
        }
    }

    return crc ^ 0xFFFFFFFFu;
}

int bsy_header_valid(const bsyn_header_t *header)
{
    if (header == NULL) {
        return 0;
    }
    if (memcmp(header->magic, "BSYN", 4) != 0 ||
        header->version != BSYN_VERSION_1 ||
        header->header_bytes != BSYN_HEADER_BYTES ||
        header->record_bytes != BSYN_RECORD_BYTES ||
        header->key_count != BSYN_KEY_COUNT ||
        (header->flags & BSYN_FLAG_MANIA) == 0u ||
        header->audio_rate_hz == 0u) {
        return 0;
    }
    if (memchr(header->audio_name, '\0', BSYN_AUDIO_NAME_BYTES) == NULL) {
        return 0;
    }
    return 1;
}

bsyn_status_t bsyn_validate_header(
    const bsyn_header_t *header,
    size_t file_size,
    uint32_t max_notes)
{
    uint64_t expected_size;

    if (header == NULL) {
        return BSYN_ERR_NULL_ARG;
    }
    if (file_size < BSYN_HEADER_BYTES) {
        return BSYN_ERR_TOO_SMALL;
    }
    if (!bsy_header_valid(header)) {
        return BSYN_ERR_BAD_HEADER;
    }
    if (header->note_count > max_notes) {
        return BSYN_ERR_TOO_MANY_NOTES;
    }

    expected_size = (uint64_t)BSYN_HEADER_BYTES +
                    ((uint64_t)header->note_count * (uint64_t)BSYN_RECORD_BYTES);
    if ((uint64_t)file_size != expected_size) {
        return BSYN_ERR_LENGTH_MISMATCH;
    }
    return BSYN_OK;
}

bsyn_status_t bsyn_validate_chart_buffer(
    const uint8_t *buffer,
    size_t length,
    uint32_t max_notes,
    bsyn_header_t *out_header)
{
    bsyn_header_t header;
    bsyn_status_t status;
    const uint8_t *records;
    size_t records_bytes;
    uint32_t computed_crc;
    uint32_t i;
    uint32_t max_end_ms = 0u;
    int saw_hold = 0;
    int require_sorted;
    bsyn_note_t prev_note;

    if (buffer == NULL) {
        return BSYN_ERR_NULL_ARG;
    }
    if (length < BSYN_HEADER_BYTES) {
        return BSYN_ERR_TOO_SMALL;
    }

    decode_header(buffer, &header);
    status = bsyn_validate_header(&header, length, max_notes);
    if (status != BSYN_OK) {
        return status;
    }

    records = buffer + BSYN_HEADER_BYTES;
    records_bytes = length - BSYN_HEADER_BYTES;
    computed_crc = bsyn_crc32(records, records_bytes);
    if (computed_crc != header.chart_crc32) {
        return BSYN_ERR_CRC_MISMATCH;
    }

    require_sorted = (header.flags & BSYN_FLAG_SORTED) != 0u;
    memset(&prev_note, 0, sizeof(prev_note));

    for (i = 0u; i < header.note_count; ++i) {
        bsyn_note_t note;
        decode_note(records + ((size_t)i * BSYN_RECORD_BYTES), &note);

        if (note.lane >= BSYN_KEY_COUNT) {
            return BSYN_ERR_BAD_RECORD;
        }
        if (note.kind == BSYN_NOTE_KIND_TAP) {
            if (note.end_ms != note.start_ms) {
                return BSYN_ERR_BAD_RECORD;
            }
        } else if (note.kind == BSYN_NOTE_KIND_HOLD) {
            if (note.end_ms < note.start_ms) {
                return BSYN_ERR_BAD_RECORD;
            }
            saw_hold = 1;
        } else {
            return BSYN_ERR_BAD_RECORD;
        }

        if (require_sorted && i > 0u && !note_order_valid(&prev_note, &note)) {
            return BSYN_ERR_UNSORTED;
        }

        if (note.end_ms > max_end_ms) {
            max_end_ms = note.end_ms;
        }
        prev_note = note;
    }

    if (header.duration_ms != max_end_ms) {
        return BSYN_ERR_BAD_HEADER;
    }
    if (((header.flags & BSYN_FLAG_HAS_HOLDS) != 0u) != (saw_hold != 0)) {
        return BSYN_ERR_BAD_HEADER;
    }

    if (out_header != NULL) {
        *out_header = header;
    }
    return BSYN_OK;
}

bsyn_status_t bsyn_load_chart_to_pl(
    const uint8_t *buffer,
    size_t length,
    const bsyn_pl_io_t *io,
    uint32_t max_notes,
    uint32_t poll_limit,
    int start_after_load,
    bsyn_header_t *out_header)
{
    bsyn_header_t header;
    bsyn_status_t status;
    const uint8_t *records;
    uint32_t i;
    uint32_t poll;
    int ready = 0;

    if (io == NULL ||
        io->write_reg32 == NULL ||
        io->read_reg32 == NULL ||
        io->write_bram32 == NULL ||
        poll_limit == 0u) {
        return BSYN_ERR_NULL_ARG;
    }

    /* Validate header, exact file size, CRC-32, and all note records before touching PL. */
    status = bsyn_validate_chart_buffer(buffer, length, max_notes, &header);
    if (status != BSYN_OK) {
        return status;
    }

    /* 1. Hold PL gameplay stopped and enter chart-load mode. */
    io->write_reg32(io->ctx, BEAT_SYNC_CONTROL, BEAT_SYNC_CONTROL_STOP | BEAT_SYNC_CONTROL_LOAD_BEGIN);

    /* 2. Copy tightly packed 16-byte note records into chart BRAM starting at offset 0. */
    records = buffer + BSYN_HEADER_BYTES;
    for (i = 0u; i < header.note_count; ++i) {
        const uint8_t *rec = records + ((size_t)i * BSYN_RECORD_BYTES);
        uint32_t base_offset = i * BEAT_SYNC_CHART_RECORD_STRIDE;
        uint32_t w;
        for (w = 0u; w < (BSYN_RECORD_BYTES / 4u); ++w) {
            io->write_bram32(io->ctx, base_offset + (w * 4u), read_u32_le(rec + ((size_t)w * 4u)));
        }
    }

    /* 3. Publish note count and commit the loaded chart. */
    io->write_reg32(io->ctx, BEAT_SYNC_CHART_COUNT, header.note_count);
    io->write_reg32(io->ctx, BEAT_SYNC_CONTROL, BEAT_SYNC_CONTROL_LOAD_COMMIT);

    /* 4. Wait until PL finishes commit without error and reports CHART_READY. */
    for (poll = 0u; poll < poll_limit; ++poll) {
        uint32_t pl_status = io->read_reg32(io->ctx, BEAT_SYNC_STATUS);
        if ((pl_status & BEAT_SYNC_STATUS_LOAD_ERROR) != 0u) {
            return BSYN_ERR_PL_REJECTED;
        }
        if ((pl_status & BEAT_SYNC_STATUS_LOAD_BUSY) == 0u &&
            (pl_status & BEAT_SYNC_STATUS_CHART_READY) != 0u) {
            ready = 1;
            break;
        }
    }

    if (!ready) {
        return BSYN_ERR_PL_TIMEOUT;
    }

    /* 5. Optionally start gameplay only after PL confirms a valid committed chart. */
    if (start_after_load) {
        io->write_reg32(io->ctx, BEAT_SYNC_CONTROL, BEAT_SYNC_CONTROL_START);
    }

    if (out_header != NULL) {
        *out_header = header;
    }
    return BSYN_OK;
}

#ifndef BSYN_NO_FATFS
FRESULT bsy_load_header(FIL *file, bsyn_header_t *header)
{
    uint8_t raw[BSYN_HEADER_BYTES];
    UINT bytes_read = 0;

    if (file == NULL || header == NULL) {
        return FR_INVALID_PARAMETER;
    }
    if (f_lseek(file, 0) != FR_OK) {
        return FR_INVALID_OBJECT;
    }
    if (f_read(file, raw, sizeof(raw), &bytes_read) != FR_OK || bytes_read != sizeof(raw)) {
        return FR_INT_ERR;
    }
    decode_header(raw, header);
    return FR_OK;
}

bsyn_status_t bsyn_read_file_all(
    FIL *file,
    uint8_t *buffer,
    size_t buffer_capacity,
    size_t *out_length)
{
    FSIZE_t file_size;
    size_t remaining;
    size_t total_read = 0u;

    if (file == NULL || buffer == NULL || out_length == NULL) {
        return BSYN_ERR_NULL_ARG;
    }

    file_size = f_size(file);
    if (file_size < BSYN_HEADER_BYTES) {
        return BSYN_ERR_TOO_SMALL;
    }
    if ((uint64_t)file_size > (uint64_t)buffer_capacity) {
        return BSYN_ERR_TOO_MANY_NOTES;
    }
    if (f_lseek(file, 0) != FR_OK) {
        return BSYN_ERR_IO;
    }

    remaining = (size_t)file_size;
    while (remaining > 0u) {
        UINT chunk = (remaining > 32768u) ? 32768u : (UINT)remaining;
        UINT got = 0u;
        if (f_read(file, buffer + total_read, chunk, &got) != FR_OK || got == 0u) {
            return BSYN_ERR_IO;
        }
        total_read += (size_t)got;
        remaining -= (size_t)got;
    }

    *out_length = total_read;
    return BSYN_OK;
}
#endif
