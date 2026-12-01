#ifndef BEAT_SYNC_BSYN_FORMAT_H
#define BEAT_SYNC_BSYN_FORMAT_H

#include <stdint.h>

#define BSYN_HEADER_BYTES 64u
#define BSYN_RECORD_BYTES 16u
#define BSYN_KEY_COUNT 4u
#define BSYN_FLAG_MANIA (1u << 0)
#define BSYN_FLAG_HAS_HOLDS (1u << 1)
#define BSYN_FLAG_SORTED (1u << 2)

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
    char audio_name[24];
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

#endif
