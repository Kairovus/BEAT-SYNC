#include "song_library.h"

#include <string.h>

#ifndef BSYN_NO_FATFS
#include "ff.h"
#endif

static char to_ascii_upper(char c)
{
    if (c >= 'a' && c <= 'z') {
        return (char)(c - ('a' - 'A'));
    }
    return c;
}

static int ascii_starts_with_ci(const char *s, const char *prefix)
{
    while (*prefix != '\0') {
        if (to_ascii_upper(*s) != to_ascii_upper(*prefix)) {
            return 0;
        }
        s++;
        prefix++;
    }
    return 1;
}

static void trim_span(const char **start, const char **end)
{
    while (*start < *end && (**start == ' ' || **start == '\t' || **start == '\r')) {
        (*start)++;
    }
    while (*end > *start && ((*end)[-1] == ' ' || (*end)[-1] == '\t' || (*end)[-1] == '\r')) {
        (*end)--;
    }
}

static void copy_trimmed(char *dst, size_t dst_cap, const char *start, const char *end)
{
    size_t len;
    if (dst_cap == 0u) {
        return;
    }
    trim_span(&start, &end);
    len = (size_t)(end - start);
    if (len >= dst_cap) {
        len = dst_cap - 1u;
    }
    if (len > 0u) {
        memcpy(dst, start, len);
    }
    dst[len] = '\0';
}

static void copy_sd_path(char *dst, size_t dst_cap, const char *start, const char *end)
{
    char raw[BEAT_SYNC_PATH_MAX];
    size_t prefix_len;
    size_t raw_len;

    copy_trimmed(raw, sizeof(raw), start, end);
    if (raw[0] == '\0') {
        dst[0] = '\0';
        return;
    }

    /* Already has FatFs drive prefix like "0:/..." */
    if (raw[0] >= '0' && raw[0] <= '9' && raw[1] == ':') {
        copy_trimmed(dst, dst_cap, raw, raw + strlen(raw));
        return;
    }

    /* Strip leading slash if present and prepend "0:/BEATSYNC/" */
    if (raw[0] == '/') {
        memmove(raw, raw + 1, strlen(raw));
    }
    prefix_len = strlen(BEAT_SYNC_SD_ROOT_PREFIX);
    raw_len = strlen(raw);
    if (prefix_len + raw_len >= dst_cap) {
        raw_len = (dst_cap > prefix_len + 1u) ? (dst_cap - prefix_len - 1u) : 0u;
    }
    memcpy(dst, BEAT_SYNC_SD_ROOT_PREFIX, prefix_len);
    if (raw_len > 0u) {
        memcpy(dst + prefix_len, raw, raw_len);
    }
    dst[prefix_len + raw_len] = '\0';
}

static int parse_u32_span(const char *start, const char *end, uint32_t *out_val)
{
    uint32_t acc = 0u;
    const char *p;

    trim_span(&start, &end);
    if (start >= end) {
        return 0;
    }
    for (p = start; p < end; ++p) {
        uint32_t digit;
        if (*p < '0' || *p > '9') {
            return 0;
        }
        digit = (uint32_t)(*p - '0');
        if (acc > (0xFFFFFFFFu - digit) / 10u) {
            return 0;
        }
        acc = (acc * 10u) + digit;
    }
    *out_val = acc;
    return 1;
}

void song_library_init(song_library_t *lib)
{
    if (lib == NULL) {
        return;
    }
    memset(lib, 0, sizeof(*lib));
}

song_lib_status_t song_library_parse_manifest(
    const char *csv_text,
    size_t csv_len,
    song_library_t *lib)
{
    size_t pos = 0u;
    int first_nonempty = 1;

    if (csv_text == NULL || lib == NULL) {
        return SONG_LIB_ERR_NULL_ARG;
    }

    song_library_init(lib);

    /* Skip optional UTF-8 BOM */
    if (csv_len >= 3u &&
        (uint8_t)csv_text[0] == 0xEFu &&
        (uint8_t)csv_text[1] == 0xBBu &&
        (uint8_t)csv_text[2] == 0xBFu) {
        pos = 3u;
    }

    while (pos < csv_len && lib->count < BEAT_SYNC_MAX_SONGS) {
        const char *line_start = csv_text + pos;
        const char *line_end = line_start;
        const char *trim_s;
        const char *trim_e;
        const char *fields_s[7];
        const char *fields_e[7];
        size_t field_idx = 0u;
        const char *p;
        song_entry_t entry;
        uint32_t dur_ms = 0u;

        while (pos < csv_len && csv_text[pos] != '\n') {
            pos++;
        }
        line_end = csv_text + pos;
        if (pos < csv_len && csv_text[pos] == '\n') {
            pos++;
        }

        trim_s = line_start;
        trim_e = line_end;
        trim_span(&trim_s, &trim_e);
        if (trim_s >= trim_e || *trim_s == '#') {
            continue;
        }

        /* Skip header row if present ("id,title,...") */
        if (first_nonempty) {
            first_nonempty = 0;
            if ((size_t)(trim_e - trim_s) >= 3u && ascii_starts_with_ci(trim_s, "id,")) {
                continue;
            }
        }

        /* Split up to 7 comma-separated columns */
        p = trim_s;
        fields_s[0] = p;
        while (p < trim_e && field_idx < 6u) {
            if (*p == ',') {
                fields_e[field_idx] = p;
                field_idx++;
                fields_s[field_idx] = p + 1;
            }
            p++;
        }
        fields_e[field_idx] = trim_e;
        if (field_idx < 6u) {
            continue;
        }

        memset(&entry, 0, sizeof(entry));
        copy_trimmed(entry.id, sizeof(entry.id), fields_s[0], fields_e[0]);
        copy_trimmed(entry.title, sizeof(entry.title), fields_s[1], fields_e[1]);
        copy_trimmed(entry.artist, sizeof(entry.artist), fields_s[2], fields_e[2]);
        copy_trimmed(entry.difficulty, sizeof(entry.difficulty), fields_s[3], fields_e[3]);
        if (!parse_u32_span(fields_s[4], fields_e[4], &dur_ms)) {
            continue;
        }
        entry.duration_ms = dur_ms;
        copy_sd_path(entry.chart_path, sizeof(entry.chart_path), fields_s[5], fields_e[5]);
        copy_sd_path(entry.audio_path, sizeof(entry.audio_path), fields_s[6], fields_e[6]);

        if (entry.id[0] == '\0' || entry.title[0] == '\0' || entry.chart_path[0] == '\0') {
            continue;
        }

        lib->songs[lib->count++] = entry;
    }

    return (lib->count > 0u) ? SONG_LIB_OK : SONG_LIB_ERR_EMPTY;
}

void song_library_apply_metadata_text(
    const char *meta_text,
    size_t meta_len,
    song_entry_t *entry)
{
    size_t pos = 0u;

    if (meta_text == NULL || entry == NULL) {
        return;
    }

    while (pos < meta_len) {
        const char *line_s = meta_text + pos;
        const char *line_e;
        const char *eq = NULL;
        const char *p;
        char key[24];
        uint32_t dur_ms;

        while (pos < meta_len && meta_text[pos] != '\n') {
            pos++;
        }
        line_e = meta_text + pos;
        if (pos < meta_len && meta_text[pos] == '\n') {
            pos++;
        }

        for (p = line_s; p < line_e; ++p) {
            if (*p == '=' || *p == ':') {
                eq = p;
                break;
            }
        }
        if (eq == NULL) {
            continue;
        }

        copy_trimmed(key, sizeof(key), line_s, eq);
        if (ascii_starts_with_ci(key, "title")) {
            copy_trimmed(entry->title, sizeof(entry->title), eq + 1, line_e);
        } else if (ascii_starts_with_ci(key, "artist")) {
            copy_trimmed(entry->artist, sizeof(entry->artist), eq + 1, line_e);
        } else if (ascii_starts_with_ci(key, "difficulty")) {
            copy_trimmed(entry->difficulty, sizeof(entry->difficulty), eq + 1, line_e);
        } else if (ascii_starts_with_ci(key, "duration_ms")) {
            if (parse_u32_span(eq + 1, line_e, &dur_ms)) {
                entry->duration_ms = dur_ms;
            }
        }
    }
}

void song_library_pack_menu_text(
    const char *src,
    uint32_t *out_words,
    size_t word_count)
{
    size_t total_chars = word_count * 4u;
    size_t src_len = (src != NULL) ? strlen(src) : 0u;
    size_t w;

    if (out_words == NULL) {
        return;
    }

    for (w = 0u; w < word_count; ++w) {
        uint32_t word = 0u;
        size_t b;
        for (b = 0u; b < 4u; ++b) {
            size_t idx = (w * 4u) + b;
            uint8_t ch = 0x20u; /* ASCII space padding */
            if (idx < src_len && idx < total_chars && src[idx] != '\0') {
                ch = (uint8_t)src[idx];
            }
            word |= ((uint32_t)ch) << (b * 8u);
        }
        out_words[w] = word;
    }
}

uint32_t song_library_encode_time_bcd(uint32_t duration_ms)
{
    uint32_t total_sec = (duration_ms + 500u) / 1000u;
    uint32_t mins = total_sec / 60u;
    uint32_t secs = total_sec % 60u;
    uint32_t m_tens;
    uint32_t m_ones;
    uint32_t s_tens;
    uint32_t s_ones;

    if (mins > 99u) {
        mins = 99u;
        secs = 59u;
    }
    m_tens = mins / 10u;
    m_ones = mins % 10u;
    s_tens = secs / 10u;
    s_ones = secs % 10u;

    return ((m_tens & 0xFu) << 12) |
           ((m_ones & 0xFu) << 8) |
           ((s_tens & 0xFu) << 4) |
           (s_ones & 0xFu);
}

static size_t format_u32_dec(char *dst, size_t cap, uint32_t val)
{
    char tmp[12];
    size_t n = 0u;
    size_t i;

    if (dst == NULL || cap == 0u) {
        return 0u;
    }
    if (val == 0u) {
        tmp[n++] = '0';
    } else {
        while (val > 0u && n < sizeof(tmp)) {
            tmp[n++] = (char)('0' + (val % 10u));
            val /= 10u;
        }
    }
    if (n >= cap) {
        n = cap - 1u;
    }
    for (i = 0u; i < n; ++i) {
        dst[i] = tmp[n - 1u - i];
    }
    dst[n] = '\0';
    return n;
}

static size_t append_str(char *dst, size_t cap, size_t pos, const char *s)
{
    if (dst == NULL || s == NULL || cap == 0u) {
        return pos;
    }
    while (*s != '\0' && pos + 1u < cap) {
        dst[pos++] = *s++;
    }
    dst[pos] = '\0';
    return pos;
}

song_lib_status_t song_library_parse_highscores(
    const char *csv_text,
    size_t csv_len,
    song_library_t *lib)
{
    size_t pos = 0u;
    int first_nonempty = 1;

    if (csv_text == NULL || lib == NULL) {
        return SONG_LIB_ERR_NULL_ARG;
    }

    if (csv_len >= 3u &&
        (uint8_t)csv_text[0] == 0xEFu &&
        (uint8_t)csv_text[1] == 0xBBu &&
        (uint8_t)csv_text[2] == 0xBFu) {
        pos = 3u;
    }

    while (pos < csv_len) {
        const char *line_start = csv_text + pos;
        const char *line_end;
        const char *trim_s;
        const char *trim_e;
        const char *fields_s[3];
        const char *fields_e[3];
        size_t field_idx = 0u;
        const char *p;
        char id_buf[BEAT_SYNC_ID_MAX];
        uint32_t hs = 0u;
        uint32_t bc = 0u;
        uint32_t i;

        while (pos < csv_len && csv_text[pos] != '\n') {
            pos++;
        }
        line_end = csv_text + pos;
        if (pos < csv_len && csv_text[pos] == '\n') {
            pos++;
        }

        trim_s = line_start;
        trim_e = line_end;
        trim_span(&trim_s, &trim_e);
        if (trim_s >= trim_e || *trim_s == '#') {
            continue;
        }

        if (first_nonempty) {
            first_nonempty = 0;
            if ((size_t)(trim_e - trim_s) >= 3u && ascii_starts_with_ci(trim_s, "id,")) {
                continue;
            }
        }

        p = trim_s;
        fields_s[0] = p;
        while (p < trim_e && field_idx < 2u) {
            if (*p == ',') {
                fields_e[field_idx] = p;
                field_idx++;
                fields_s[field_idx] = p + 1;
            }
            p++;
        }
        fields_e[field_idx] = trim_e;
        if (field_idx < 1u) {
            continue;
        }

        copy_trimmed(id_buf, sizeof(id_buf), fields_s[0], fields_e[0]);
        if (id_buf[0] == '\0' || !parse_u32_span(fields_s[1], fields_e[1], &hs)) {
            continue;
        }
        if (field_idx >= 2u) {
            if (!parse_u32_span(fields_s[2], fields_e[2], &bc)) {
                bc = 0u;
            }
        }

        for (i = 0u; i < lib->count; ++i) {
            if (strcmp(lib->songs[i].id, id_buf) == 0) {
                if (hs > lib->songs[i].high_score) {
                    lib->songs[i].high_score = hs;
                }
                if (bc > lib->songs[i].best_combo) {
                    lib->songs[i].best_combo = bc;
                }
                break;
            }
        }
    }

    return SONG_LIB_OK;
}

size_t song_library_format_highscores(
    const song_library_t *lib,
    char *out_buf,
    size_t out_cap)
{
    size_t pos = 0u;
    uint32_t i;

    if (lib == NULL || out_buf == NULL || out_cap == 0u) {
        return 0u;
    }

    out_buf[0] = '\0';
    pos = append_str(out_buf, out_cap, pos, "id,high_score,best_combo\r\n");

    for (i = 0u; i < lib->count; ++i) {
        char num_buf[16];
        const song_entry_t *s = &lib->songs[i];
        if (s->id[0] == '\0' || (s->high_score == 0u && s->best_combo == 0u)) {
            continue;
        }
        pos = append_str(out_buf, out_cap, pos, s->id);
        pos = append_str(out_buf, out_cap, pos, ",");
        (void)format_u32_dec(num_buf, sizeof(num_buf), s->high_score);
        pos = append_str(out_buf, out_cap, pos, num_buf);
        pos = append_str(out_buf, out_cap, pos, ",");
        (void)format_u32_dec(num_buf, sizeof(num_buf), s->best_combo);
        pos = append_str(out_buf, out_cap, pos, num_buf);
        pos = append_str(out_buf, out_cap, pos, "\r\n");
    }

    return pos;
}

int song_library_update_highscore(
    song_entry_t *song,
    uint32_t score,
    uint32_t max_combo)
{
    int improved = 0;

    if (song == NULL) {
        return 0;
    }
    if (score > song->high_score) {
        song->high_score = score;
        improved = 1;
    }
    if (max_combo > song->best_combo) {
        song->best_combo = max_combo;
        improved = 1;
    }
    return improved;
}

void song_library_format_artist_with_hs(
    const song_entry_t *song,
    char *out_buf,
    size_t out_cap)
{
    char hs_tag[16];
    char num_buf[12];
    size_t hs_len;
    size_t artist_len;
    size_t max_artist;
    size_t target_width = 31u; /* Leave 1-char right margin in 32-char MENU_ARTIST row */
    size_t i;

    if (out_buf == NULL || out_cap == 0u) {
        return;
    }
    if (song == NULL) {
        out_buf[0] = '\0';
        return;
    }

    if (out_cap - 1u < target_width) {
        target_width = out_cap - 1u;
    }

    hs_tag[0] = 'H';
    hs_tag[1] = 'I';
    hs_tag[2] = ':';
    hs_tag[3] = '\0';
    (void)format_u32_dec(num_buf, sizeof(num_buf), song->high_score);
    (void)append_str(hs_tag, sizeof(hs_tag), 3u, num_buf);
    hs_len = strlen(hs_tag);

    if (hs_len >= target_width) {
        copy_trimmed(out_buf, out_cap, hs_tag, hs_tag + hs_len);
        return;
    }

    max_artist = (target_width > hs_len + 2u) ? (target_width - hs_len - 2u) : 0u;
    artist_len = strlen(song->artist);
    if (artist_len > max_artist) {
        artist_len = max_artist;
    }

    for (i = 0u; i < target_width; ++i) {
        out_buf[i] = ' ';
    }
    if (artist_len > 0u) {
        memcpy(out_buf, song->artist, artist_len);
    }
    memcpy(out_buf + (target_width - hs_len), hs_tag, hs_len);
    out_buf[target_width] = '\0';
}

#ifndef BSYN_NO_FATFS
static char g_manifest_buf[8192] __attribute__((aligned(64)));
static FIL g_manifest_fil __attribute__((aligned(64)));

song_lib_status_t song_library_load_from_sd(
    const char *manifest_path,
    song_library_t *lib)
{
    UINT total_got = 0u;
    FSIZE_t fsize;
    size_t to_read;

    if (manifest_path == NULL || lib == NULL) {
        return SONG_LIB_ERR_NULL_ARG;
    }

    if (f_open(&g_manifest_fil, manifest_path, FA_READ) != FR_OK) {
        return SONG_LIB_ERR_IO;
    }

    fsize = f_size(&g_manifest_fil);
    to_read = (fsize > (FSIZE_t)(sizeof(g_manifest_buf) - 1u))
                  ? (sizeof(g_manifest_buf) - 1u)
                  : (size_t)fsize;

    /* Read in 256-byte chunks so FatFs uses single-sector CMD17 transfers cleanly. */
    while (total_got < (UINT)to_read) {
        UINT chunk = (UINT)to_read - total_got;
        UINT got = 0u;
        if (chunk > 256u) {
            chunk = 256u;
        }
        if (f_read(&g_manifest_fil, g_manifest_buf + total_got, chunk, &got) != FR_OK) {
            f_close(&g_manifest_fil);
            return SONG_LIB_ERR_IO;
        }
        if (got == 0u) {
            break;
        }
        total_got += got;
    }
    f_close(&g_manifest_fil);
    g_manifest_buf[total_got] = '\0';

    return song_library_parse_manifest(g_manifest_buf, (size_t)total_got, lib);
}

song_lib_status_t song_library_load_highscores_from_sd(
    const char *scores_path,
    song_library_t *lib)
{
    UINT total_got = 0u;
    FSIZE_t fsize;
    size_t to_read;

    if (scores_path == NULL || lib == NULL) {
        return SONG_LIB_ERR_NULL_ARG;
    }

    if (f_open(&g_manifest_fil, scores_path, FA_READ) != FR_OK) {
        return SONG_LIB_ERR_IO;
    }

    fsize = f_size(&g_manifest_fil);
    to_read = (fsize > (FSIZE_t)(sizeof(g_manifest_buf) - 1u))
                  ? (sizeof(g_manifest_buf) - 1u)
                  : (size_t)fsize;

    while (total_got < (UINT)to_read) {
        UINT chunk = (UINT)to_read - total_got;
        UINT got = 0u;
        if (chunk > 256u) {
            chunk = 256u;
        }
        if (f_read(&g_manifest_fil, g_manifest_buf + total_got, chunk, &got) != FR_OK) {
            f_close(&g_manifest_fil);
            return SONG_LIB_ERR_IO;
        }
        if (got == 0u) {
            break;
        }
        total_got += got;
    }
    f_close(&g_manifest_fil);
    g_manifest_buf[total_got] = '\0';

    return song_library_parse_highscores(g_manifest_buf, (size_t)total_got, lib);
}

song_lib_status_t song_library_save_highscores_to_sd(
    const char *scores_path,
    const song_library_t *lib)
{
    size_t total_len;
    size_t total_written = 0u;

    if (scores_path == NULL || lib == NULL) {
        return SONG_LIB_ERR_NULL_ARG;
    }

    total_len = song_library_format_highscores(lib, g_manifest_buf, sizeof(g_manifest_buf));
    if (f_open(&g_manifest_fil, scores_path, FA_CREATE_ALWAYS | FA_WRITE) != FR_OK) {
        return SONG_LIB_ERR_IO;
    }

    while (total_written < total_len) {
        UINT chunk = (UINT)(total_len - total_written);
        UINT bw = 0u;
        if (chunk > 256u) {
            chunk = 256u;
        }
        if (f_write(&g_manifest_fil, g_manifest_buf + total_written, chunk, &bw) != FR_OK || bw != chunk) {
            f_close(&g_manifest_fil);
            return SONG_LIB_ERR_IO;
        }
        total_written += (size_t)bw;
    }

    (void)f_sync(&g_manifest_fil);
    f_close(&g_manifest_fil);
    return SONG_LIB_OK;
}
#endif
