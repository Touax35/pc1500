/*
SPDX-License-Identifier: GPL-3.0-or-later

The PC-1500 window of the VHDL board simulation: the LCD above the
keyboard. GHDL calls it through VHPIDIRECT, from the glass model
(devices/pc1500/sdl/LF8082GE_sdl.vhd) and from the keyboard model
(devices/pc1500/sdl/KEYBOARD_sdl.vhd).

The window is the window of the Sail emulator (sail-lh5801):
  - pc1500_view.c draws the case, the LCD and the keyboard;
  - pc1500_keys.c holds the key state and the tap queue;
  - the host key map below is the one of sail-lh5801/src/c/cpu_main.c.
So the look and the keys are the same as in Sail.

Keys: the host keys of Sail. Letters, keypad digits, arrows, F1-F11,
Enter, Space, Backspace are the PC-1500 keys of the Sail map. F12 is
ON/BREAK. Shift+F12 is OFF. Ctrl+F12 is the ALL RESET switch. Other
characters type their PC-1500 keys. A mouse click on a key presses it.

One change from Sail: the simulation runs about 100 times slower than a
PC-1500, so a host key held for 0.1 s would be down for only 1 ms of
simulated time, too short for the ROM. So every matrix key is a tap (24 ms
of simulated time down, then 24 ms up; see KEYBOARD_sdl.vhd), and ON/BREAK
stays down for at least ON_MIN_MS of simulated time.

Environment:
  LCD_VIEW_SCALE  window size as a part of the drawing (default 0.7)
  LCD_VIEW_BMP    file: save the window as a BMP, at most once a second
  LCD_VIEW_TEXT   file: write the LCD dots as text, at most once a second
  LCD_VIEW_HEADLESS  set: no window, draw into memory (with LCD_VIEW_BMP or
                  LCD_VIEW_TEXT to see the result). Needs no display.
  PC1500_TYPE     keys to type, as if typed on the host keyboard. {NAME}
                  is a PC-1500 key: {ON} {OFF} {DEL} {INS} {ENTER} {CL}
                  {MODE} {DEF} {SML} {RCL} {SHIFT} {UP} {DOWN} {LEFT}
                  {RIGHT} {F1}..{F6}. {RESET} is the ALL RESET switch.
                  {WAIT n} waits n ms of simulated time, e.g. for a menu
                  that a program shows after a delay
  PC1500_TYPE_AT  simulated time in ms to start typing (default 400)
  PC1500_TYPE_LOG set: print each PC1500_TYPE step and its time
Both files are also written at exit, with the last picture.
*/

#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <SDL3/SDL.h>
#include "pc1500_font.h"
#include "pc1500_keycodes.h"
#include "pc1500_keys.h"
#include "pc1500_view.h"

#define IMAGE_BYTES 160

/* ---- Host keys: the map of sail-lh5801/src/c/cpu_main.c ---- */

enum key_action { KA_HELD, KA_TAP, KA_ON, KA_RESET };

typedef struct {
    SDL_Keycode key;
    SDL_Keymod mods;   /* required modifier: 0, SDL_KMOD_SHIFT or SDL_KMOD_CTRL */
    enum key_action action;
    int codes[2];      /* KA_HELD: codes[0]; KA_TAP: codes[0..n-1] */
    int n;
} KeyMapEntry;

#define HELD(k, c)       { k, 0, KA_HELD, { c, 0 }, 1 }
#define HELD_M(k, m, c)  { k, m, KA_HELD, { c, 0 }, 1 }
#define TAP1(k, m, a)    { k, m, KA_TAP, { a, 0 }, 1 }
#define TAP2(k, m, a, b) { k, m, KA_TAP, { a, b }, 2 }

/* The first entry that matches wins: entries with a modifier come first. */
static const KeyMapEntry kKeyMap[] = {
    { SDLK_F12, SDL_KMOD_CTRL, KA_RESET, { 0, 0 }, 0 },   /* ALL RESET switch */
    TAP1(SDLK_F12, SDL_KMOD_SHIFT, PC1500_OFF),
    { SDLK_F12, 0, KA_ON, { 0, 0 }, 0 },   /* ON/BREAK, outside the matrix */
    HELD_M(SDLK_F10, SDL_KMOD_SHIFT, PC1500_UPDOWN),

    HELD(SDLK_F1, PC1500_F1), HELD(SDLK_F2, PC1500_F2), HELD(SDLK_F3, PC1500_F3),
    HELD(SDLK_F4, PC1500_F4), HELD(SDLK_F5, PC1500_F5), HELD(SDLK_F6, PC1500_F6),
    HELD(SDLK_F7, PC1500_CL), HELD(SDLK_F8, PC1500_MODE), HELD(SDLK_F9, PC1500_DEF),
    HELD(SDLK_F10, PC1500_SML), HELD(SDLK_F11, PC1500_RCL),

    HELD(SDLK_UP, PC1500_UP), HELD(SDLK_DOWN, PC1500_DOWN),
    HELD(SDLK_LEFT, PC1500_LEFT), HELD(SDLK_RIGHT, PC1500_RIGHT),
    HELD(SDLK_BACKSPACE, PC1500_LEFT),
    HELD(SDLK_RETURN, PC1500_ENTER), HELD(SDLK_KP_ENTER, PC1500_ENTER),
    HELD(SDLK_SPACE, PC1500_SPACE),

    HELD(SDLK_KP_0, PC1500_0), HELD(SDLK_KP_1, PC1500_1), HELD(SDLK_KP_2, PC1500_2),
    HELD(SDLK_KP_3, PC1500_3), HELD(SDLK_KP_4, PC1500_4), HELD(SDLK_KP_5, PC1500_5),
    HELD(SDLK_KP_6, PC1500_6), HELD(SDLK_KP_7, PC1500_7), HELD(SDLK_KP_8, PC1500_8),
    HELD(SDLK_KP_9, PC1500_9),

    TAP1(SDLK_TAB, 0, PC1500_SHIFT),
    TAP2(SDLK_INSERT, 0, PC1500_SHIFT, PC1500_RIGHT),
    TAP2(SDLK_DELETE, 0, PC1500_SHIFT, PC1500_LEFT),
};

static const int kLetter[26] = {
    PC1500_A, PC1500_B, PC1500_C, PC1500_D, PC1500_E, PC1500_F, PC1500_G,
    PC1500_H, PC1500_I, PC1500_J, PC1500_K, PC1500_L, PC1500_M, PC1500_N,
    PC1500_O, PC1500_P, PC1500_Q, PC1500_R, PC1500_S, PC1500_T, PC1500_U,
    PC1500_V, PC1500_W, PC1500_X, PC1500_Y, PC1500_Z,
};

static const int kDigit[10] = {
    PC1500_0, PC1500_1, PC1500_2, PC1500_3, PC1500_4,
    PC1500_5, PC1500_6, PC1500_7, PC1500_8, PC1500_9,
};

/* The PC-1500 key presses that type c (the shifted legend of a key needs
   SHIFT first). Returns the number of codes, 0 if no key types c. */
static int char_to_tap_actions(unsigned char c, int out[2])
{
    if (c >= 'a' && c <= 'z') { out[0] = kLetter[c - 'a']; return 1; }
    if (c >= 'A' && c <= 'Z') { out[0] = kLetter[c - 'A']; return 1; }
    if (c >= '0' && c <= '9') { out[0] = kDigit[c - '0']; return 1; }
    switch (c) {
        case '.': out[0] = PC1500_PERIOD; return 1;
        case '-': out[0] = PC1500_MINUS; return 1;
        case '*': out[0] = PC1500_ASTERISK; return 1;
        case '/': out[0] = PC1500_SLASH; return 1;
        case '+': out[0] = PC1500_PLUS; return 1;
        case '=': out[0] = PC1500_EQUALS; return 1;
        case '(': out[0] = PC1500_LEFTPAREN; return 1;
        case ')': out[0] = PC1500_RIGHTPAREN; return 1;
        case ' ': out[0] = PC1500_SPACE; return 1;
        case '\n': out[0] = PC1500_ENTER; return 1;
    }
    out[0] = PC1500_SHIFT;
    switch (c) {
        case '!': out[1] = PC1500_F1; return 2;
        case '"': out[1] = PC1500_F2; return 2;
        case '#': out[1] = PC1500_F3; return 2;
        case '$': out[1] = PC1500_F4; return 2;
        case '%': out[1] = PC1500_F5; return 2;
        case '&': out[1] = PC1500_F6; return 2;
        case '>': out[1] = PC1500_RIGHTPAREN; return 2;
        case '<': out[1] = PC1500_LEFTPAREN; return 2;
        case '?': out[1] = PC1500_SLASH; return 2;
        case ':': out[1] = PC1500_ASTERISK; return 2;
        case ',': out[1] = PC1500_MINUS; return 2;
        case ';': out[1] = PC1500_PLUS; return 2;
        case '@': out[1] = PC1500_EQUALS; return 2;
        case '^': out[1] = PC1500_SPACE; return 2;
    }
    return 0;
}

/* The last key-down was a mapped key: the text it makes is not typed again. */
static bool text_consumed;
/* F12 pressed ON: its key-up releases ON. */
static bool f12_is_on;
/* Mouse: the key under the pressed button. */
static int mouse_key = VIEW_KEY_NONE;

/* ON/BREAK: down for at least ON_MIN_MS of simulated time. */
#define ON_MIN_MS 20
static int sim_now_ms;            /* last simulated time from VHDL */
static int on_down_ms;
static bool on_release_wanted;

static void tap_key(int code)
{
    keys_tap(&code, 1);
}

static void on_press(void)
{
    keys_set_on(1);
    on_down_ms = sim_now_ms;
    on_release_wanted = false;
}

static void on_release(void)
{
    on_release_wanted = true;
}

/* Called with the simulated time: releases ON when it was down long enough. */
static void on_step(int ms)
{
    if (on_release_wanted && ms - on_down_ms >= ON_MIN_MS) {
        keys_set_on(0);
        on_release_wanted = false;
    }
}

static const KeyMapEntry *find_key(SDL_Keycode key, SDL_Keymod mod)
{
    SDL_Keymod have = 0;
    if (mod & SDL_KMOD_SHIFT) have |= SDL_KMOD_SHIFT;
    if (mod & SDL_KMOD_CTRL) have |= SDL_KMOD_CTRL;
    for (size_t i = 0; i < SDL_arraysize(kKeyMap); i++) {
        const KeyMapEntry *e = &kKeyMap[i];
        if (e->key == key && (e->mods == 0 || (have & e->mods)))
            return e;
    }
    return NULL;
}

static void handle_key_down(const SDL_KeyboardEvent *ev)
{
    text_consumed = false;
    if (ev->key >= SDLK_A && ev->key <= SDLK_Z) {
        if (!ev->repeat)
            tap_key(kLetter[ev->key - SDLK_A]);
        text_consumed = true;
        return;
    }
    const KeyMapEntry *e = find_key(ev->key, ev->mod);
    if (!e)
        return;
    text_consumed = true;
    if (ev->repeat)
        return;
    switch (e->action) {
        case KA_HELD:
            tap_key(e->codes[0]);
            break;
        case KA_TAP:
            keys_tap(e->codes, e->n);
            break;
        case KA_ON:
            f12_is_on = true;
            on_press();
            break;
        case KA_RESET:
            keys_request_reset();
            break;
    }
}

static void handle_key_up(const SDL_KeyboardEvent *ev)
{
    if (ev->key == SDLK_F12 && f12_is_on) {
        f12_is_on = false;
        on_release();
    }
}

static void handle_mouse_down(float x, float y)
{
    mouse_key = view_key_at(x, y);
    if (mouse_key == VIEW_KEY_ON)
        on_press();
    else if (mouse_key >= 0)
        tap_key(mouse_key);
}

static void handle_mouse_up(void)
{
    if (mouse_key == VIEW_KEY_ON && !f12_is_on)
        on_release();
    mouse_key = VIEW_KEY_NONE;
}

static void handle_text(const char *text)
{
    if (text_consumed) {
        text_consumed = false;
        return;
    }
    for (const unsigned char *p = (const unsigned char *)text; *p; p++) {
        int codes[2];
        int n = char_to_tap_actions(*p, codes);
        if (n > 0)
            keys_tap(codes, n);
    }
}

/* ---- PC1500_TYPE: keys typed by the simulation itself ---- */

static const struct { const char *name; int n; int codes[2]; } kNamed[] = {
    { "OFF", 1, { PC1500_OFF } },   { "DEL", 2, { PC1500_SHIFT, PC1500_LEFT } },
    { "INS", 2, { PC1500_SHIFT, PC1500_RIGHT } }, { "ENTER", 1, { PC1500_ENTER } },
    { "CL", 1, { PC1500_CL } },     { "MODE", 1, { PC1500_MODE } },
    { "DEF", 1, { PC1500_DEF } },   { "SML", 1, { PC1500_SML } },
    { "RCL", 1, { PC1500_RCL } },   { "SHIFT", 1, { PC1500_SHIFT } },
    { "UP", 1, { PC1500_UP } },     { "DOWN", 1, { PC1500_DOWN } },
    { "LEFT", 1, { PC1500_LEFT } }, { "RIGHT", 1, { PC1500_RIGHT } },
    { "F1", 1, { PC1500_F1 } }, { "F2", 1, { PC1500_F2 } }, { "F3", 1, { PC1500_F3 } },
    { "F4", 1, { PC1500_F4 } }, { "F5", 1, { PC1500_F5 } }, { "F6", 1, { PC1500_F6 } },
};

#define ON_TAP_MS 20   /* {ON}: down 20 ms, then up 20 ms */

static const char *script;      /* next character of PC1500_TYPE */
static int script_on_until = -1, script_wait_until = -1;

/* Called with the simulated time. Feeds PC1500_TYPE to the tap queue, one
   key at a time, after PC1500_TYPE_AT ms. */
static void script_step(int ms)
{
    static bool started;
    if (!started) {
        started = true;
        script = getenv("PC1500_TYPE");
        if (script && !*script)
            script = NULL;
    }
    if (!script)
        return;
    const char *at = getenv("PC1500_TYPE_AT");
    if (ms < (at ? atoi(at) : 400))
        return;
    if (script_on_until >= 0) {
        if (ms < script_on_until)
            return;
        keys_set_on(0);
        script_on_until = -1;
        script_wait_until = ms + ON_TAP_MS;
    }
    if (ms < script_wait_until || keys_tapping())
        return;
    if (getenv("PC1500_TYPE_LOG"))
        fprintf(stderr, "PC1500_TYPE: t = %d ms: %s\n", ms, *script ? script : "(done)");
    if (!*script) {
        script = NULL;
        return;
    }
    if (*script == '{') {
        const char *end = strchr(script, '}');
        if (!end) {
            script = NULL;
            return;
        }
        size_t len = (size_t)(end - script - 1);
        if (len == 2 && strncmp(script + 1, "ON", 2) == 0) {
            keys_set_on(1);
            script_on_until = ms + ON_TAP_MS;
        } else if (len == 5 && strncmp(script + 1, "RESET", 5) == 0) {
            keys_request_reset();
        } else if (len > 5 && strncmp(script + 1, "WAIT ", 5) == 0) {
            script_wait_until = ms + atoi(script + 6);   /* {WAIT n}: n ms */
        } else {
            for (size_t i = 0; i < SDL_arraysize(kNamed); i++)
                if (strlen(kNamed[i].name) == len
                    && strncmp(script + 1, kNamed[i].name, len) == 0)
                    keys_tap(kNamed[i].codes, kNamed[i].n);
        }
        script = end + 1;
        return;
    }
    int codes[2];
    int n = char_to_tap_actions((unsigned char)*script++, codes);
    if (n > 0)
        keys_tap(codes, n);
}

/* ---- LCD_VIEW_TEXT ---- */

static void write_text(const char *path, const uint8_t *display, int ms)
{
    static const struct { int byte, mask; const char *name; } kAnn[] = {
        { 0x4E, 0x01, "BUSY" }, { 0x4E, 0x02, "SHIFT" }, { 0x4E, 0x04, "KANA" },
        { 0x4E, 0x08, "SMALL" }, { 0x4F, 0x01, "DE" }, { 0x4F, 0x02, "G" },
        { 0x4F, 0x04, "RAD" }, { 0x4F, 0x40, "RUN" }, { 0x4F, 0x20, "PRO" },
        { 0x4F, 0x10, "RESERVE" }, { 0x4E, 0x80, "DEF" }, { 0x4E, 0x40, "I" },
        { 0x4E, 0x20, "II" }, { 0x4E, 0x10, "III" },
    };
    char rows[7][157];
    for (int r = 0; r < 7; r++) {
        memset(rows[r], '.', 156);
        rows[r][156] = 0;
    }
    for (int j = 0; j < 78; j++) {
        int base = (j < 39) ? 2 * j : 2 * (j - 39) + 80;
        for (int bit = 0; bit < 8; bit++)
            for (int b = 0; b < 2; b++) {
                int row = (bit % 4) + 4 * b;
                if (row < 7 && ((display[base + b] >> bit) & 1))
                    rows[row][(bit < 4) ? j : j + 78] = '#';
            }
    }
    FILE *f = fopen(path, "w");
    if (!f)
        return;
    fprintf(f, "t = %d ms. Annunciators:", ms);
    for (size_t i = 0; i < sizeof kAnn / sizeof kAnn[0]; i++)
        if (display[kAnn[i].byte] & kAnn[i].mask)
            fprintf(f, " %s", kAnn[i].name);
    fprintf(f, "\n");
    for (int r = 0; r < 7; r++)
        fprintf(f, "%s\n", rows[r]);
    fclose(f);
}

/* ---- The window ---- */

static SDL_Window *window;
static SDL_Surface *surface;     /* headless: the drawing */
static SDL_Renderer *renderer;
static bool failed, closed;
static uint8_t shown[IMAGE_BYTES], latest[IMAGE_BYTES];
static uint64_t keys_shown;
static int on_shown;
static bool have_shown;
static Uint64 last_present, last_title, last_bmp, last_text, last_events;
static int title_ms = -1, sim_ms;

static void draw(const uint8_t *display)
{
    uint64_t buf[IMAGE_BYTES];
    for (int i = 0; i < IMAGE_BYTES; i++)
        buf[i] = display[i];
    view_draw(renderer, buf);
}

static void save_bmp(const char *path)
{
    SDL_Surface *s = SDL_RenderReadPixels(renderer, NULL);
    if (!s)
        return;
    if (!SDL_SaveBMP(s, path))
        fprintf(stderr, "lcd_view: cannot save %s: %s\n", path, SDL_GetError());
    SDL_DestroySurface(s);
}

/* At exit: save the last picture, then close. */
static void view_close(void)
{
    const char *bmp = getenv("LCD_VIEW_BMP");
    const char *txt = getenv("LCD_VIEW_TEXT");
    if (renderer && have_shown && bmp) {
        draw(latest);
        save_bmp(bmp);
    }
    if (have_shown && txt)
        write_text(txt, latest, sim_ms);
    if (renderer)
        SDL_DestroyRenderer(renderer);
    if (window)
        SDL_DestroyWindow(window);
    if (surface)
        SDL_DestroySurface(surface);
    renderer = NULL;
    window = NULL;
    surface = NULL;
    SDL_Quit();
}

static bool view_open(void)
{
    if (renderer)
        return true;
    if (failed)
        return false;
    keys_reset();
    if (getenv("LCD_VIEW_HEADLESS")) {
        surface = SDL_CreateSurface(VIEW_W, VIEW_H, SDL_PIXELFORMAT_XRGB8888);
        if (surface)
            renderer = SDL_CreateSoftwareRenderer(surface);
        if (!renderer) {
            fprintf(stderr, "lcd_view: headless drawing failed: %s\n", SDL_GetError());
            view_close();
            failed = true;
            return false;
        }
        atexit(view_close);
        return true;
    }
    float scale = VIEW_SCALE;
    const char *e = getenv("LCD_VIEW_SCALE");
    if (e && atof(e) > 0.05)
        scale = (float)atof(e);
    if (!SDL_Init(SDL_INIT_VIDEO)) {
        fprintf(stderr, "lcd_view: SDL_Init failed: %s\n", SDL_GetError());
        failed = true;
        return false;
    }
    window = SDL_CreateWindow("PC-1500 (VHDL)", (int)(VIEW_W * scale),
                              (int)(VIEW_H * scale), SDL_WINDOW_RESIZABLE);
    if (window)
        renderer = SDL_CreateRenderer(window, NULL);
    if (!window || !renderer) {
        fprintf(stderr, "lcd_view: no window: %s\n", SDL_GetError());
        view_close();
        failed = true;
        return false;
    }
    SDL_SetRenderLogicalPresentation(renderer, VIEW_W, VIEW_H,
                                     SDL_LOGICAL_PRESENTATION_LETTERBOX);
    SDL_SetTextInputArea(window, NULL, 0);
    SDL_StartTextInput(window);
    atexit(view_close);
    return true;
}

/* Take the host events. Sets closed when the window is closed. */
static void pump_events(void)
{
    SDL_Event ev;
    last_events = SDL_GetTicks();
    while (SDL_PollEvent(&ev)) {
        switch (ev.type) {
            case SDL_EVENT_QUIT:
            case SDL_EVENT_WINDOW_CLOSE_REQUESTED:
                closed = true;
                break;
            case SDL_EVENT_TEXT_INPUT:
                handle_text(ev.text.text);
                break;
            case SDL_EVENT_KEY_DOWN:
                handle_key_down(&ev.key);
                break;
            case SDL_EVENT_KEY_UP:
                handle_key_up(&ev.key);
                break;
            case SDL_EVENT_MOUSE_BUTTON_DOWN:
                if (ev.button.button == SDL_BUTTON_LEFT) {
                    SDL_ConvertEventToRenderCoordinates(renderer, &ev);
                    handle_mouse_down(ev.button.x, ev.button.y);
                }
                break;
            case SDL_EVENT_MOUSE_BUTTON_UP:
                if (ev.button.button == SDL_BUTTON_LEFT)
                    handle_mouse_up();
                break;
            default:
                break;
        }
    }
}

/* Called from VHDL (LF8082GE_sdl.vhd). img: 160 int32, one display RAM
   byte each (see LF8082GE.vhd). ms: the simulated time. Returns 1 when
   the window was closed, -1 without a window, else 0. */
int lcd_view_update(const int32_t *img, int32_t ms)
{
    if (!view_open())
        return -1;
    pump_events();
    if (closed)
        return 1;

    for (int i = 0; i < IMAGE_BYTES; i++)
        latest[i] = (uint8_t)img[i];
    sim_ms = ms;
    uint64_t held = keys_held();
    int on = keys_on();
    bool changed = !have_shown || memcmp(latest, shown, sizeof latest) != 0
                   || held != keys_shown || on != on_shown;

    Uint64 now = SDL_GetTicks();
    if (window && ms != title_ms && now - last_title >= 250) {
        char title[96];
        snprintf(title, sizeof title, "PC-1500 (VHDL)  t = %d ms", (int)ms);
        SDL_SetWindowTitle(window, title);
        title_ms = ms;
        last_title = now;
    }

    /* Draw at most 60 times a second; at least once a second. */
    if ((!changed && now - last_present < 1000) || now - last_present < 16)
        return 0;
    memcpy(shown, latest, sizeof latest);
    keys_shown = held;
    on_shown = on;
    have_shown = true;

    draw(latest);

    const char *bmp = getenv("LCD_VIEW_BMP");
    if (bmp && now - last_bmp >= 1000) {
        save_bmp(bmp);
        last_bmp = now;
    }
    const char *txt = getenv("LCD_VIEW_TEXT");
    if (txt && now - last_text >= 1000) {
        write_text(txt, latest, ms);
        last_text = now;
    }
    SDL_RenderPresent(renderer);
    last_present = now;
    return 0;
}

/* Called from VHDL (KEYBOARD_sdl.vhd). strobe: bit n set when the LH5810
   drives PA n. count: 1 once per tap tick (1 ms of simulated time): the
   tap queue may advance, as on one IN read in Sail. Returns the IN port
   value: a pressed key in a driven column pulls its IN line low. */
int kbd_scan(int32_t strobe, int32_t count)
{
    uint64_t s = (uint64_t)strobe & 0xFF;
    return (int)(count ? keys_scan(s) : keys_peek(s));
}

/* Called from VHDL (KEYBOARD_sdl.vhd) with the simulated time.
   Returns bit 0: ON/BREAK key level; bit 1: ALL RESET request (once). */
int kbd_poll(int32_t ms)
{
    sim_now_ms = ms;
    if (view_open() && SDL_GetTicks() - last_events >= 10)
        pump_events();
    on_step(ms);
    script_step(ms);
    return keys_on() | (keys_take_reset() << 1);
}
