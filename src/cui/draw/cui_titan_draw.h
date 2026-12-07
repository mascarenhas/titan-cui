/* Private, types-only header of the cui.draw Titan module (titan-cui).
 * Paint closures record operations into a frame-arena list; a Titan
 * `local foreign function` replays them inside cui_end_frame. No code here. */
#ifndef CUI_TITAN_DRAW_H
#define CUI_TITAN_DRAW_H

#include <stdint.h>
#include "cui/cui.h"

enum {
    CUI_TITAN_OP_RECT = 1,
    CUI_TITAN_OP_RECT_BORDER,
    CUI_TITAN_OP_RECT_GRADIENT,
    CUI_TITAN_OP_SHADOW,
    CUI_TITAN_OP_LINE,
    CUI_TITAN_OP_POLYLINE,
    CUI_TITAN_OP_POLYGON,
    CUI_TITAN_OP_CIRCLE,
    CUI_TITAN_OP_ARC,
    CUI_TITAN_OP_TEXT,
    CUI_TITAN_OP_ICON,
    CUI_TITAN_OP_EMOJI,
    CUI_TITAN_OP_IMAGE,
    CUI_TITAN_OP_PUSH_CLIP,
    CUI_TITAN_OP_POP_CLIP
};

typedef struct cui_titan_draw_op {
    int32_t kind;          /* CUI_TITAN_OP_* */
    int32_t i0;            /* font role; point count; closed flag (polyline: i1) */
    int32_t i1;            /* text length; polyline closed */
    int32_t translated;    /* points already moved to window coordinates */
    float f[10];           /* geometry in canvas-local points, radii, sizes, angles, uv */
    cui_color c0, c1;      /* fill / top / tint, border / bottom */
    void *p;               /* frame-arena text bytes or cui_vec2 points */
    cui_texture tex;       /* image texture */
} cui_titan_draw_op;

typedef struct cui_titan_draw_list {
    cui_titan_draw_op *ops;   /* frame arena */
    int32_t count, cap;
    float w, h;               /* canvas size the paint function saw */
} cui_titan_draw_list;

typedef struct cui_titan_canvas_user {
    cui_titan_draw_list *list;
} cui_titan_canvas_user;

#endif
