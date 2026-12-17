#include "hid_keyboard.h"

#include <string.h>

void hid_keyboard_init(hid_keyboard_state_t *st)
{
    if (st == NULL) {
        return;
    }
    memset(st, 0, sizeof(*st));
    st->lane_usage[0] = HID_KEY_D;
    st->lane_usage[1] = HID_KEY_F;
    st->lane_usage[2] = HID_KEY_J;
    st->lane_usage[3] = HID_KEY_K;
}

void hid_keyboard_set_mapping(
    hid_keyboard_state_t *st,
    uint8_t lane0_key,
    uint8_t lane1_key,
    uint8_t lane2_key,
    uint8_t lane3_key)
{
    if (st == NULL) {
        return;
    }
    st->lane_usage[0] = lane0_key;
    st->lane_usage[1] = lane1_key;
    st->lane_usage[2] = lane2_key;
    st->lane_usage[3] = lane3_key;
}

void hid_keyboard_connect(hid_keyboard_state_t *st)
{
    if (st == NULL) {
        return;
    }
    st->connected = 1u;
    st->lane_mask = 0u;
    st->prev_lane_mask = 0u;
    st->lane_pressed_edge = 0u;
    st->lane_released_edge = 0u;
    st->menu_level = 0u;
    st->menu_pressed_edge = 0u;
}

void hid_keyboard_disconnect(hid_keyboard_state_t *st)
{
    if (st == NULL) {
        return;
    }
    st->prev_lane_mask = st->lane_mask;
    st->lane_released_edge = st->lane_mask;
    st->lane_pressed_edge = 0u;
    st->lane_mask = 0u;
    st->menu_level = 0u;
    st->menu_pressed_edge = 0u;
    st->connected = 0u;
}

int hid_keyboard_process_report(
    hid_keyboard_state_t *st,
    const uint8_t *report,
    size_t report_len)
{
    uint8_t new_lanes = 0u;
    uint8_t new_menu = 0u;
    uint8_t prev_lanes;
    uint8_t prev_menu;
    size_t i;

    if (st == NULL || report == NULL || report_len < HID_BOOT_REPORT_LEN) {
        return -1;
    }

    st->connected = 1u;
    st->report_count++;

    /*
     * Per USB HID 1.11 §B.1, ErrorRollOver (0x01) in all key slots indicates
     * phantom rollover (>6 simultaneous keys). Preserve previous lane state
     * rather than falsely releasing held notes.
     */
    if (report[2] == HID_KEY_ROLLOVER_ERR) {
        st->rollover_errors++;
        st->lane_pressed_edge = 0u;
        st->lane_released_edge = 0u;
        return 0;
    }

    for (i = 2u; i < HID_BOOT_REPORT_LEN; ++i) {
        uint8_t code = report[i];
        size_t lane;

        if (code == HID_KEY_NONE) {
            continue;
        }

        for (lane = 0u; lane < HID_NUM_LANES; ++lane) {
            if (code == st->lane_usage[lane]) {
                new_lanes |= (uint8_t)(1u << lane);
            }
        }

        if (code == HID_KEY_ENTER || code == HID_KEY_SPACE) {
            new_menu |= HID_MENU_CONFIRM;
        } else if (code == HID_KEY_ESC) {
            new_menu |= HID_MENU_BACK;
        } else if (code == HID_KEY_LEFT || code == HID_KEY_UP) {
            new_menu |= HID_MENU_PREV;
        } else if (code == HID_KEY_RIGHT || code == HID_KEY_DOWN) {
            new_menu |= HID_MENU_NEXT;
        }
    }

    prev_lanes = st->lane_mask;
    prev_menu = st->menu_level;

    st->prev_lane_mask = prev_lanes;
    st->lane_mask = new_lanes;
    st->lane_pressed_edge = (uint8_t)(new_lanes & (uint8_t)(~prev_lanes));
    st->lane_released_edge = (uint8_t)((~new_lanes) & prev_lanes);

    st->menu_level = new_menu;
    st->menu_pressed_edge |= (uint8_t)(new_menu & (uint8_t)(~prev_menu));

    return (new_lanes != prev_lanes) ? 1 : 0;
}

uint8_t hid_keyboard_consume_menu_edges(hid_keyboard_state_t *st)
{
    uint8_t edges;
    if (st == NULL) {
        return 0u;
    }
    edges = st->menu_pressed_edge;
    st->menu_pressed_edge = 0u;
    return edges;
}
