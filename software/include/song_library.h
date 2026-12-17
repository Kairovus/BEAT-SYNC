#ifndef BEAT_SYNC_SONG_LIBRARY_H
#define BEAT_SYNC_SONG_LIBRARY_H

#include <stddef.h>
#include <stdint.h>

#define BEAT_SYNC_MAX_SONGS       32u
#define BEAT_SYNC_ID_MAX          24u
#define BEAT_SYNC_TITLE_MAX       32u
#define BEAT_SYNC_ARTIST_MAX      32u
#define BEAT_SYNC_DIFF_MAX        16u
#define BEAT_SYNC_PATH_MAX        96u

#define BEAT_SYNC_SD_ROOT_PREFIX   "0:/BEATSYNC/"
#define BEAT_SYNC_MANIFEST_PATH    "0:/BEATSYNC/library/manifest.csv"
#define BEAT_SYNC_HIGHSCORES_PATH  "0:/BEATSYNC/library/scores.csv"

typedef struct {
    char id[BEAT_SYNC_ID_MAX];
    char title[BEAT_SYNC_TITLE_MAX + 1u];
    char artist[BEAT_SYNC_ARTIST_MAX + 1u];
    char difficulty[BEAT_SYNC_DIFF_MAX + 1u];
    uint32_t duration_ms;
    char chart_path[BEAT_SYNC_PATH_MAX];
    char audio_path[BEAT_SYNC_PATH_MAX];
    uint32_t high_score;
    uint32_t best_combo;
} song_entry_t;

typedef struct {
    song_entry_t songs[BEAT_SYNC_MAX_SONGS];
    uint32_t count;
} song_library_t;

typedef enum {
    SONG_LIB_OK = 0,
    SONG_LIB_ERR_NULL_ARG = -1,
    SONG_LIB_ERR_IO = -2,
    SONG_LIB_ERR_EMPTY = -3,
    SONG_LIB_ERR_PARSE = -4
} song_lib_status_t;

/* Reset a song_library_t structure to empty. */
void song_library_init(song_library_t *lib);

/*
 * Parse a manifest CSV buffer (NUL-terminated or bounded by length) into `lib`.
 * Format (optional header line skipped automatically):
 *   id,title,artist,difficulty,duration_ms,chart_path,audio_path
 * Relative paths without a FatFs drive prefix ("0:/") are prefixed with "0:/BEATSYNC/".
 * Malformed rows are skipped; returns SONG_LIB_ERR_EMPTY if zero valid rows exist.
 */
song_lib_status_t song_library_parse_manifest(
    const char *csv_text,
    size_t csv_len,
    song_library_t *lib);

/*
 * Optional key=value metadata.txt parser to populate or override title, artist,
 * difficulty, and duration_ms for a single song entry.
 */
void song_library_apply_metadata_text(
    const char *meta_text,
    size_t meta_len,
    song_entry_t *entry);

/* Pack an ASCII string into little-endian 32-bit words (space-padded) for PL MENU_* regs. */
void song_library_pack_menu_text(
    const char *src,
    uint32_t *out_words,
    size_t word_count);

/* Encode duration_ms into 16-bit MM:SS BCD ([15:12]=M10, [11:8]=M1, [7:4]=S10, [3:0]=S1). */
uint32_t song_library_encode_time_bcd(uint32_t duration_ms);

/*
 * Parse a high scores CSV buffer ("id,high_score,best_combo") and apply matching
 * records to songs already loaded in `lib`. Unknown IDs and malformed rows are skipped.
 */
song_lib_status_t song_library_parse_highscores(
    const char *csv_text,
    size_t csv_len,
    song_library_t *lib);

/*
 * Format all songs in `lib` with non-zero high_score or best_combo into CSV text
 * ("id,high_score,best_combo\r\n..."). Returns byte length written (excluding NUL).
 */
size_t song_library_format_highscores(
    const song_library_t *lib,
    char *out_buf,
    size_t out_cap);

/*
 * Update a song's stored high_score / best_combo if the new run beats either record.
 * Returns 1 if high_score or best_combo improved, 0 otherwise.
 */
int song_library_update_highscore(
    song_entry_t *song,
    uint32_t score,
    uint32_t max_combo);

/*
 * Format the 32-character Menu Row 3 display string combining the song's artist on
 * the left with right-aligned "HI:<high_score>" on the right.
 */
void song_library_format_artist_with_hs(
    const song_entry_t *song,
    char *out_buf,
    size_t out_cap);

#ifndef BSYN_NO_FATFS
/* Load and parse manifest CSV directly from mounted FatFs drive ("0:"). */
song_lib_status_t song_library_load_from_sd(
    const char *manifest_path,
    song_library_t *lib);

/* Load per-song high scores CSV from mounted FatFs drive ("0:"). */
song_lib_status_t song_library_load_highscores_from_sd(
    const char *scores_path,
    song_library_t *lib);

/* Save per-song high scores CSV to mounted FatFs drive ("0:"). */
song_lib_status_t song_library_save_highscores_to_sd(
    const char *scores_path,
    const song_library_t *lib);
#endif

#endif
