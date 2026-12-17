#ifndef BEAT_SYNC_SD_AUDIO_STREAM_H
#define BEAT_SYNC_SD_AUDIO_STREAM_H

#include <stddef.h>
#include <stdint.h>

#ifndef BSYN_NO_FATFS
#include "ff.h"
#endif

/*
 * 64 KiB circular stereo PCM ring buffer (16,384 x 32-bit stereo samples = ~335 ms
 * at 48,828 Hz) fed in 4 KiB chunks (~21 ms per chunk, < 2 ms per 50 MHz SDIO read)
 * so the 21 ms PL hardware audio FIFO never starves during SD reads.
 */
#define SD_AUDIO_RING_SAMPLES       16384u
#define SD_AUDIO_RING_MASK          (SD_AUDIO_RING_SAMPLES - 1u)
#define SD_AUDIO_CHUNK_SAMPLES      1024u
#define SD_AUDIO_CHUNK_BYTES        (SD_AUDIO_CHUNK_SAMPLES * 4u)
#define SD_AUDIO_PREFILL_FIFO       512u
#define SD_AUDIO_TARGET_FIFO        896u
#define SD_AUDIO_MIN_FIFO_FOR_IO    768u

/* Abstract streaming read callback (returns bytes read, 0 on EOF, <0 on I/O error). */
typedef int (*sd_audio_read_fn)(void *ctx, uint8_t *dst, size_t max_bytes);
typedef void (*sd_audio_close_fn)(void *ctx);

/* PL AXI register callbacks (matches bsyn_pl_io_t conventions). */
typedef void (*sd_audio_write_reg32_fn)(void *ctx, uint32_t reg_offset, uint32_t value);
typedef uint32_t (*sd_audio_read_reg32_fn)(void *ctx, uint32_t reg_offset);

typedef struct {
    void *ctx;
    sd_audio_write_reg32_fn write_reg32;
    sd_audio_read_reg32_fn read_reg32;
} sd_audio_pl_io_t;

typedef enum {
    SD_AUDIO_SRC_NONE = 0,
    SD_AUDIO_SRC_READER = 1,
    SD_AUDIO_SRC_MEMORY = 2
} sd_audio_src_mode_t;

typedef struct {
    sd_audio_src_mode_t mode;

    /* Streaming reader backend (FatFs or mock reader in host tests) */
    sd_audio_read_fn read_fn;
    sd_audio_close_fn close_fn;
    void *reader_ctx;
    uint32_t *ring_buf;
    uint32_t ring_capacity; /* power of 2 in stereo samples */
    uint32_t ring_head;
    uint32_t ring_tail;
    uint32_t ring_count;

    /* Memory buffer backend (JTAG DDR3 staging compatibility) */
    const uint32_t *mem_samples;
    uint32_t mem_total_samples;
    uint32_t mem_cursor;

    /* Leftover partial-sample bytes (< 4 bytes across misaligned reads) */
    uint8_t partial[4];
    uint8_t partial_len;

    /* Runtime status & diagnostics */
    int active;
    int eof_reached;
    int read_error;
    uint32_t underrun_count;
    uint32_t samples_pushed;
    uint32_t bytes_read;

#ifndef BSYN_NO_FATFS
    FIL fatfs_file;
    int fatfs_open;
#endif
} sd_audio_stream_t;

/* Initialize a stream to idle/closed state with a caller-supplied power-of-2 ring buffer. */
void sd_audio_stream_init(
    sd_audio_stream_t *stream,
    uint32_t *ring_storage,
    uint32_t ring_capacity_samples);

/* Bind an abstract streaming reader (used by FatFs wrapper and host unit tests). */
int sd_audio_stream_attach_reader(
    sd_audio_stream_t *stream,
    sd_audio_read_fn read_fn,
    sd_audio_close_fn close_fn,
    void *reader_ctx);

/* Bind a linear in-memory stereo PCM buffer (preserves JTAG DDR3 staging). */
int sd_audio_stream_attach_memory(
    sd_audio_stream_t *stream,
    const uint32_t *samples,
    uint32_t total_samples);

/* Rewind a memory-backed stream to sample 0. */
void sd_audio_stream_rewind_memory(sd_audio_stream_t *stream);

/*
 * Fill the RAM ring buffer before playback starts and prefill the PL audio FIFO
 * up to `fifo_prefill_target` samples (e.g. 512).
 */
int sd_audio_stream_prefill(
    sd_audio_stream_t *stream,
    const sd_audio_pl_io_t *pl_io,
    uint32_t fifo_prefill_target);

/*
 * Non-blocking service call invoked frequently during STATE_PLAYING:
 * 1. Tops up PL audio FIFO to `fifo_target` from RAM ring (or memory).
 * 2. Detects FIFO underruns while active audio remains.
 * 3. Reads at most ONE 4 KiB chunk from SD when PL FIFO >= SD_AUDIO_MIN_FIFO_FOR_IO
 *    and RAM ring has >= 4 KiB free.
 */
void sd_audio_stream_service(
    sd_audio_stream_t *stream,
    const sd_audio_pl_io_t *pl_io,
    uint32_t fifo_target);

/* Returns 1 if EOF has been reached and all buffered samples have been pushed to PL FIFO. */
int sd_audio_stream_is_finished(const sd_audio_stream_t *stream);

/* Close any open reader/file handle and reset stream state cleanly. */
void sd_audio_stream_close(sd_audio_stream_t *stream);

#ifndef BSYN_NO_FATFS
/* Open a raw 48,828 Hz 16-bit stereo PCM file on the mounted microSD card. */
int sd_audio_stream_open_sd(
    sd_audio_stream_t *stream,
    const char *pcm_path);
#endif

#endif
