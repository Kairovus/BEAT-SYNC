#include "sd_audio_stream.h"

#include <string.h>

#include "beat_sync_regs.h"

static uint32_t read_u32_le(const uint8_t *p)
{
    return (uint32_t)p[0] |
           ((uint32_t)p[1] << 8) |
           ((uint32_t)p[2] << 16) |
           ((uint32_t)p[3] << 24);
}

static uint32_t ring_free_samples(const sd_audio_stream_t *s)
{
    return (s->ring_capacity > s->ring_count) ? (s->ring_capacity - s->ring_count) : 0u;
}

static void ring_push_sample(sd_audio_stream_t *s, uint32_t sample)
{
    if (s->ring_buf == NULL || s->ring_count >= s->ring_capacity) {
        return;
    }
    s->ring_buf[s->ring_head] = sample;
    s->ring_head = (s->ring_head + 1u) & (s->ring_capacity - 1u);
    s->ring_count++;
}

static uint32_t ring_pop_sample(sd_audio_stream_t *s)
{
    uint32_t val;
    if (s->ring_buf == NULL || s->ring_count == 0u) {
        return 0u;
    }
    val = s->ring_buf[s->ring_tail];
    s->ring_tail = (s->ring_tail + 1u) & (s->ring_capacity - 1u);
    s->ring_count--;
    return val;
}

/* Read one chunk (up to SD_AUDIO_CHUNK_BYTES) into the software ring buffer. */
static int refill_ring_one_chunk(sd_audio_stream_t *s)
{
    static uint8_t chunk_tmp[SD_AUDIO_CHUNK_BYTES] __attribute__((aligned(64)));
    uint32_t free_samps;
    size_t max_bytes;
    int got;
    size_t idx = 0u;

    if (s->mode != SD_AUDIO_SRC_READER || s->read_fn == NULL || s->eof_reached || s->read_error) {
        return 0;
    }

    free_samps = ring_free_samples(s);
    if (free_samps < 2u) {
        return 0;
    }

    max_bytes = (size_t)(free_samps - 1u) * 4u;
    if (max_bytes > sizeof(chunk_tmp)) {
        max_bytes = sizeof(chunk_tmp);
    }

    got = s->read_fn(s->reader_ctx, chunk_tmp, max_bytes);
    if (got < 0) {
        s->read_error = 1;
        return -1;
    }
    if (got == 0) {
        s->eof_reached = 1;
        s->partial_len = 0u;
        return 0;
    }

    s->bytes_read += (uint32_t)got;

    /* Complete any partial 4-byte stereo sample left over from previous chunk. */
    if (s->partial_len > 0u) {
        while (s->partial_len < 4u && idx < (size_t)got) {
            s->partial[s->partial_len++] = chunk_tmp[idx++];
        }
        if (s->partial_len == 4u) {
            ring_push_sample(s, read_u32_le(s->partial));
            s->partial_len = 0u;
        }
    }

    while (idx + 4u <= (size_t)got) {
        ring_push_sample(s, read_u32_le(chunk_tmp + idx));
        idx += 4u;
    }

    while (idx < (size_t)got) {
        s->partial[s->partial_len++] = chunk_tmp[idx++];
    }

    return got;
}

static void push_to_pl_fifo(
    sd_audio_stream_t *s,
    const sd_audio_pl_io_t *pl_io,
    uint32_t fifo_target)
{
    uint32_t st;
    uint32_t count;

    if (s == NULL || pl_io == NULL || pl_io->read_reg32 == NULL || pl_io->write_reg32 == NULL) {
        return;
    }
    if (!s->active) {
        return;
    }

    if (fifo_target > BEAT_SYNC_AUDIO_FIFO_DEPTH) {
        fifo_target = BEAT_SYNC_AUDIO_FIFO_DEPTH;
    }

    st = pl_io->read_reg32(pl_io->ctx, BEAT_SYNC_AUDIO_FIFO_STATUS);
    count = st & BEAT_SYNC_AUDIO_COUNT_MASK;

    /* Detect underrun if hardware FIFO went completely empty while audio still has data. */
    if ((st & BEAT_SYNC_AUDIO_EMPTY) != 0u && s->samples_pushed > 0u && !sd_audio_stream_is_finished(s)) {
        s->underrun_count++;
    }

    if (s->mode == SD_AUDIO_SRC_MEMORY) {
        while (count < fifo_target && s->mem_cursor < s->mem_total_samples) {
            pl_io->write_reg32(pl_io->ctx, BEAT_SYNC_AUDIO_FIFO_DATA, s->mem_samples[s->mem_cursor]);
            s->mem_cursor++;
            s->samples_pushed++;
            count++;
        }
        if (s->mem_cursor >= s->mem_total_samples) {
            s->eof_reached = 1;
        }
    } else if (s->mode == SD_AUDIO_SRC_READER) {
        while (count < fifo_target && s->ring_count > 0u) {
            uint32_t sample = ring_pop_sample(s);
            pl_io->write_reg32(pl_io->ctx, BEAT_SYNC_AUDIO_FIFO_DATA, sample);
            s->samples_pushed++;
            count++;
        }
    }
}

void sd_audio_stream_init(
    sd_audio_stream_t *stream,
    uint32_t *ring_storage,
    uint32_t ring_capacity_samples)
{
    if (stream == NULL) {
        return;
    }
    memset(stream, 0, sizeof(*stream));
    stream->ring_buf = ring_storage;
    stream->ring_capacity = ring_capacity_samples;
}

int sd_audio_stream_attach_reader(
    sd_audio_stream_t *stream,
    sd_audio_read_fn read_fn,
    sd_audio_close_fn close_fn,
    void *reader_ctx)
{
    if (stream == NULL || read_fn == NULL || stream->ring_buf == NULL ||
        stream->ring_capacity < 4u || (stream->ring_capacity & (stream->ring_capacity - 1u)) != 0u) {
        return -1;
    }

    sd_audio_stream_close(stream);
    stream->mode = SD_AUDIO_SRC_READER;
    stream->read_fn = read_fn;
    stream->close_fn = close_fn;
    stream->reader_ctx = reader_ctx;
    stream->ring_head = 0u;
    stream->ring_tail = 0u;
    stream->ring_count = 0u;
    stream->partial_len = 0u;
    stream->active = 1;
    stream->eof_reached = 0;
    stream->read_error = 0;
    stream->underrun_count = 0u;
    stream->samples_pushed = 0u;
    stream->bytes_read = 0u;
    return 0;
}

int sd_audio_stream_attach_memory(
    sd_audio_stream_t *stream,
    const uint32_t *samples,
    uint32_t total_samples)
{
    if (stream == NULL || samples == NULL || total_samples == 0u) {
        return -1;
    }

    sd_audio_stream_close(stream);
    stream->mode = SD_AUDIO_SRC_MEMORY;
    stream->mem_samples = samples;
    stream->mem_total_samples = total_samples;
    stream->mem_cursor = 0u;
    stream->active = 1;
    stream->eof_reached = 0;
    stream->read_error = 0;
    stream->underrun_count = 0u;
    stream->samples_pushed = 0u;
    stream->bytes_read = total_samples * 4u;
    return 0;
}

void sd_audio_stream_rewind_memory(sd_audio_stream_t *stream)
{
    if (stream == NULL || stream->mode != SD_AUDIO_SRC_MEMORY) {
        return;
    }
    stream->mem_cursor = 0u;
    stream->eof_reached = 0;
    stream->underrun_count = 0u;
    stream->samples_pushed = 0u;
}

int sd_audio_stream_prefill(
    sd_audio_stream_t *stream,
    const sd_audio_pl_io_t *pl_io,
    uint32_t fifo_prefill_target)
{
    uint32_t prefill_chunks = 0u;

    if (stream == NULL || !stream->active) {
        return 0;
    }

    if (stream->mode == SD_AUDIO_SRC_READER) {
        /* Fill software ring up to at least 75% capacity before playback begins. */
        while (!stream->eof_reached && !stream->read_error &&
               ring_free_samples(stream) >= SD_AUDIO_CHUNK_SAMPLES &&
               prefill_chunks < (stream->ring_capacity / SD_AUDIO_CHUNK_SAMPLES)) {
            if (refill_ring_one_chunk(stream) < 0) {
                return -1;
            }
            prefill_chunks++;
        }
    }

    push_to_pl_fifo(stream, pl_io, fifo_prefill_target);
    return stream->read_error ? -1 : 0;
}

void sd_audio_stream_service(
    sd_audio_stream_t *stream,
    const sd_audio_pl_io_t *pl_io,
    uint32_t fifo_target)
{
    uint32_t st;
    uint32_t count;

    if (stream == NULL || !stream->active || pl_io == NULL ||
        pl_io->read_reg32 == NULL || pl_io->write_reg32 == NULL) {
        return;
    }

    /* 1. Always top up the hardware FIFO first from RAM (< 30 us). */
    push_to_pl_fifo(stream, pl_io, fifo_target);

    /* 2. Only perform a 4 KiB SD chunk read while PL FIFO has comfortable headroom (>= 15 ms),
     *    OR if the software ring is critically low (< 1 chunk). */
    if (stream->mode == SD_AUDIO_SRC_READER && !stream->eof_reached && !stream->read_error) {
        if (ring_free_samples(stream) >= SD_AUDIO_CHUNK_SAMPLES) {
            st = pl_io->read_reg32(pl_io->ctx, BEAT_SYNC_AUDIO_FIFO_STATUS);
            count = st & BEAT_SYNC_AUDIO_COUNT_MASK;
            if (count >= SD_AUDIO_MIN_FIFO_FOR_IO || stream->ring_count < SD_AUDIO_CHUNK_SAMPLES) {
                (void)refill_ring_one_chunk(stream);
                /* Immediately top up FIFO again after SD read returns. */
                push_to_pl_fifo(stream, pl_io, fifo_target);
            }
        }
    }
}

int sd_audio_stream_is_finished(const sd_audio_stream_t *stream)
{
    if (stream == NULL || !stream->active) {
        return 1;
    }
    if (stream->mode == SD_AUDIO_SRC_MEMORY) {
        return (stream->mem_cursor >= stream->mem_total_samples) ? 1 : 0;
    }
    if (stream->mode == SD_AUDIO_SRC_READER) {
        return ((stream->eof_reached || stream->read_error) && stream->ring_count == 0u) ? 1 : 0;
    }
    return 1;
}

void sd_audio_stream_close(sd_audio_stream_t *stream)
{
    if (stream == NULL) {
        return;
    }

    if (stream->close_fn != NULL) {
        stream->close_fn(stream->reader_ctx);
    }

#ifndef BSYN_NO_FATFS
    if (stream->fatfs_open) {
        f_close(&stream->fatfs_file);
        stream->fatfs_open = 0;
    }
#endif

    stream->mode = SD_AUDIO_SRC_NONE;
    stream->read_fn = NULL;
    stream->close_fn = NULL;
    stream->reader_ctx = NULL;
    stream->mem_samples = NULL;
    stream->mem_total_samples = 0u;
    stream->mem_cursor = 0u;
    stream->ring_head = 0u;
    stream->ring_tail = 0u;
    stream->ring_count = 0u;
    stream->partial_len = 0u;
    stream->active = 0;
    stream->eof_reached = 0;
    stream->read_error = 0;
}

#ifndef BSYN_NO_FATFS
static int fatfs_read_adapter(void *ctx, uint8_t *dst, size_t max_bytes)
{
    FIL *fp = (FIL *)ctx;
    UINT got = 0u;
    FRESULT res;

    res = f_read(fp, dst, (UINT)max_bytes, &got);
    if (res != FR_OK) {
        return -1;
    }
    return (int)got;
}

int sd_audio_stream_open_sd(
    sd_audio_stream_t *stream,
    const char *pcm_path)
{
    FRESULT res;

    if (stream == NULL || pcm_path == NULL || pcm_path[0] == '\0') {
        return -1;
    }

    sd_audio_stream_close(stream);

    res = f_open(&stream->fatfs_file, pcm_path, FA_READ);
    if (res != FR_OK) {
        return -1;
    }

    /*
     * Attach reader BEFORE marking fatfs_open=1 because sd_audio_stream_attach_reader()
     * calls sd_audio_stream_close(stream), which would otherwise close fatfs_file!
     */
    if (sd_audio_stream_attach_reader(stream, fatfs_read_adapter, NULL, &stream->fatfs_file) != 0) {
        f_close(&stream->fatfs_file);
        return -1;
    }
    stream->fatfs_open = 1;
    return 0;
}
#endif
