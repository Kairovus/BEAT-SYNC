#ifndef BEAT_SYNC_BSYN_LOADER_H
#define BEAT_SYNC_BSYN_LOADER_H

#include "bsyn_format.h"
#include "ff.h"

FRESULT bsy_load_header(FIL *file, bsyn_header_t *header);
int bsy_header_valid(const bsyn_header_t *header);

#endif
