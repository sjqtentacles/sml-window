/* smlwin.c - the tiny C shim that sml-window's MLton _import bindings call.
 *
 * It wraps just enough of minifb (https://github.com/emoon/minifb) to:
 *   - open a single window,
 *   - blit an RGBA8 framebuffer (sml-image's exact in-memory layout) into it,
 *   - poll mouse position + left-button state,
 *   - drain typed unicode codepoints and a small set of special keys.
 *
 * This is the ONLY impure, platform-specific part of sml-window.  It keeps a
 * little global state (one window, one converted pixel buffer, two small event
 * ring buffers filled by minifb's callbacks) so the SML side can stay a simple
 * poll-per-frame loop.  Special keys are translated here to sml-window's own
 * stable codes (see WinInput) so the SML side never sees minifb's enum. */

#include "MiniFB.h"
#include <stdlib.h>
#include <string.h>

/* sml-window stable special keycodes (must match WinInput). */
#define SW_BACKSPACE 8
#define SW_TAB       9
#define SW_ENTER     13
#define SW_ESCAPE    27
#define SW_LEFT      1001
#define SW_RIGHT     1002
#define SW_UP        1003
#define SW_DOWN      1004

/* mfb_update_state values after which the window no longer exists (minifb has
 * freed it).  Its other negative states leave the window open.  Numeric because
 * minifb renamed the enum constants between versions. */
#define SW_STATE_EXIT           (-1)
#define SW_STATE_INVALID_WINDOW (-2)

static struct mfb_window *g_win = NULL;
static uint32_t *g_buf = NULL;
static int g_w = 0, g_h = 0;

#define QCAP 256
static int g_charq[QCAP]; static int g_charHead = 0, g_charTail = 0;
static int g_keyq[QCAP];  static int g_keyHead = 0,  g_keyTail = 0;

static void q_push(int *q, int *tail, int head, int v) {
    int n = (*tail + 1) % QCAP;
    if (n == head) return;          /* full: drop (keeps it total/non-blocking) */
    q[*tail] = v; *tail = n;
}
static int q_pop(int *q, int *head, int tail) {
    if (*head == tail) return -1;
    int v = q[*head]; *head = (*head + 1) % QCAP; return v;
}

static void on_char(struct mfb_window *w, unsigned int code) {
    (void)w; q_push(g_charq, &g_charTail, g_charHead, (int)code);
}

static void on_key(struct mfb_window *w, mfb_key key, mfb_key_mod mod, bool pressed) {
    (void)w; (void)mod;
    if (!pressed) return;
    int code;
    switch (key) {
        case KB_KEY_BACKSPACE: code = SW_BACKSPACE; break;
        case KB_KEY_TAB:       code = SW_TAB;       break;
        case KB_KEY_ENTER:     code = SW_ENTER;     break;
        case KB_KEY_ESCAPE:    code = SW_ESCAPE;    break;
        case KB_KEY_LEFT:      code = SW_LEFT;      break;
        case KB_KEY_RIGHT:     code = SW_RIGHT;     break;
        case KB_KEY_UP:        code = SW_UP;        break;
        case KB_KEY_DOWN:      code = SW_DOWN;      break;
        default: return;   /* printable keys arrive via the char callback */
    }
    q_push(g_keyq, &g_keyTail, g_keyHead, code);
}

/* Open the window. `title` must be a NUL-terminated C string.
 * Returns 1 on success, 0 on failure or if a window is already open. */
int smlwin_open(const char *title, int w, int h) {
    if (g_win) return 0;
    g_win = mfb_open_ex(title, (unsigned)w, (unsigned)h, MFB_WF_RESIZABLE);
    if (!g_win) return 0;
    g_w = w; g_h = h;
    free(g_buf);   /* left over if the user closed the previous window */
    g_buf = (uint32_t *)malloc((size_t)w * (size_t)h * sizeof(uint32_t));
    if (!g_buf) { mfb_close(g_win); g_win = NULL; return 0; }
    memset(g_buf, 0, (size_t)w * (size_t)h * sizeof(uint32_t));
    mfb_set_char_input_callback(g_win, on_char);
    mfb_set_keyboard_callback(g_win, on_key);
    mfb_set_target_fps(60);
    return 1;
}

/* Block until the next frame slot (caps the loop near the target FPS so the
 * demo does not busy-spin).  Returns 0 if the window is gone; minifb has then
 * freed it, so the pointer must not be used again. */
int smlwin_wait(void) {
    if (!g_win) return 0;
    if (mfb_wait_sync(g_win)) return 1;
    g_win = NULL;
    return 0;
}

/* Blit an RGBA8 buffer (w*h*4 bytes, R,G,B,A order, top-left origin: exactly
 * sml-image's Image.image `data`) and pump events.  Returns 1 to keep going,
 * 0 if the user closed the window or an error occurred. */
int smlwin_update(const unsigned char *rgba, int w, int h) {
    if (!g_win) return 0;
    if (w != g_w || h != g_h || g_buf == NULL) {
        free(g_buf);
        g_buf = (uint32_t *)malloc((size_t)w * (size_t)h * sizeof(uint32_t));
        if (!g_buf) return 0;
        g_w = w; g_h = h;
    }
    {
        int n = w * h, i;
        for (i = 0; i < n; ++i) {
            unsigned char r = rgba[i*4 + 0];
            unsigned char g = rgba[i*4 + 1];
            unsigned char b = rgba[i*4 + 2];
            g_buf[i] = MFB_ARGB(0xFF, r, g, b);
        }
    }
    {
        int state = (int)mfb_update_ex(g_win, g_buf, (unsigned)w, (unsigned)h);
        if (state == SW_STATE_EXIT || state == SW_STATE_INVALID_WINDOW) g_win = NULL;
        return state >= 0 ? 1 : 0;
    }
}

/* minifb reports the mouse in window coordinates but stretches the framebuffer
 * to the window, so scale back to framebuffer pixels (rounding down, so that a
 * position left of or above the window stays negative). */
static int to_fb(int pos, int fb, unsigned win) {
    long long n = (long long)pos * fb, d = (long long)win;
    if (d <= 0 || d == fb) return pos;
    return (int)(n >= 0 ? n / d : -((-n + d - 1) / d));
}
int smlwin_mouse_x(void) {
    return g_win ? to_fb(mfb_get_mouse_x(g_win), g_w, mfb_get_window_width(g_win)) : 0;
}
int smlwin_mouse_y(void) {
    return g_win ? to_fb(mfb_get_mouse_y(g_win), g_h, mfb_get_window_height(g_win)) : 0;
}
int smlwin_mouse_down(void) {
    if (!g_win) return 0;
    const uint8_t *b = mfb_get_mouse_button_buffer(g_win);
    return (b && b[MFB_MOUSE_LEFT]) ? 1 : 0;
}

/* Drain one queued typed codepoint / special key; -1 when empty. */
int smlwin_poll_char(void) { return q_pop(g_charq, &g_charHead, g_charTail); }
int smlwin_poll_key(void)  { return q_pop(g_keyq,  &g_keyHead,  g_keyTail);  }

void smlwin_close(void) {
    if (g_win) { mfb_close(g_win); g_win = NULL; }
    free(g_buf); g_buf = NULL; g_w = g_h = 0;
}
