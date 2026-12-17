#ifndef BEAT_SYNC_REGS_H
#define BEAT_SYNC_REGS_H

/* AXI4-Lite register byte offsets (little-endian 32-bit registers, 256-byte map). */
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
#define BEAT_SYNC_KBD_LANES           0x28u
#define BEAT_SYNC_HW_INPUTS           0x2Cu
#define BEAT_SYNC_MENU_CTRL           0x30u
#define BEAT_SYNC_MENU_TIME_INFO      0x34u

/* Packed ASCII menu metadata registers (4 bytes/word, little-endian). */
#define BEAT_SYNC_MENU_TITLE_BASE     0x40u /* 8 words = 32 bytes (0x40..0x5C) */
#define BEAT_SYNC_MENU_TITLE_WORDS    8u
#define BEAT_SYNC_MENU_ARTIST_BASE    0x60u /* 8 words = 32 bytes (0x60..0x7C) */
#define BEAT_SYNC_MENU_ARTIST_WORDS   8u
#define BEAT_SYNC_MENU_DIFF_BASE      0x80u /* 4 words = 16 bytes (0x80..0x8C) */
#define BEAT_SYNC_MENU_DIFF_WORDS     4u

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

/* PL game_fsm state codes (STATUS[2:0]). */
#define BEAT_SYNC_STATE_MENU          0u
#define BEAT_SYNC_STATE_READY         1u
#define BEAT_SYNC_STATE_PLAYING       2u
#define BEAT_SYNC_STATE_PAUSED        3u
#define BEAT_SYNC_STATE_RESULTS       4u

/* KBD_LANES (0x28) RW bitfields. */
#define BEAT_SYNC_KBD_LANES_MASK      0x0000000Fu
#define BEAT_SYNC_KBD_CONNECTED       (1u << 4)

/* HW_INPUTS (0x2C) R / W1C bitfields. */
#define BEAT_SYNC_HW_BTN_LEVEL_SHIFT  0u
#define BEAT_SYNC_HW_BTN_LEVEL_MASK   0x0000000Fu
#define BEAT_SYNC_HW_SW_LEVEL_SHIFT   4u
#define BEAT_SYNC_HW_SW_LEVEL_MASK    0x000000F0u
#define BEAT_SYNC_HW_BTN_LATCH_SHIFT  8u
#define BEAT_SYNC_HW_BTN_LATCH_MASK   0x00000F00u
#define BEAT_SYNC_HW_LANE_LEVEL_SHIFT 12u
#define BEAT_SYNC_HW_LANE_LEVEL_MASK  0x0000F000u

/* MENU_CTRL (0x30) RW bitfields. */
#define BEAT_SYNC_UI_MODE_GAMEPLAY    0u
#define BEAT_SYNC_UI_MODE_MENU        1u
#define BEAT_SYNC_UI_MODE_LOADING     2u
#define BEAT_SYNC_UI_MODE_ERROR       3u

#define BEAT_SYNC_MENU_MODE_SHIFT     0u
#define BEAT_SYNC_MENU_MODE_MASK      0x00000007u
#define BEAT_SYNC_MENU_SEL_SHIFT      4u
#define BEAT_SYNC_MENU_SEL_MASK       0x000000F0u
#define BEAT_SYNC_MENU_COUNT_SHIFT    8u
#define BEAT_SYNC_MENU_COUNT_MASK     0x0000FF00u
#define BEAT_SYNC_MENU_ERR_SHIFT      16u
#define BEAT_SYNC_MENU_ERR_MASK       0x000F0000u

/* MENU_CTRL error codes (bits [19:16]). */
#define BEAT_SYNC_UI_ERR_NONE         0u
#define BEAT_SYNC_UI_ERR_NO_SD        1u
#define BEAT_SYNC_UI_ERR_NO_MANIFEST  2u
#define BEAT_SYNC_UI_ERR_BAD_CHART    3u
#define BEAT_SYNC_UI_ERR_NO_AUDIO     4u
#define BEAT_SYNC_UI_ERR_SD_READ      5u
#define BEAT_SYNC_UI_ERR_UNDERRUN     6u

/* Chart BRAM layout and default PS loader limits. */
#define BEAT_SYNC_CHART_RECORD_STRIDE 16u
#define BEAT_SYNC_DEFAULT_MAX_NOTES   4096u
#define BEAT_SYNC_DEFAULT_POLL_LIMIT  100000u

#endif
