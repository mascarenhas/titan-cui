/* Headless backend: the whole app layer with no window system, for CI machines
 * without a display, build hosts and screenshots (CUI_SCREENSHOT). Select it with
 * -DCUI_PLATFORM=headless (Linux and the BSDs). Frames are drawn by the software
 * renderer into memory; cui_app_screenshot reads them back. No input ever arrives,
 * so waiting "for the next event" waits a short while instead of forever.
 *
 * File dialogs and opening URLs stay in cui_dialogs.c, as for the other backends. */
#include "cui_platform.h"
#include <errno.h>
#include <time.h>

#define CUI__HEADLESS_IDLE_WAIT 0.05   /* seconds: what a wait with no timeout sleeps */

typedef struct {
    int w, h;                   /* logical size */
    int x, y;                   /* the place set with cui_app_set_position */
    bool has_position;
    cui_window_state state;
    cui_window_state before_min;   /* the state a minimized window comes back in */
    float scale;
} cui__headless;

static cui__headless *cui__hl(cui_app *app) { return app->plat; }

double cui__plat_now(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (double)ts.tv_sec + (double)ts.tv_nsec * 1e-9;
}

const char *cui__plat_name(void) { return "headless"; }
int cui__plat_system_dark(void) { return -1; }

static float cui__headless_scale(void) {
    const char *env = getenv("CUI_SCALE");
    if (env) { float s = (float)atof(env); if (s > 0.25f && s < 8) return s; }
    return 1.0f;
}

bool cui__plat_init(cui_app *app) {
    cui__headless *h = calloc(1, sizeof *h);
    if (!h) return false;
    h->w = app->desc.width;
    h->h = app->desc.height;
    h->scale = cui__headless_scale();
    h->state = CUI_WINDOW_NORMAL;
    h->before_min = CUI_WINDOW_NORMAL;
    const cui_window_placement *pl = app->desc.placement;
    if (pl) {
        h->x = pl->x;
        h->y = pl->y;
        h->has_position = pl->has_position;
        if (pl->state == CUI_WINDOW_MAXIMIZED) h->state = CUI_WINDOW_MAXIMIZED;
    }
    app->plat = h;
    return true;
}

void cui__plat_show(cui_app *app) { (void)app; }

void cui__plat_shutdown(cui_app *app) {
    free(app->plat);
    app->plat = NULL;
}

/* There is no OpenGL: the shared loop falls back to the software renderer. */
bool cui__plat_gl_create(cui_app *app, bool vsync) { (void)app; (void)vsync; return false; }
void *cui__plat_gl_proc(const char *name) { (void)name; return NULL; }
void cui__plat_gl_swap(cui_app *app) { (void)app; }
void cui__plat_gl_release(cui_app *app) { (void)app; }
double cui__plat_refresh_hz(cui_app *app) { (void)app; return 60; }

/* The pixels stay in app->sw_pixels, where cui_app_screenshot finds them. */
void cui__plat_present(cui_app *app, const void *bgra, int w, int h, int stride) {
    (void)app; (void)bgra; (void)w; (void)h; (void)stride;
}

bool cui__plat_present_part(cui_app *app, const void *bgra, int w, int h, int stride, int x, int y, int pw, int ph) {
    (void)app; (void)bgra; (void)w; (void)h; (void)stride; (void)x; (void)y; (void)pw; (void)ph;
    return true;
}

void cui__plat_wait(cui_app *app, double timeout) {
    (void)app;
    if (timeout < 0) timeout = CUI__HEADLESS_IDLE_WAIT;   /* no event can come: do not wait forever */
    if (timeout <= 0) return;
    struct timespec ts;
    ts.tv_sec = (time_t)timeout;
    ts.tv_nsec = (long)((timeout - (double)ts.tv_sec) * 1e9);
    while (nanosleep(&ts, &ts) != 0 && errno == EINTR) {}   /* resume after a signal */
}

void cui__plat_metrics(cui_app *app, float *w, float *h, float *scale, int *fb_w, int *fb_h) {
    cui__headless *hl = cui__hl(app);
    float s = hl->scale;
    *w = (float)hl->w;
    *h = (float)hl->h;
    *scale = s;
    *fb_w = (int)(hl->w * s + 0.5f);
    *fb_h = (int)(hl->h * s + 0.5f);
}

void cui__plat_set_title(cui_app *app, const char *title) { (void)app; (void)title; }   /* kept in app->title */

void cui__plat_set_size(cui_app *app, int w, int h) {
    cui__headless *hl = cui__hl(app);
    if (w < app->desc.min_width) w = app->desc.min_width;
    if (h < app->desc.min_height) h = app->desc.min_height;
    hl->w = w;
    hl->h = h;
    cui_request_redraw(app->ui);
}

void *cui__plat_native(cui_app *app) { (void)app; return NULL; }

void cui__plat_maximize(cui_app *app) {
    cui__headless *hl = cui__hl(app);
    hl->state = CUI_WINDOW_MAXIMIZED;
}

void cui__plat_minimize(cui_app *app) {
    cui__headless *hl = cui__hl(app);
    if (hl->state != CUI_WINDOW_MINIMIZED) hl->before_min = hl->state;
    hl->state = CUI_WINDOW_MINIMIZED;
}

void cui__plat_restore(cui_app *app) {
    cui__headless *hl = cui__hl(app);
    hl->state = hl->state == CUI_WINDOW_MINIMIZED ? hl->before_min : CUI_WINDOW_NORMAL;
}

cui_window_state cui__plat_window_state(cui_app *app) { return cui__hl(app)->state; }

void cui__plat_set_position(cui_app *app, int x, int y) {
    cui__headless *hl = cui__hl(app);
    hl->x = x;
    hl->y = y;
    hl->has_position = true;
}

void cui__plat_placement(cui_app *app, cui_window_placement *out) {
    cui__headless *hl = cui__hl(app);
    out->x = hl->x;
    out->y = hl->y;
    out->width = hl->w;
    out->height = hl->h;
    out->has_position = hl->has_position;
    bool maximized = hl->state == CUI_WINDOW_MAXIMIZED ||
                     (hl->state == CUI_WINDOW_MINIMIZED && hl->before_min == CUI_WINDOW_MAXIMIZED);
    out->state = maximized ? CUI_WINDOW_MAXIMIZED : CUI_WINDOW_NORMAL;
}
