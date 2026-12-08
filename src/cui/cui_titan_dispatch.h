/* Private, types-only header of the `cui` Titan module (titan-cui).
 * State-scope dispatch of CUI's synchronous C callbacks into Titan closures:
 * dispatch.titan publishes the Titan state around every C call that can call
 * back, and its `local foreign function` trampolines adopt it. No code here. */
#ifndef CUI_TITAN_DISPATCH_H
#define CUI_TITAN_DISPATCH_H

#include <stdint.h>
#include <titan/scope.h>
#include "cui/cui.h"

/* One per Context, owned by it (GC userdata that never moves). */
typedef struct cui_titan_dispatch {
    titan_scope_token token;   /* innermost live publication on this Context; zero when none */
    int64_t serial;            /* this Context's key in dispatch.titan's live registry (never reused) */
    int32_t depth;             /* live publications on this Context */
    int32_t refused;           /* trampoline refusals since the latch was last consumed */
    int64_t first_live_texture; /* texture ids below this were made before the renderer's last
                                   context loss (browser WebGL); 0 = none lost, always 0 natively */
} cui_titan_dispatch;

/* One per C registration (CUI copies it, or it lives in the frame arena). */
typedef struct cui_titan_cb_user {
    cui_titan_dispatch *dispatch;
    int32_t slot[2];           /* 1-based indices into the Context's per-frame closure lists; 0 = none */
    int64_t generation;        /* Context frame generation at registration */
} cui_titan_cb_user;

#endif
