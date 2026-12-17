#include "zynq_ehci_kbd.h"

#include <string.h>

#if defined(__arm__) && !defined(BEAT_SYNC_HOST_TEST)

#include "sleep.h"
#include "xgpiops.h"
#include "xil_cache.h"
#include "xil_io.h"
#include "xil_printf.h"
#include "xparameters.h"

/* Zynq-7000 ChipIdea EHCI operational register offsets (UG585 Ch. 15). */
#define EHCI_USBCMD         0x140u
#define EHCI_USBSTS         0x144u
#define EHCI_USBINTR        0x148u
#define EHCI_FRINDEX        0x14Cu
#define EHCI_PERIODICBASE   0x154u
#define EHCI_ASYNCLISTADDR  0x158u
#define EHCI_TTCTRL         0x15Cu
#define EHCI_BURSTSIZE      0x160u
#define EHCI_ULPIVIEW       0x170u
#define EHCI_PORTSC1        0x184u
#define EHCI_USBMODE        0x1A8u

/* USBCMD bits */
#define CMD_RS              (1u << 0)
#define CMD_RST             (1u << 1)
#define CMD_FS_256          (2u << 2) /* 256-entry periodic frame list */
#define CMD_PSE             (1u << 4)
#define CMD_ASE             (1u << 5)
#define CMD_IAAD            (1u << 6) /* Interrupt on Async Advance Doorbell */
#define CMD_ITC_1MF         (1u << 16)

/* USBSTS bits */
#define STS_HSE             (1u << 4)  /* Host System Error */
#define STS_AAI             (1u << 5)  /* Interrupt on Async Advance */
#define STS_HCH             (1u << 12)
#define STS_PS              (1u << 14)
#define STS_AS              (1u << 15)

/* PORTSC1 bits */
#define PORTSC_CCS          (1u << 0)
#define PORTSC_CSC          (1u << 1)
#define PORTSC_PE           (1u << 2)
#define PORTSC_PEC          (1u << 3)
#define PORTSC_OCC          (1u << 5)
#define PORTSC_PR           (1u << 8)
#define PORTSC_PP           (1u << 12)
#define PORTSC_W1C_MASK     (PORTSC_CSC | PORTSC_PEC | PORTSC_OCC)
#define PORTSC_PSPD_SHIFT   26u
#define PORTSC_PSPD_MASK    0x3u

/* ULPIVIEW bits & Microchip USB3320 registers */
#define ULPI_RUN            (1u << 30)
#define ULPI_RW_WRITE       (1u << 29)
#define ULPI_REG_OTG_CTRL   0x0Au
#define ULPI_OTG_HOST_VBUS  0x66u /* DRVVBUSEXT | DRVVBUS | DM_PULLDOWN | DP_PULLDOWN */

/* USBMODE */
#define USBMODE_CM_HOST     0x03u

/* EHCI descriptor constants */
#define EHCI_LINK_TERMINATE 0x00000001u
#define EHCI_LINK_TYPE_QH   0x00000002u

#define QTD_STS_ACTIVE      0x80u
#define QTD_STS_HALTED      0x40u
#define QTD_STS_ERR_MASK    0x78u /* Halted | DataBufErr | Babble | XactErr */
#define QTD_PID_OUT         (0u << 8)
#define QTD_PID_IN          (1u << 8)
#define QTD_PID_SETUP       (2u << 8)
#define QTD_CERR_3          (3u << 10)
#define QTD_IOC             (1u << 15)
#define QTD_DT_SHIFT        31u
#define QTD_LEN_SHIFT       16u

/* Zybo Z7-10 USB3320 active-low reset pin */
#define ZYBO_USB_RESET_MIO  46u

typedef struct __attribute__((aligned(32))) {
    volatile uint32_t next_qtd;
    volatile uint32_t alt_next_qtd;
    volatile uint32_t token;
    volatile uint32_t buf[5];
} ehci_qtd_t;

typedef struct __attribute__((aligned(64))) {
    volatile uint32_t horiz_link;
    volatile uint32_t ep_char;
    volatile uint32_t ep_cap;
    volatile uint32_t cur_qtd;
    volatile uint32_t next_qtd;
    volatile uint32_t alt_next_qtd;
    volatile uint32_t token;
    volatile uint32_t buf[5];
    uint32_t pad[4];
} ehci_qh_t;

typedef struct __attribute__((packed)) {
    uint8_t bmRequestType;
    uint8_t bRequest;
    uint16_t wValue;
    uint16_t wIndex;
    uint16_t wLength;
} usb_setup_pkt_t;

/* Cache-line aligned DMA structures for EHCI controller. */
static uint32_t g_periodic_list[256] __attribute__((aligned(4096)));
static ehci_qh_t g_async_head_qh __attribute__((aligned(64)));
static ehci_qh_t g_ctrl_qh __attribute__((aligned(64)));
static ehci_qh_t g_intr_qh __attribute__((aligned(64)));
static ehci_qtd_t g_qtd_setup __attribute__((aligned(32)));
static ehci_qtd_t g_qtd_data __attribute__((aligned(32)));
static ehci_qtd_t g_qtd_status __attribute__((aligned(32)));
static ehci_qtd_t g_qtd_intr __attribute__((aligned(32)));
static usb_setup_pkt_t g_setup_buf __attribute__((aligned(32)));
static uint8_t g_ctrl_data_buf[256] __attribute__((aligned(32)));
static uint8_t g_intr_report_buf[64] __attribute__((aligned(32)));

static uint32_t reg_rd(uintptr_t base, uint32_t off)
{
    return Xil_In32(base + off);
}

static void reg_wr(uintptr_t base, uint32_t off, uint32_t val)
{
    Xil_Out32(base + off, val);
}

static void cache_flush_obj(const void *ptr, size_t len)
{
    size_t aligned_len = (len + 31u) & ~((size_t)31u);
    Xil_DCacheFlushRange((INTPTR)ptr, aligned_len);
}

static void cache_inval_obj(void *ptr, size_t len)
{
    size_t aligned_len = (len + 31u) & ~((size_t)31u);
    Xil_DCacheInvalidateRange((INTPTR)ptr, aligned_len);
}

static void ulpi_write(uintptr_t base, uint8_t reg_addr, uint8_t val)
{
    uint32_t cmd = ULPI_RUN | ULPI_RW_WRITE | ((uint32_t)reg_addr << 16) | (uint32_t)val;
    uint32_t timeout = 100000u;

    reg_wr(base, EHCI_ULPIVIEW, cmd);
    while ((reg_rd(base, EHCI_ULPIVIEW) & ULPI_RUN) != 0u && timeout > 0u) {
        timeout--;
    }
}

static void reset_usb3320_phy_mio46(void)
{
    XGpioPs gpio;
    XGpioPs_Config *cfg;

#if defined(XPAR_XGPIOPS_0_BASEADDR)
    cfg = XGpioPs_LookupConfig(XPAR_XGPIOPS_0_BASEADDR);
#elif defined(XPAR_XGPIOPS_0_DEVICE_ID)
    cfg = XGpioPs_LookupConfig(XPAR_XGPIOPS_0_DEVICE_ID);
#else
    cfg = NULL;
#endif
    if (cfg == NULL) {
        return;
    }
    if (XGpioPs_CfgInitialize(&gpio, cfg, cfg->BaseAddr) != XST_SUCCESS) {
        return;
    }

    XGpioPs_SetDirectionPin(&gpio, ZYBO_USB_RESET_MIO, 1u);
    XGpioPs_SetOutputEnablePin(&gpio, ZYBO_USB_RESET_MIO, 1u);
    XGpioPs_WritePin(&gpio, ZYBO_USB_RESET_MIO, 0u);
    usleep(5000);
    XGpioPs_WritePin(&gpio, ZYBO_USB_RESET_MIO, 1u);
    usleep(10000);
}

static void qtd_fill(
    ehci_qtd_t *qtd,
    uint32_t next_link,
    uint32_t pid,
    uint32_t dt,
    void *buf_ptr,
    uint32_t length)
{
    uintptr_t addr = (uintptr_t)buf_ptr;

    memset(qtd, 0, sizeof(*qtd));
    qtd->next_qtd = next_link;
    qtd->alt_next_qtd = EHCI_LINK_TERMINATE;
    qtd->token = (dt << QTD_DT_SHIFT) |
                 ((length & 0x7FFFu) << QTD_LEN_SHIFT) |
                 QTD_IOC |
                 QTD_CERR_3 |
                 pid |
                 QTD_STS_ACTIVE;
    if (length > 0u && buf_ptr != NULL) {
        qtd->buf[0] = (uint32_t)addr;
        qtd->buf[1] = (uint32_t)((addr + 4096u) & ~((uintptr_t)0xFFFu));
    }
    cache_flush_obj(qtd, sizeof(*qtd));
}

static void stop_periodic_schedule(zynq_ehci_kbd_t *ctx)
{
    uint32_t cmd = reg_rd(ctx->usb_base, EHCI_USBCMD);
    uint32_t timeout = 50000u;
    size_t i;

    cmd &= ~CMD_PSE;
    reg_wr(ctx->usb_base, EHCI_USBCMD, cmd);
    while ((reg_rd(ctx->usb_base, EHCI_USBSTS) & STS_PS) != 0u && timeout > 0u) {
        timeout--;
    }

    for (i = 0u; i < 256u; ++i) {
        g_periodic_list[i] = EHCI_LINK_TERMINATE;
    }
    cache_flush_obj(g_periodic_list, sizeof(g_periodic_list));
    ctx->intr_qtd_pending = 0;
}

/* Blocking bounded control transfer (used only during brief initial keyboard enumeration). */
static int ehci_control_transfer(
    zynq_ehci_kbd_t *ctx,
    uint8_t dev_addr,
    const usb_setup_pkt_t *setup,
    void *data_buf,
    uint16_t data_len,
    int dir_in)
{
    uint32_t ep_char;
    uint32_t eps = (uint32_t)(ctx->dev_speed & 0x3u);
    uint32_t ctrl_flag = (eps != 2u) ? (1u << 27) : 0u; /* C=1 for LS/FS control EP */
    uint32_t status_pid = dir_in ? QTD_PID_OUT : QTD_PID_IN;
    uint32_t timeout_us = 100000u;
    uint32_t tok;

    memcpy(&g_setup_buf, setup, sizeof(g_setup_buf));
    cache_flush_obj(&g_setup_buf, sizeof(g_setup_buf));
    if (data_len > 0u && data_buf != NULL) {
        if (!dir_in) {
            memcpy(g_ctrl_data_buf, data_buf, data_len);
        } else {
            memset(g_ctrl_data_buf, 0, data_len);
        }
        cache_flush_obj(g_ctrl_data_buf, data_len);
    }

    /* Build qTD chain: SETUP -> [DATA] -> STATUS */
    qtd_fill(&g_qtd_status, EHCI_LINK_TERMINATE, status_pid, 1u, NULL, 0u);
    if (data_len > 0u) {
        qtd_fill(&g_qtd_data, (uint32_t)(uintptr_t)&g_qtd_status,
                 dir_in ? QTD_PID_IN : QTD_PID_OUT, 1u, g_ctrl_data_buf, data_len);
        qtd_fill(&g_qtd_setup, (uint32_t)(uintptr_t)&g_qtd_data,
                 QTD_PID_SETUP, 0u, &g_setup_buf, 8u);
    } else {
        qtd_fill(&g_qtd_setup, (uint32_t)(uintptr_t)&g_qtd_status,
                 QTD_PID_SETUP, 0u, &g_setup_buf, 8u);
    }

    /* Configure control QH */
    memset(&g_ctrl_qh, 0, sizeof(g_ctrl_qh));
    ep_char = ((uint32_t)dev_addr & 0x7Fu) |
              (eps << 12) |
              (1u << 14) | /* DTC=1 */
              (((uint32_t)ctx->ep0_max_pkt & 0x7FFu) << 16) |
              ctrl_flag;
    g_ctrl_qh.horiz_link = ((uint32_t)(uintptr_t)&g_async_head_qh) | EHCI_LINK_TYPE_QH;
    g_ctrl_qh.ep_char = ep_char;
    g_ctrl_qh.ep_cap = (1u << 30); /* Mult=1, Root Port Hub=0, Port=0 */
    g_ctrl_qh.next_qtd = (uint32_t)(uintptr_t)&g_qtd_setup;
    g_ctrl_qh.alt_next_qtd = EHCI_LINK_TERMINATE;
    cache_flush_obj(&g_ctrl_qh, sizeof(g_ctrl_qh));

    /* Link control QH into Async Schedule */
    g_async_head_qh.horiz_link = ((uint32_t)(uintptr_t)&g_ctrl_qh) | EHCI_LINK_TYPE_QH;
    cache_flush_obj(&g_async_head_qh, sizeof(g_async_head_qh));

    /* Wait for STATUS qTD to complete or error/timeout */
    while (timeout_us > 0u) {
        cache_inval_obj(&g_qtd_setup, sizeof(g_qtd_setup));
        cache_inval_obj(&g_qtd_status, sizeof(g_qtd_status));
        if ((g_qtd_setup.token & QTD_STS_ERR_MASK) != 0u) {
            break;
        }
        if (data_len > 0u) {
            cache_inval_obj(&g_qtd_data, sizeof(g_qtd_data));
            if ((g_qtd_data.token & QTD_STS_ERR_MASK) != 0u) {
                break;
            }
        }
        tok = g_qtd_status.token;
        if ((tok & QTD_STS_ACTIVE) == 0u) {
            break;
        }
        if ((reg_rd(ctx->usb_base, EHCI_PORTSC1) & PORTSC_CCS) == 0u) {
            break;
        }
        usleep(50);
        timeout_us = (timeout_us > 50u) ? (timeout_us - 50u) : 0u;
    }

    /* Unlink control QH from Async Schedule and wait for Async Advance Doorbell. */
    g_async_head_qh.horiz_link = ((uint32_t)(uintptr_t)&g_async_head_qh) | EHCI_LINK_TYPE_QH;
    cache_flush_obj(&g_async_head_qh, sizeof(g_async_head_qh));
    reg_wr(ctx->usb_base, EHCI_USBSTS, STS_AAI);
    reg_wr(ctx->usb_base, EHCI_USBCMD, reg_rd(ctx->usb_base, EHCI_USBCMD) | CMD_IAAD);
    {
        uint32_t iaad_us = 5000u;
        while ((reg_rd(ctx->usb_base, EHCI_USBSTS) & STS_AAI) == 0u && iaad_us > 0u) {
            usleep(50);
            iaad_us = (iaad_us > 50u) ? (iaad_us - 50u) : 0u;
        }
        reg_wr(ctx->usb_base, EHCI_USBSTS, STS_AAI);
    }

    cache_inval_obj(&g_qtd_status, sizeof(g_qtd_status));
    if (timeout_us == 0u ||
        (g_qtd_status.token & (QTD_STS_ACTIVE | QTD_STS_ERR_MASK)) != 0u) {
        ctx->xact_errors++;
        return -1;
    }

    if (dir_in && data_len > 0u && data_buf != NULL) {
        cache_inval_obj(g_ctrl_data_buf, data_len);
        memcpy(data_buf, g_ctrl_data_buf, data_len);
    }
    return 0;
}

static int parse_config_for_hid_keyboard(
    zynq_ehci_kbd_t *ctx,
    const uint8_t *cfg,
    uint16_t cfg_len)
{
    uint16_t off = 0u;
    int in_kbd_iface = 0;
    int in_generic_hid = 0;
    int found_fallback = 0;
    uint8_t cur_iface = 0u;
    uint8_t fb_iface = 0u;
    uint8_t fb_ep_num = 0u;
    uint8_t fb_ep_max_pkt = 8u;
    uint8_t fb_ep_interval = 8u;

    if (cfg_len < 9u || cfg[1] != 0x02u) {
        return -1;
    }
    ctx->kbd_config_val = cfg[5];

    while (off + 2u <= cfg_len) {
        uint8_t dlen = cfg[off];
        uint8_t dtype = cfg[off + 1u];

        if (dlen < 2u || (uint16_t)(off + dlen) > cfg_len) {
            break;
        }

        if (dtype == 0x04u && dlen >= 9u) {
            /* Interface descriptor: HID (0x03), Boot (0x01) or Generic, Keyboard (0x01) */
            uint8_t cls = cfg[off + 5u];
            uint8_t proto = cfg[off + 7u];
            cur_iface = cfg[off + 2u];
            in_kbd_iface = (cls == 0x03u && proto == 0x01u) ? 1 : 0;
            in_generic_hid = (cls == 0x03u && proto == 0x00u) ? 1 : 0;
        } else if (dtype == 0x05u && dlen >= 7u && (in_kbd_iface || in_generic_hid)) {
            /* Endpoint descriptor: Interrupt (bmAttributes[1:0] == 3) + IN (bit 7 == 1) */
            uint8_t ep_addr = cfg[off + 2u];
            uint8_t bm_attr = cfg[off + 3u];
            uint16_t max_pkt = (uint16_t)cfg[off + 4u] | ((uint16_t)cfg[off + 5u] << 8);
            uint8_t interval = cfg[off + 6u];

            if ((ep_addr & 0x80u) != 0u && (bm_attr & 0x03u) == 0x03u) {
                if (in_kbd_iface) {
                    ctx->kbd_iface = cur_iface;
                    ctx->kbd_ep_num = (uint8_t)(ep_addr & 0x0Fu);
                    ctx->kbd_ep_max_pkt = (max_pkt >= 8u && max_pkt <= 64u) ? (uint8_t)max_pkt : 8u;
                    ctx->kbd_ep_interval = (interval > 0u) ? interval : 8u;
                    return 0;
                }
                if (!found_fallback && max_pkt == 8u) {
                    fb_iface = cur_iface;
                    fb_ep_num = (uint8_t)(ep_addr & 0x0Fu);
                    fb_ep_max_pkt = 8u;
                    fb_ep_interval = (interval > 0u) ? interval : 8u;
                    found_fallback = 1;
                }
            }
        }
        off = (uint16_t)(off + dlen);
    }
    if (found_fallback) {
        ctx->kbd_iface = fb_iface;
        ctx->kbd_ep_num = fb_ep_num;
        ctx->kbd_ep_max_pkt = fb_ep_max_pkt;
        ctx->kbd_ep_interval = fb_ep_interval;
        return 0;
    }
    return -1;
}

static void pause_periodic_schedule(zynq_ehci_kbd_t *ctx)
{
    uint32_t cmd = reg_rd(ctx->usb_base, EHCI_USBCMD);
    uint32_t timeout = 50000u;

    if ((cmd & CMD_PSE) != 0u) {
        cmd &= ~CMD_PSE;
        reg_wr(ctx->usb_base, EHCI_USBCMD, cmd);
    }
    while ((reg_rd(ctx->usb_base, EHCI_USBSTS) & STS_PS) != 0u && timeout > 0u) {
        timeout--;
    }
}

static void resume_periodic_schedule(zynq_ehci_kbd_t *ctx)
{
    uint32_t cmd = reg_rd(ctx->usb_base, EHCI_USBCMD);
    if ((cmd & CMD_PSE) == 0u) {
        reg_wr(ctx->usb_base, EHCI_USBCMD, cmd | CMD_PSE);
    }
}

static void submit_intr_in_report(zynq_ehci_kbd_t *ctx, uint32_t now_ms)
{
    size_t i;

    /*
     * Pause Periodic Schedule before rewriting g_intr_qh overlay so EHCI DMA
     * cannot race with CPU cache-line flushes or leave stale split-state bits
     * in buf[1..2] (which otherwise stalls the QH permanently).
     */
    pause_periodic_schedule(ctx);

    memset(g_intr_report_buf, 0, sizeof(g_intr_report_buf));
    cache_flush_obj(g_intr_report_buf, sizeof(g_intr_report_buf));

    qtd_fill(&g_qtd_intr, EHCI_LINK_TERMINATE, QTD_PID_IN,
             (uint32_t)ctx->kbd_data_toggle, g_intr_report_buf, ctx->kbd_ep_max_pkt);

    cache_inval_obj(&g_intr_qh, sizeof(g_intr_qh));
    g_intr_qh.cur_qtd = 0u;
    g_intr_qh.next_qtd = (uint32_t)(uintptr_t)&g_qtd_intr;
    g_intr_qh.alt_next_qtd = EHCI_LINK_TERMINATE;
    g_intr_qh.token = 0u;
    for (i = 0u; i < 5u; ++i) {
        g_intr_qh.buf[i] = 0u;
    }
    cache_flush_obj(&g_intr_qh, sizeof(g_intr_qh));

    ctx->intr_qtd_pending = 1;
    ctx->intr_submit_ms = now_ms;

    resume_periodic_schedule(ctx);
}

static int start_keyboard_interrupt_pipe(zynq_ehci_kbd_t *ctx, uint32_t now_ms)
{
    uint32_t eps = (uint32_t)(ctx->dev_speed & 0x3u);
    uint32_t step;
    uint32_t i;
    uint32_t cmd;

    stop_periodic_schedule(ctx);

    memset(&g_intr_qh, 0, sizeof(g_intr_qh));
    g_intr_qh.horiz_link = EHCI_LINK_TERMINATE;
    g_intr_qh.ep_char = (1u) | /* Device address 1 */
                        ((uint32_t)(ctx->kbd_ep_num & 0xFu) << 8) |
                        (eps << 12) |
                        (1u << 14) | /* DTC=1 */
                        (((uint32_t)ctx->kbd_ep_max_pkt & 0x7FFu) << 16);
    /*
     * S-Mask=0x01 schedules Start-Split on microframe 0; C-Mask=0x1C schedules
     * Complete-Splits on microframes 2..4 for FS/LS devices via integrated root TT.
     */
    g_intr_qh.ep_cap = 0x01u | ((eps != 2u) ? (0x1Cu << 8) : 0u) | (1u << 30);
    g_intr_qh.next_qtd = EHCI_LINK_TERMINATE;
    g_intr_qh.alt_next_qtd = EHCI_LINK_TERMINATE;
    cache_flush_obj(&g_intr_qh, sizeof(g_intr_qh));

    /* Map polling interval (clamped to 4 or 8 ms for low latency and clean LS/FS bus stability). */
    step = (ctx->kbd_ep_interval <= 4u) ? 4u : 8u;

    for (i = 0u; i < 256u; i += step) {
        g_periodic_list[i] = ((uint32_t)(uintptr_t)&g_intr_qh) | EHCI_LINK_TYPE_QH;
    }
    cache_flush_obj(g_periodic_list, sizeof(g_periodic_list));

    ctx->kbd_data_toggle = 0u;
    submit_intr_in_report(ctx, now_ms);
    (void)cmd;
    return 0;
}

static int enumerate_hid_keyboard(zynq_ehci_kbd_t *ctx, uint32_t now_ms)
{
    usb_setup_pkt_t setup;
    uint8_t desc[256];
    uint16_t total_len;

    ctx->ep0_max_pkt = (ctx->dev_speed == 1u) ? 8u : 64u;

    /* 1. GET_DESCRIPTOR (Device, first 8 bytes) to learn bMaxPacketSize0 */
    setup.bmRequestType = 0x80u;
    setup.bRequest = 0x06u;
    setup.wValue = 0x0100u;
    setup.wIndex = 0x0000u;
    setup.wLength = 8u;
    if (ehci_control_transfer(ctx, 0u, &setup, desc, 8u, 1) != 0) {
        return -1;
    }
    if (desc[7] >= 8u && desc[7] <= 64u) {
        ctx->ep0_max_pkt = desc[7];
    }

    /* 2. SET_ADDRESS = 1 */
    setup.bmRequestType = 0x00u;
    setup.bRequest = 0x05u;
    setup.wValue = 1u;
    setup.wIndex = 0u;
    setup.wLength = 0u;
    if (ehci_control_transfer(ctx, 0u, &setup, NULL, 0u, 0) != 0) {
        return -1;
    }
    usleep(5000);

    /* 3. GET_DESCRIPTOR (Configuration, 9 bytes) */
    setup.bmRequestType = 0x80u;
    setup.bRequest = 0x06u;
    setup.wValue = 0x0200u;
    setup.wIndex = 0u;
    setup.wLength = 9u;
    if (ehci_control_transfer(ctx, 1u, &setup, desc, 9u, 1) != 0) {
        return -1;
    }
    total_len = (uint16_t)desc[2] | ((uint16_t)desc[3] << 8);
    if (total_len > sizeof(desc)) {
        total_len = (uint16_t)sizeof(desc);
    }

    /* 4. GET_DESCRIPTOR (Full Configuration) */
    setup.wLength = total_len;
    if (ehci_control_transfer(ctx, 1u, &setup, desc, total_len, 1) != 0) {
        return -1;
    }
    if (parse_config_for_hid_keyboard(ctx, desc, total_len) != 0) {
        xil_printf("USB0: attached device is not a HID Boot Keyboard\r\n");
        return -1;
    }

    /* 5. SET_CONFIGURATION */
    setup.bmRequestType = 0x00u;
    setup.bRequest = 0x09u;
    setup.wValue = ctx->kbd_config_val;
    setup.wIndex = 0u;
    setup.wLength = 0u;
    if (ehci_control_transfer(ctx, 1u, &setup, NULL, 0u, 0) != 0) {
        return -1;
    }

    /* 6. HID SET_PROTOCOL (0 = Boot Protocol: standard 8-byte keyboard reports) */
    setup.bmRequestType = 0x21u;
    setup.bRequest = 0x0Bu;
    setup.wValue = 0u;
    setup.wIndex = ctx->kbd_iface;
    setup.wLength = 0u;
    (void)ehci_control_transfer(ctx, 1u, &setup, NULL, 0u, 0);

    /* 7. HID SET_IDLE (0 = report on state change only; some keyboards NAK otherwise) */
    setup.bmRequestType = 0x21u;
    setup.bRequest = 0x0Au;
    setup.wValue = 0u;
    setup.wIndex = ctx->kbd_iface;
    setup.wLength = 0u;
    (void)ehci_control_transfer(ctx, 1u, &setup, NULL, 0u, 0);

    hid_keyboard_connect(&ctx->hid);
    start_keyboard_interrupt_pipe(ctx, now_ms);

    xil_printf("USB0: HID Boot Keyboard ready (spd=%u iface=%u ep=%u maxpkt=%u intv=%u ms)\r\n",
               (unsigned)ctx->dev_speed,
               (unsigned)ctx->kbd_iface,
               (unsigned)ctx->kbd_ep_num,
               (unsigned)ctx->kbd_ep_max_pkt,
               (unsigned)ctx->kbd_ep_interval);
    return 0;
}

int zynq_ehci_kbd_init(zynq_ehci_kbd_t *ctx, uintptr_t usb0_base)
{
    uint32_t timeout = 100000u;
    uint32_t portsc;
    size_t i;

    if (ctx == NULL || usb0_base == 0u) {
        return -1;
    }

    memset(ctx, 0, sizeof(*ctx));
    ctx->usb_base = usb0_base;
    hid_keyboard_init(&ctx->hid);

    /* Reset external Microchip USB3320 ULPI PHY on MIO 46. */
    reset_usb3320_phy_mio46();

    /* Halt & reset ChipIdea EHCI controller. */
    reg_wr(usb0_base, EHCI_USBCMD, reg_rd(usb0_base, EHCI_USBCMD) & ~CMD_RS);
    while ((reg_rd(usb0_base, EHCI_USBSTS) & STS_HCH) == 0u && timeout > 0u) {
        timeout--;
    }

    reg_wr(usb0_base, EHCI_USBCMD, CMD_RST);
    timeout = 100000u;
    while ((reg_rd(usb0_base, EHCI_USBCMD) & CMD_RST) != 0u && timeout > 0u) {
        timeout--;
    }
    if (timeout == 0u) {
        xil_printf("USB0: EHCI reset timeout\r\n");
        return -1;
    }

    /* Switch controller into Host mode and disable interrupts (polled non-blocking). */
    reg_wr(usb0_base, EHCI_USBMODE, USBMODE_CM_HOST);
    reg_wr(usb0_base, EHCI_USBINTR, 0u);
    reg_wr(usb0_base, EHCI_TTCTRL, 0u);

    /* Prepare empty Periodic Frame List (256 entries) and Async Head QH. */
    for (i = 0u; i < 256u; ++i) {
        g_periodic_list[i] = EHCI_LINK_TERMINATE;
    }
    cache_flush_obj(g_periodic_list, sizeof(g_periodic_list));

    memset(&g_async_head_qh, 0, sizeof(g_async_head_qh));
    g_async_head_qh.horiz_link = ((uint32_t)(uintptr_t)&g_async_head_qh) | EHCI_LINK_TYPE_QH;
    g_async_head_qh.ep_char = (1u << 15); /* H = Head of Reclamation List */
    g_async_head_qh.next_qtd = EHCI_LINK_TERMINATE;
    g_async_head_qh.alt_next_qtd = EHCI_LINK_TERMINATE;
    g_async_head_qh.token = QTD_STS_HALTED;
    cache_flush_obj(&g_async_head_qh, sizeof(g_async_head_qh));

    reg_wr(usb0_base, EHCI_PERIODICBASE, (uint32_t)(uintptr_t)g_periodic_list);
    reg_wr(usb0_base, EHCI_ASYNCLISTADDR, (uint32_t)(uintptr_t)&g_async_head_qh);

    /* Start EHCI Host Controller with Async Schedule enabled. */
    reg_wr(usb0_base, EHCI_USBCMD, CMD_ITC_1MF | CMD_FS_256 | CMD_ASE | CMD_RS);

    /*
     * Enable EHCI root port power FIRST, then assert DRVVBUSEXT|DRVVBUS in the
     * USB3320 OTG_CTRL register so PORTSC_PP cannot clear DRVVBUSEXT (CPEN).
     * Requires Zybo Z7 jumper JP2 shorted to route 5V VBUS to USB-A port J11.
     */
    portsc = reg_rd(usb0_base, EHCI_PORTSC1) & ~PORTSC_W1C_MASK;
    reg_wr(usb0_base, EHCI_PORTSC1, portsc | PORTSC_PP);
    usleep(2000);
    ulpi_write(usb0_base, ULPI_REG_OTG_CTRL, ULPI_OTG_HOST_VBUS);

    ctx->state = EHCI_KBD_STATE_DETACHED;
    xil_printf("USB0: EHCI Host initialized (base=0x%08x, ensure JP2 shorted for J11 VBUS)\r\n",
               (unsigned int)usb0_base);
    return 0;
}

int zynq_ehci_kbd_poll(zynq_ehci_kbd_t *ctx, uint32_t now_ms)
{
    uint32_t portsc;
    int changed = 0;

    if (ctx == NULL || ctx->state == EHCI_KBD_STATE_UNINIT) {
        return 0;
    }

    portsc = reg_rd(ctx->usb_base, EHCI_PORTSC1);

    /* Recover automatically if EHCI controller halted or suffered a Host System Error. */
    {
        uint32_t usbsts = reg_rd(ctx->usb_base, EHCI_USBSTS);
        if ((usbsts & (STS_HSE | STS_HCH)) != 0u) {
            uintptr_t base = ctx->usb_base;
            int was_connected = (ctx->hid.connected != 0u);
            xil_printf("USB0: EHCI controller error (USBSTS=0x%08x); reinitializing\r\n",
                       (unsigned int)usbsts);
            hid_keyboard_disconnect(&ctx->hid);
            (void)zynq_ehci_kbd_init(ctx, base);
            return was_connected ? 1 : 0;
        }
    }

    /* Detect physical disconnect from any attached state. */
    if (ctx->state != EHCI_KBD_STATE_DETACHED && (portsc & PORTSC_CCS) == 0u) {
        int was_connected = (ctx->hid.connected != 0u);
        stop_periodic_schedule(ctx);
        hid_keyboard_disconnect(&ctx->hid);
        ctx->state = EHCI_KBD_STATE_DETACHED;
        if (was_connected) {
            xil_printf("USB0: HID Keyboard disconnected\r\n");
            return 1;
        }
        return 0;
    }

    switch (ctx->state) {
    case EHCI_KBD_STATE_DETACHED:
        if ((portsc & PORTSC_CCS) != 0u) {
            ctx->state = EHCI_KBD_STATE_DEBOUNCE;
            ctx->state_deadline_ms = now_ms + 100u;
        }
        break;

    case EHCI_KBD_STATE_DEBOUNCE:
        if ((int32_t)(now_ms - ctx->state_deadline_ms) >= 0) {
            /* Assert USB Port Reset (50 ms per USB 2.0 spec). */
            uint32_t val = (portsc & ~(PORTSC_W1C_MASK | PORTSC_PE)) | PORTSC_PR | PORTSC_PP;
            reg_wr(ctx->usb_base, EHCI_PORTSC1, val);
            ctx->state = EHCI_KBD_STATE_PORT_RESET;
            ctx->state_deadline_ms = now_ms + 50u;
        }
        break;

    case EHCI_KBD_STATE_PORT_RESET:
        if ((int32_t)(now_ms - ctx->state_deadline_ms) >= 0) {
            uint32_t val = (portsc & ~(PORTSC_W1C_MASK | PORTSC_PR)) | PORTSC_PP;
            uint32_t wait_us = 10000u;
            reg_wr(ctx->usb_base, EHCI_PORTSC1, val);
            while ((reg_rd(ctx->usb_base, EHCI_PORTSC1) & PORTSC_PR) != 0u && wait_us > 0u) {
                usleep(50);
                wait_us = (wait_us > 50u) ? (wait_us - 50u) : 0u;
            }
            ctx->state = EHCI_KBD_STATE_POST_RESET;
            ctx->state_deadline_ms = now_ms + 30u;
        }
        break;

    case EHCI_KBD_STATE_POST_RESET:
        if ((int32_t)(now_ms - ctx->state_deadline_ms) >= 0) {
            if ((portsc & PORTSC_PE) != 0u) {
                ctx->dev_speed = (uint8_t)((portsc >> PORTSC_PSPD_SHIFT) & PORTSC_PSPD_MASK);
                ctx->state = EHCI_KBD_STATE_ENUMERATE;
            } else {
                ctx->state = EHCI_KBD_STATE_DETACHED;
            }
        }
        break;

    case EHCI_KBD_STATE_ENUMERATE:
        if (enumerate_hid_keyboard(ctx, now_ms) == 0) {
            ctx->state = EHCI_KBD_STATE_RUNNING;
            changed = 1;
        } else {
            /* Back off before retrying so non-HID devices don't spin the loop. */
            ctx->state = EHCI_KBD_STATE_DEBOUNCE;
            ctx->state_deadline_ms = now_ms + 1000u;
        }
        break;

    case EHCI_KBD_STATE_RUNNING:
        /*
         * If a bus babble/glitch disabled the root port (PE=0 while CCS=1),
         * recover immediately by resetting & re-enumerating instead of hanging forever.
         */
        if ((portsc & PORTSC_PE) == 0u) {
            xil_printf("USB0: Port disabled while attached (PORTSC1=0x%08x); recovering\r\n",
                       (unsigned int)portsc);
            stop_periodic_schedule(ctx);
            hid_keyboard_disconnect(&ctx->hid);
            reg_wr(ctx->usb_base, EHCI_PORTSC1, (portsc & ~PORTSC_W1C_MASK) | PORTSC_W1C_MASK | PORTSC_PP);
            ulpi_write(ctx->usb_base, ULPI_REG_OTG_CTRL, ULPI_OTG_HOST_VBUS);
            ctx->state = EHCI_KBD_STATE_DEBOUNCE;
            ctx->state_deadline_ms = now_ms + 100u;
            ctx->xact_errors = 0u;
            return 1;
        }

        if (ctx->intr_qtd_pending) {
            uint32_t tok;
            uint32_t qh_tok;
            cache_inval_obj(&g_qtd_intr, sizeof(g_qtd_intr));
            cache_inval_obj(&g_intr_qh, sizeof(g_intr_qh));
            tok = g_qtd_intr.token;
            qh_tok = g_intr_qh.token;

            if ((tok & QTD_STS_ACTIVE) == 0u || (qh_tok & QTD_STS_ERR_MASK) != 0u) {
                ctx->intr_qtd_pending = 0;
                if (((tok | qh_tok) & QTD_STS_ERR_MASK) != 0u) {
                    ctx->xact_errors++;
                    if (ctx->xact_errors > 8u) {
                        xil_printf("USB0: Too many interrupt errors (tok=0x%08x qh=0x%08x); resetting port\r\n",
                                   (unsigned int)tok, (unsigned int)qh_tok);
                        stop_periodic_schedule(ctx);
                        hid_keyboard_disconnect(&ctx->hid);
                        ctx->state = EHCI_KBD_STATE_DEBOUNCE;
                        ctx->state_deadline_ms = now_ms + 100u;
                        ctx->xact_errors = 0u;
                        return 1;
                    }
                } else {
                    uint32_t dt_ms = now_ms - ctx->intr_submit_ms;
                    ctx->last_poll_latency_us = dt_ms * 1000u;
                    if (ctx->last_poll_latency_us > ctx->max_poll_latency_us) {
                        ctx->max_poll_latency_us = ctx->last_poll_latency_us;
                    }
                    ctx->xact_errors = 0u;
                    ctx->kbd_data_toggle ^= 1u;
                    cache_inval_obj(g_intr_report_buf, HID_BOOT_REPORT_LEN);
                    if (hid_keyboard_process_report(&ctx->hid, g_intr_report_buf, HID_BOOT_REPORT_LEN) > 0) {
                        changed = 1;
                    }
                }
                submit_intr_in_report(ctx, now_ms);
            }
        }
        break;

    default:
        break;
    }

    return changed;
}

#else

/* Host unit-test stub (non-ARM builds test hid_keyboard.c directly). */
int zynq_ehci_kbd_init(zynq_ehci_kbd_t *ctx, uintptr_t usb0_base)
{
    if (ctx == NULL) {
        return -1;
    }
    memset(ctx, 0, sizeof(*ctx));
    ctx->usb_base = usb0_base;
    ctx->state = EHCI_KBD_STATE_DETACHED;
    hid_keyboard_init(&ctx->hid);
    return 0;
}

int zynq_ehci_kbd_poll(zynq_ehci_kbd_t *ctx, uint32_t now_ms)
{
    (void)ctx;
    (void)now_ms;
    return 0;
}

#endif

uint8_t zynq_ehci_kbd_get_lanes(const zynq_ehci_kbd_t *ctx)
{
    if (ctx == NULL || !ctx->hid.connected) {
        return 0u;
    }
    return ctx->hid.lane_mask;
}

int zynq_ehci_kbd_is_connected(const zynq_ehci_kbd_t *ctx)
{
    if (ctx == NULL) {
        return 0;
    }
    return (ctx->hid.connected != 0u) ? 1 : 0;
}
