#include "bsyn_loader.h"

#include <string.h>

FRESULT bsy_load_header(FIL *file, bsyn_header_t *header)
{
    UINT bytes_read = 0;

    if (f_lseek(file, 0) != FR_OK) {
        return FR_INVALID_OBJECT;
    }
    return f_read(file, header, sizeof(*header), &bytes_read) == FR_OK && bytes_read == sizeof(*header)
        ? FR_OK
        : FR_INT_ERR;
}

int bsy_header_valid(const bsyn_header_t *header)
{
    return memcmp(header->magic, "BSYN", 4) == 0 &&
           header->version == 1u &&
           header->header_bytes == BSYN_HEADER_BYTES &&
           header->record_bytes == BSYN_RECORD_BYTES &&
           header->key_count == BSYN_KEY_COUNT &&
           (header->flags & BSYN_FLAG_MANIA) != 0u;
}
