#ifndef BEAT_SYNC_REGS_H
#define BEAT_SYNC_REGS_H

/* AXI4-Lite register byte offsets (little-endian 32-bit registers). */
#define BEAT_SYNC_CONTROL             0x00u
#define BEAT_SYNC_STATUS              0x04u
#define BEAT_SYNC_SONG_TIME_LO        0x08u
#define BEAT_SYNC_SONG_TIME_HI        0x0Cu
#define BEAT_SYNC_CHART_COUNT         0x10u
#define BEAT_SYNC_AUDIO_LEVEL         0x14u
#define BEAT_SYNC_SCORE               0x18u
#define BEAT_SYNC_COMBO_INFO          0x1Cu
#define BEAT_SYNC_AUDIO_FIFO_DATA     0x20u
#define BEAT_SYNC_AUDIO_FIFO_STATUS   0x24u

/* AUDIO_FIFO_STATUS read-only bitfields. */
#define BEAT_SYNC_AUDIO_COUNT_MASK    0x0000FFFFu
#define BEAT_SYNC_AUDIO_FULL          (1u << 16)
#define BEAT_SYNC_AUDIO_EMPTY         (1u << 17)
#define BEAT_SYNC_AUDIO_INIT_DONE     (1u << 18)
#define BEAT_SYNC_AUDIO_INIT_ERR      (1u << 19)
#define BEAT_SYNC_AUDIO_FIFO_DEPTH    1024u

/* CONTROL register write-pulse bits. */
#define BEAT_SYNC_CONTROL_START       (1u << 0)
#define BEAT_SYNC_CONTROL_PAUSE       (1u << 1)
#define BEAT_SYNC_CONTROL_STOP        (1u << 2)
#define BEAT_SYNC_CONTROL_LOAD_BEGIN  (1u << 3)
#define BEAT_SYNC_CONTROL_LOAD_COMMIT (1u << 4)

/* STATUS register read-only bits. */
#define BEAT_SYNC_STATUS_STATE_MASK   0x07u
#define BEAT_SYNC_STATUS_CHART_READY  (1u << 3)
#define BEAT_SYNC_STATUS_LOAD_BUSY    (1u << 4)
#define BEAT_SYNC_STATUS_LOAD_ERROR   (1u << 5)

/* Chart BRAM layout and default PS loader limits. */
#define BEAT_SYNC_CHART_RECORD_STRIDE 16u
#define BEAT_SYNC_DEFAULT_MAX_NOTES   4096u
#define BEAT_SYNC_DEFAULT_POLL_LIMIT  100000u

#endif
