#ifndef BEAT_SYNC_BSYN_LOADER_H
#define BEAT_SYNC_BSYN_LOADER_H

#include <stddef.h>
#include <stdint.h>

#include "bsyn_format.h"

#ifndef BSYN_NO_FATFS
#include "ff.h"
#endif

typedef enum {
    BSYN_OK = 0,
    BSYN_ERR_NULL_ARG = -1,
    BSYN_ERR_TOO_SMALL = -2,
    BSYN_ERR_BAD_HEADER = -3,
    BSYN_ERR_LENGTH_MISMATCH = -4,
    BSYN_ERR_TOO_MANY_NOTES = -5,
    BSYN_ERR_CRC_MISMATCH = -6,
    BSYN_ERR_BAD_RECORD = -7,
    BSYN_ERR_UNSORTED = -8,
    BSYN_ERR_PL_REJECTED = -9,
    BSYN_ERR_PL_TIMEOUT = -10,
    BSYN_ERR_IO = -11
} bsyn_status_t;

typedef void (*bsyn_reg_write32_fn)(void *ctx, uint32_t reg_offset, uint32_t value);
typedef uint32_t (*bsyn_reg_read32_fn)(void *ctx, uint32_t reg_offset);
typedef void (*bsyn_bram_write32_fn)(void *ctx, uint32_t byte_offset, uint32_t value);

typedef struct {
    void *ctx;
    bsyn_reg_write32_fn write_reg32;
    bsyn_reg_read32_fn read_reg32;
    bsyn_bram_write32_fn write_bram32;
} bsyn_pl_io_t;

uint32_t bsyn_crc32(const uint8_t *data, size_t length);
int bsy_header_valid(const bsyn_header_t *header);

bsyn_status_t bsyn_validate_header(
    const bsyn_header_t *header,
    size_t file_size,
    uint32_t max_notes);

bsyn_status_t bsyn_validate_chart_buffer(
    const uint8_t *buffer,
    size_t length,
    uint32_t max_notes,
    bsyn_header_t *out_header);

bsyn_status_t bsyn_load_chart_to_pl(
    const uint8_t *buffer,
    size_t length,
    const bsyn_pl_io_t *io,
    uint32_t max_notes,
    uint32_t poll_limit,
    int start_after_load,
    bsyn_header_t *out_header);

#ifndef BSYN_NO_FATFS
FRESULT bsy_load_header(FIL *file, bsyn_header_t *header);
bsyn_status_t bsyn_read_file_all(
    FIL *file,
    uint8_t *buffer,
    size_t buffer_capacity,
    size_t *out_length);
#endif

#endif
