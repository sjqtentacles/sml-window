/* MiniFB.h - the part of minifb's API that c/smlwin.c uses, for the headless
 * shim tests (see minifb_fake.c).  Not used by the real build. */
#ifndef FAKE_MINIFB_H
#define FAKE_MINIFB_H
#include <stdbool.h>
#include <stdint.h>

struct mfb_window;
typedef enum {
    KB_KEY_ESCAPE = 256, KB_KEY_ENTER, KB_KEY_TAB, KB_KEY_BACKSPACE,
    KB_KEY_RIGHT, KB_KEY_LEFT, KB_KEY_DOWN, KB_KEY_UP
} mfb_key;
typedef int mfb_key_mod;
typedef int mfb_update_state;   /* 0 ok, -1 exit, -2 invalid window, -3 invalid buffer */
typedef void (*mfb_char_input_func)(struct mfb_window *, unsigned int);
typedef void (*mfb_keyboard_func)(struct mfb_window *, mfb_key, mfb_key_mod, bool);

#define MFB_WF_RESIZABLE 1
#define MFB_MOUSE_LEFT 1
#define MFB_ARGB(a, r, g, b) \
    (((uint32_t)(a) << 24) | ((uint32_t)(r) << 16) | ((uint32_t)(g) << 8) | (uint32_t)(b))

struct mfb_window *mfb_open_ex(const char *title, unsigned w, unsigned h, unsigned flags);
void mfb_close(struct mfb_window *);
mfb_update_state mfb_update_ex(struct mfb_window *, void *buf, unsigned w, unsigned h);
bool mfb_wait_sync(struct mfb_window *);
void mfb_set_target_fps(uint32_t);
void mfb_set_char_input_callback(struct mfb_window *, mfb_char_input_func);
void mfb_set_keyboard_callback(struct mfb_window *, mfb_keyboard_func);
int mfb_get_mouse_x(struct mfb_window *);
int mfb_get_mouse_y(struct mfb_window *);
const uint8_t *mfb_get_mouse_button_buffer(struct mfb_window *);
unsigned mfb_get_window_width(struct mfb_window *);
unsigned mfb_get_window_height(struct mfb_window *);
#endif
