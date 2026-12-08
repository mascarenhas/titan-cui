/* titan-cui browser presenter: private C helpers of module `cui` (browser only).
 *
 * Plain C with no WebAssembly imports. CUI calls the platform hooks below
 * from widget code while no state scope is published, so they only record
 * into a per-presenter struct; Titan drains it after each frame (design §7.4).
 * Nothing here is reachable from a public signature (invariant H). */
#ifndef TITAN_CUI_WEB_PLATFORM_H
#define TITAN_CUI_WEB_PLATFORM_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>
#include <math.h>
#include <string.h>
#include "cui/cui.h"
#include "cui/cui_titan_dispatch.h"

/* The WebGL2 presenter binds cui_vertex attributes at these offsets, as
 * cui_render_gl.c does through offsetof (checked at compile time). */
typedef char cui_web_check_vertex_size[sizeof(cui_vertex) == 64 ? 1 : -1];
typedef char cui_web_check_vertex_uv[offsetof(cui_vertex, u) == 8 ? 1 : -1];
typedef char cui_web_check_vertex_local[offsetof(cui_vertex, lx) == 16 ? 1 : -1];
typedef char cui_web_check_vertex_half[offsetof(cui_vertex, hw) == 24 ? 1 : -1];
typedef char cui_web_check_vertex_radii[offsetof(cui_vertex, r_tl) == 32 ? 1 : -1];
typedef char cui_web_check_vertex_params[offsetof(cui_vertex, border) == 48 ? 1 : -1];
typedef char cui_web_check_vertex_color[offsetof(cui_vertex, color) == 56 ? 1 : -1];
typedef char cui_web_check_vertex_bcolor[offsetof(cui_vertex, border_color) == 60 ? 1 : -1];

/* The user pointer of the presenter's texture iface: valid for as long as the
 * renderer is installed (the presenter owns it). `presenter` names the
 * presenter in module `cui`'s registry. */
typedef struct cui_web_tex_user {
    cui_titan_dispatch *dispatch;
    int64_t presenter;
} cui_web_tex_user;

/* Platform services recorded for Titan to apply after the frame. */
typedef struct cui_web_platform {
    char *clip_out;          /* last set_clipboard text (malloc), valid while clip_out_pending */
    size_t clip_out_cap;
    int clip_out_pending;
    const char *clip_in;     /* the paste get_clipboard serves: bytes of a Titan string the presenter roots */
    int cursor;
    int cursor_pending;
    cui_rect caret;
    int caret_pending;
    int clip_out_failed;     /* set_clipboard could not copy (out of memory): the copy is dropped */
} cui_web_platform;

static void cui_web_set_clipboard(void *user, const char *utf8) {
    cui_web_platform *p = (cui_web_platform *)user;
    size_t n;
    if (!p || !utf8) return;
    n = strlen(utf8);
    if (n + 1 > p->clip_out_cap) {
        char *grown = (char *)realloc(p->clip_out, n + 1);
        if (!grown) { p->clip_out_failed = 1; return; }
        p->clip_out = grown;
        p->clip_out_cap = n + 1;
    }
    memcpy(p->clip_out, utf8, n + 1);
    p->clip_out_pending = 1;
}

static const char *cui_web_get_clipboard(void *user) {
    cui_web_platform *p = (cui_web_platform *)user;
    return p && p->clip_in ? p->clip_in : "";
}

static void cui_web_set_cursor(void *user, cui_cursor cursor) {
    cui_web_platform *p = (cui_web_platform *)user;
    if (!p || p->cursor == (int)cursor) return;
    p->cursor = (int)cursor;
    p->cursor_pending = 1;
}

static void cui_web_set_text_input_rect(void *user, cui_rect caret) {
    cui_web_platform *p = (cui_web_platform *)user;
    if (!p) return;
    if (p->caret.x == caret.x && p->caret.y == caret.y && p->caret.w == caret.w && p->caret.h == caret.h) return;
    p->caret = caret;
    p->caret_pending = 1;
}

/* Installs the hooks on `ui` (copied by value; `p` must outlive the context). */
static inline void cui_web_platform_install(cui_ctx *ui, cui_web_platform *p) {
    cui_platform_iface iface;
    memset(&iface, 0, sizeof iface);
    iface.user = p;
    iface.set_clipboard = cui_web_set_clipboard;
    iface.get_clipboard = cui_web_get_clipboard;
    iface.set_cursor = cui_web_set_cursor;
    iface.set_text_input_rect = cui_web_set_text_input_rect;
    cui_set_platform(ui, &iface);
}

/* Releases what the hooks allocated; idempotent, never allocates. */
static inline void cui_web_platform_release(cui_web_platform *p) {
    if (!p) return;
    free(p->clip_out);
    p->clip_out = NULL;
    p->clip_out_cap = 0;
    p->clip_out_pending = 0;
    p->clip_in = NULL;
}

/* A copy of `dd` whose clear colour is fully transparent (overlay surfaces) or
 * fully opaque (every other surface, whatever the theme's alpha: P2D-10). */
static inline void cui_web_draw_data_copy(cui_draw_data *out, const cui_draw_data *dd, bool overlay) {
    *out = *dd;
    if (overlay) {
        out->clear_color.r = 0; out->clear_color.g = 0; out->clear_color.b = 0; out->clear_color.a = 0;
    } else {
        out->clear_color.a = 255;
    }
}

/* Straight-alpha copy of the rectangle (x, y, w, h) of the premultiplied RGBA
 * image `src` into `dst` (both `width` pixels wide). `src` is not modified. */
static inline void cui_web_unpremultiply_rect(unsigned char *dst, const unsigned char *src, int width,
                                              int x, int y, int w, int h) {
    int row, col;
    for (row = y; row < y + h; row++) {
        const unsigned char *s = src + ((size_t)row * (size_t)width + (size_t)x) * 4;
        unsigned char *d = dst + ((size_t)row * (size_t)width + (size_t)x) * 4;
        for (col = 0; col < w; col++, s += 4, d += 4) {
            unsigned a = s[3];
            if (a == 255) {
                d[0] = s[0]; d[1] = s[1]; d[2] = s[2]; d[3] = 255;
            } else if (a == 0) {
                d[0] = 0; d[1] = 0; d[2] = 0; d[3] = 0;
            } else {
                d[0] = (unsigned char)((s[0] * 255u + a / 2) / a);
                d[1] = (unsigned char)((s[1] * 255u + a / 2) / a);
                d[2] = (unsigned char)((s[2] * 255u + a / 2) / a);
                d[3] = (unsigned char)a;
            }
        }
    }
}

/* Reverses the row order of a top-down/bottom-up RGBA image in place. */
static inline void cui_web_flip_rows(unsigned char *px, int width, int height) {
    size_t row = (size_t)width * 4;
    int y;
    for (y = 0; y < height / 2; y++) {
        unsigned char *a = px + (size_t)y * row;
        unsigned char *b = px + (size_t)(height - 1 - y) * row;
        size_t i;
        for (i = 0; i < row; i++) { unsigned char t = a[i]; a[i] = b[i]; b[i] = t; }
    }
}

/* Draw command `i` of `dd` as a WebGL draw: the scissor box in framebuffer
 * coordinates (bottom-left origin) of a `fb_height`-pixel tall viewport whose
 * lower-left corner is (`ox`, `oy`), the byte offset and count of its indices,
 * and its texture. Returns 0 for a command that draws nothing (as
 * cui_gl_render skips it) or that indexes outside the index buffer. */
static inline int cui_web_draw_cmd(const cui_draw_data *dd, int i, int fb_height, int ox, int oy,
                                   int *sx, int *sy, int *sw, int *sh, int *offset, int *count, uintptr_t *tex) {
    const cui_draw_cmd *c = &dd->commands[i];
    int x0, y0, x1, y1;
    if (!c->index_count) return 0;
    if (c->index_offset > (uint32_t)dd->index_count || c->index_count > (uint32_t)dd->index_count - c->index_offset) return 0;
    x0 = (int)floorf(c->clip.x); y0 = (int)floorf(c->clip.y);
    x1 = (int)ceilf(c->clip.x + c->clip.w); y1 = (int)ceilf(c->clip.y + c->clip.h);
    if (x1 <= x0 || y1 <= y0) return 0;
    *sx = ox + x0;
    *sy = oy + fb_height - y1;
    *sw = x1 - x0;
    *sh = y1 - y0;
    *offset = (int)(c->index_offset * 4u);
    *count = (int)c->index_count;
    *tex = c->texture ? c->texture : dd->font_atlas;
    return 1;
}

#endif
