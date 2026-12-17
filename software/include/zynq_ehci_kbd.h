#ifndef BEAT_SYNC_ZYNQ_EHCI_KBD_H
#define BEAT_SYNC_ZYNQ_EHCI_KBD_H

#include <stdint.h>

#include "hid_keyboard.h"

typedef enum {
    EHCI_KBD_STATE_UNINIT = 0,
    EHCI_KBD_STATE_DETACHED,
    EHCI_KBD_STATE_DEBOUNCE,
    EHCI_KBD_STATE_PORT_RESET,
    EHCI_KBD_STATE_POST_RESET,
    EHCI_KBD_STATE_ENUMERATE,
    EHCI_KBD_STATE_RUNNING
} ehci_kbd_state_t;

typedef struct {
    uintptr_t usb_base;
    ehci_kbd_state_t state;
    uint32_t state_deadline_ms;
    uint8_t dev_speed;         /* 0=FS, 1=LS, 2=HS (from PORTSC1.PSPD) */
    uint8_t ep0_max_pkt;
    uint8_t kbd_iface;
    uint8_t kbd_ep_num;
    uint8_t kbd_ep_max_pkt;
    uint8_t kbd_ep_interval;
    uint8_t kbd_data_toggle;
    uint8_t kbd_config_val;
    int intr_qtd_pending;
    uint32_t intr_submit_ms;
    uint32_t last_poll_latency_us;
    uint32_t max_poll_latency_us;
    uint32_t xact_errors;
    hid_keyboard_state_t hid;
} zynq_ehci_kbd_t;

/*
 * Initialize Zynq-7000 PS7 USB0 (ChipIdea EHCI Host + Microchip USB3320 ULPI PHY).
 * Pulses active-low PHY reset on MIO 46, switches USB0 to Host mode, enables ULPI
 * VBUS drive (requires JP2 shorted on Zybo Z7-10), and starts detached port monitoring.
 * Returns 0 on success, <0 on hardware init failure.
 */
int zynq_ehci_kbd_init(zynq_ehci_kbd_t *ctx, uintptr_t usb0_base);

/*
 * Non-blocking poll called from the main loop (safe to call alongside audio streaming).
 * Advances attach debounce, port reset, HID Boot Keyboard enumeration, and Interrupt IN
 * report polling, updating `ctx->hid` on every report or disconnect.
 * Returns 1 if `ctx->hid.lane_mask` or `ctx->hid.connected` changed, 0 otherwise.
 */
int zynq_ehci_kbd_poll(zynq_ehci_kbd_t *ctx, uint32_t now_ms);

/* Convenience getters. */
uint8_t zynq_ehci_kbd_get_lanes(const zynq_ehci_kbd_t *ctx);
int zynq_ehci_kbd_is_connected(const zynq_ehci_kbd_t *ctx);

#endif
