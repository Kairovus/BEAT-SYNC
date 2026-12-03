#ifndef BEAT_SYNC_BSYN_FORMAT_H
#define BEAT_SYNC_BSYN_FORMAT_H

#include <stdint.h>

#define BSYN_VERSION_1        1u
#define BSYN_HEADER_BYTES     64u
#define BSYN_RECORD_BYTES     16u
#define BSYN_KEY_COUNT        4u
#define BSYN_AUDIO_NAME_BYTES 24u

#define BSYN_FLAG_MANIA       (1u << 0)
#define BSYN_FLAG_HAS_HOLDS   (1u << 1)
#define BSYN_FLAG_SORTED      (1u << 2)

#define BSYN_NOTE_KIND_TAP    0u
#define BSYN_NOTE_KIND_HOLD   1u

typedef struct __attribute__((packed)) {
    char magic[4];
    uint16_t version;
    uint16_t header_bytes;
    uint32_t flags;
    uint8_t key_count;
    uint8_t record_bytes;
    uint16_t reserved0;
    uint32_t note_count;
    uint32_t duration_ms;
    int32_t lead_in_us;
    uint32_t audio_rate_hz;
    char audio_name[BSYN_AUDIO_NAME_BYTES];
    uint32_t chart_crc32;
    uint32_t reserved1;
} bsyn_header_t;

typedef struct __attribute__((packed)) {
    uint32_t start_ms;
    uint32_t end_ms;
    uint8_t lane;
    uint8_t kind;
    uint16_t flags;
    uint32_t note_id;
} bsyn_note_t;

#if defined(__STDC_VERSION__) && __STDC_VERSION__ >= 201112L
_Static_assert(sizeof(bsyn_header_t) == BSYN_HEADER_BYTES, "bsyn_header_t must be 64 bytes");
_Static_assert(sizeof(bsyn_note_t) == BSYN_RECORD_BYTES, "bsyn_note_t must be 16 bytes");
#else
typedef char bsyn_header_size_check[(sizeof(bsyn_header_t) == BSYN_HEADER_BYTES) ? 1 : -1];
typedef char bsyn_note_size_check[(sizeof(bsyn_note_t) == BSYN_RECORD_BYTES) ? 1 : -1];
#endif

#endif
