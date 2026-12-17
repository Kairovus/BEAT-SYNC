#ifndef BEAT_SYNC_HID_KEYBOARD_H
#define BEAT_SYNC_HID_KEYBOARD_H

#include <stddef.h>
#include <stdint.h>

/* Standard USB HID Usage IDs (Usage Page 0x07 — Keyboard/Keypad). */
#define HID_KEY_NONE         0x00u
#define HID_KEY_ROLLOVER_ERR 0x01u
#define HID_KEY_D            0x07u
#define HID_KEY_F            0x09u
#define HID_KEY_J            0x0Du
#define HID_KEY_K            0x0Eu
#define HID_KEY_ENTER        0x28u
#define HID_KEY_ESC          0x29u
#define HID_KEY_SPACE        0x2Cu
#define HID_KEY_RIGHT        0x4Fu
#define HID_KEY_LEFT         0x50u
#define HID_KEY_DOWN         0x51u
#define HID_KEY_UP           0x52u

/* Menu action bitmask extracted from USB HID keyboard reports. */
#define HID_MENU_CONFIRM     (1u << 0) /* Enter or Space */
#define HID_MENU_BACK        (1u << 1) /* Escape */
#define HID_MENU_PREV        (1u << 2) /* Left or Up */
#define HID_MENU_NEXT        (1u << 3) /* Right or Down */

#define HID_BOOT_REPORT_LEN  8u
#define HID_NUM_LANES        4u

typedef struct {
    uint8_t lane_usage[HID_NUM_LANES]; /* Configurable HID Usage IDs (default D, F, J, K) */
    uint8_t connected;
    uint8_t lane_mask;                 /* Live 4-bit lane state: bit0..3 = lanes 0..3 */
    uint8_t prev_lane_mask;
    uint8_t lane_pressed_edge;         /* Rising edge on last report */
    uint8_t lane_released_edge;        /* Falling edge on last report */
    uint8_t menu_level;                /* Live menu navigation key state */
    uint8_t menu_pressed_edge;         /* Rising edge menu key actions */
    uint32_t report_count;
    uint32_t rollover_errors;
} hid_keyboard_state_t;

/* Initialize state with default 4-lane mapping (D=0, F=1, J=2, K=3). */
void hid_keyboard_init(hid_keyboard_state_t *st);

/* Override the 4-lane HID Usage ID mapping. */
void hid_keyboard_set_mapping(
    hid_keyboard_state_t *st,
    uint8_t lane0_key,
    uint8_t lane1_key,
    uint8_t lane2_key,
    uint8_t lane3_key);

/* Mark keyboard connected (ready to receive HID Boot reports). */
void hid_keyboard_connect(hid_keyboard_state_t *st);

/* Mark keyboard disconnected and immediately release all lanes & menu keys. */
void hid_keyboard_disconnect(hid_keyboard_state_t *st);

/*
 * Parse a standard 8-byte USB HID Boot Protocol keyboard report:
 *   report[0] = modifier bitmask
 *   report[1] = reserved
 *   report[2..7] = up to 6 simultaneous active HID Usage IDs
 * Returns 1 if lane_mask changed, 0 otherwise (or -1 on invalid args).
 */
int hid_keyboard_process_report(
    hid_keyboard_state_t *st,
    const uint8_t *report,
    size_t report_len);

/* Read and clear accumulated rising-edge menu navigation actions. */
uint8_t hid_keyboard_consume_menu_edges(hid_keyboard_state_t *st);

#endif
