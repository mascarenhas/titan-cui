/* titan-cui browser presenter: private C declarations of module `cui` (browser only).
 *
 * Only what the Titan side cannot state itself: the layout checks the WebGL2
 * presenter's attribute offsets rely on, and the two C structs it shares with
 * CUI through `void *user` pointers. All logic (the platform hooks, pixel
 * conversion, command and scissor arithmetic) is Titan, in the browser
 * contributors of folder module `cui`. Nothing here is reachable from a public
 * signature (invariant H). */
#ifndef TITAN_CUI_WEB_PLATFORM_H
#define TITAN_CUI_WEB_PLATFORM_H

#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>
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

/* The user pointer of the App's platform iface (web_platform.browser.titan):
 * what CUI asked of the platform during a frame, applied by the App after it. */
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

#endif
