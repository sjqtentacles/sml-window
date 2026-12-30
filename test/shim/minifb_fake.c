/* minifb_fake.c - a minifb without a display, for testing c/smlwin.c.
 *
 * Like the real library, an update or wait after the user has closed the window
 * destroys it and reports so, after which the pointer is dead.  The fake keeps
 * the memory and counts every later use of a dead pointer instead. */
#include "MiniFB.h"
#include <stddef.h>

struct mfb_window { int dead, closing, mx, my; unsigned w, h; };

static struct mfb_window g_wins[16];
static int g_opened = 0, g_misuse = 0, g_updates = 0;
static uint8_t g_buttons[8];

static struct mfb_window *use(struct mfb_window *w) {
    if (w->dead) ++g_misuse;
    return w;
}
static int reap(struct mfb_window *w) {
    if (use(w)->closing) w->dead = 1;
    return w->dead;
}

struct mfb_window *mfb_open_ex(const char *title, unsigned w, unsigned h, unsigned flags) {
    struct mfb_window *win;
    (void)title; (void)flags;
    if (g_opened == 16) return NULL;
    win = &g_wins[g_opened++];
    win->w = w; win->h = h;
    return win;
}
void mfb_close(struct mfb_window *w) { use(w)->dead = 1; }
mfb_update_state mfb_update_ex(struct mfb_window *w, void *buf, unsigned bw, unsigned bh) {
    (void)bw; (void)bh;
    if (reap(w)) return -1;
    if (!buf) return -3;
    ++g_updates;
    return 0;
}
bool mfb_wait_sync(struct mfb_window *w) { return !reap(w); }
void mfb_set_target_fps(uint32_t fps) { (void)fps; }
void mfb_set_char_input_callback(struct mfb_window *w, mfb_char_input_func f) { use(w); (void)f; }
void mfb_set_keyboard_callback(struct mfb_window *w, mfb_keyboard_func f) { use(w); (void)f; }
int mfb_get_mouse_x(struct mfb_window *w) { return use(w)->mx; }
int mfb_get_mouse_y(struct mfb_window *w) { return use(w)->my; }
const uint8_t *mfb_get_mouse_button_buffer(struct mfb_window *w) { use(w); return g_buttons; }
unsigned mfb_get_window_width(struct mfb_window *w)  { return use(w)->w; }
unsigned mfb_get_window_height(struct mfb_window *w) { return use(w)->h; }

/* ---- what the tests drive and read; they act on the last window opened ---- */
void fake_user_close(void)         { g_wins[g_opened - 1].closing = 1; }
void fake_resize(int w, int h)     { g_wins[g_opened - 1].w = (unsigned)w;
                                     g_wins[g_opened - 1].h = (unsigned)h; }
void fake_mouse(int x, int y)      { g_wins[g_opened - 1].mx = x;
                                     g_wins[g_opened - 1].my = y; }
int fake_opened(void)  { return g_opened; }
int fake_misuse(void)  { return g_misuse; }
int fake_updates(void) { return g_updates; }
