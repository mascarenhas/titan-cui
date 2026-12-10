/* Waking and event-loop embedding of the CUI app layer (patches/0003-app-split-pump-and-wake).
 *
 * Built by `scripts/build_cui.lua c-test` against libcui-<platform>, once per backend:
 *   headless                    no display
 *   x11 (-DCUI_TEST_X11)        under Xvfb; a second X connection makes window events
 *   wayland (-DCUI_TEST_WAYLAND, linked with -Wl,--wrap for the libwayland read calls)
 *                               under a compositor (cage); counts every prepared read and
 *                               how it ended, and can make a flush or a read fail
 *
 * W9 asks for a wakeup during an idle wait, as another task of the host's would.
 * W8 closes the connection under the app (shutdown(2) on its descriptor): Xlib ends the
 * process when it reads a broken connection, so a regression there exits instead of reporting.
 *
 * Each case prints "ok <id> <what>" or "FAIL <id> <what>"; the exit status is the number of
 * failures. */
#include <cui/cui_app.h>
#include <cui/cui_render.h>

#include <errno.h>
#include <poll.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <time.h>

#ifdef CUI_TEST_X11
#include <X11/Xlib.h>
#endif

static int failures;

static void check(bool ok, const char *id, const char *what) {
    printf("%s %s %s\n", ok ? "ok" : "FAIL", id, what);
    fflush(stdout);
    if (!ok) failures++;
}

static double now(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (double)ts.tv_sec + (double)ts.tv_nsec * 1e-9;
}

static void sleep_s(double s) {
    struct timespec ts = { (time_t)s, (long)((s - (double)(time_t)s) * 1e9) };
    while (nanosleep(&ts, &ts) != 0 && errno == EINTR) {}
}

/* ---- libwayland, counted (Wayland build) ---- */

#ifdef CUI_TEST_WAYLAND
struct wl_display;
int __real_wl_display_prepare_read(struct wl_display *d);
int __real_wl_display_read_events(struct wl_display *d);
void __real_wl_display_cancel_read(struct wl_display *d);
int __real_wl_display_flush(struct wl_display *d);

static struct {
    long prepared, read, cancelled;   /* successful prepare_read calls, and how each ended */
    int open;                         /* prepared reads not yet ended */
    int max_open;
    bool flush_eagain;                /* the next flush says the socket is full */
    bool flush_broken;                /* the next flush fails for good */
    bool read_broken;                 /* the next read fails */
} wl;

int __wrap_wl_display_prepare_read(struct wl_display *d) {
    int r = __real_wl_display_prepare_read(d);
    if (r == 0) {
        wl.prepared++;
        if (++wl.open > wl.max_open) wl.max_open = wl.open;
    }
    return r;
}

int __wrap_wl_display_read_events(struct wl_display *d) {
    wl.read++;
    wl.open--;
    if (wl.read_broken) {
        wl.read_broken = false;
        __real_wl_display_cancel_read(d);   /* (ends the real read; the caller sees a failure) */
        errno = EPIPE;
        return -1;
    }
    return __real_wl_display_read_events(d);
}

void __wrap_wl_display_cancel_read(struct wl_display *d) {
    wl.cancelled++;
    wl.open--;
    __real_wl_display_cancel_read(d);
}

int __wrap_wl_display_flush(struct wl_display *d) {
    if (wl.flush_eagain) { wl.flush_eagain = false; errno = EAGAIN; return -1; }
    if (wl.flush_broken) { wl.flush_broken = false; errno = EPIPE; return -1; }
    return __real_wl_display_flush(d);
}

static bool balanced(void) { return wl.open == 0 && wl.prepared == wl.read + wl.cancelled && wl.max_open <= 1; }
#endif

/* ---- helpers ---- */

static cui_app *open_app(bool continuous) {
    cui_app *app = cui_app_create(&(cui_app_desc){
        .title = "wake test", .width = 200, .height = 120, .hidden = true,
        .renderer = CUI_RENDERER_SOFTWARE, .continuous = continuous,
    });
    if (!app) fprintf(stderr, "wake_test: no app: %s\n", cui_app_last_error());
    return app;
}

/* Frames until nothing animates and nothing is scheduled: the next wait is for input. Ends
 * after a present, with no frame open. */
static bool settle(cui_app *app) {
    cui_ctx *ui = cui_app_ui(app);
    for (int i = 0; i < 200; i++) {
        if (!cui_app_frame_present(app)) return false;
        if (i > 2 && !cui_needs_redraw(ui) && cui_next_wakeup(ui) < 0) return true;
        if (!cui_app_frame_wait(app, 0.02)) return false;
        cui_app_frame_begin(app);
    }
    return false;
}

static void one_frame(cui_app *app) {
    cui_app_frame_begin(app);
    cui_app_frame_present(app);
}

/* Runs the host's side of one wait: prepare, wait on the descriptor (poll(2)) or the time,
 * dispatch. Returns what dispatch said; *waited is how long the wait took. */
static int host_wait(cui_app *app, double limit, double *waited) {
    cui_app_poll p;
    double t0 = now();
    int st = cui_app_poll_prepare(app, &p);
    unsigned fired = 0;
    if (st == CUI_APP_POLL_WAIT) {
        double t = p.timeout < 0 || p.timeout > limit ? limit : p.timeout;
        struct pollfd pfd = { p.fd, (short)((p.events & CUI_APP_POLL_READABLE ? POLLIN : 0) | (p.events & CUI_APP_POLL_WRITABLE ? POLLOUT : 0)), 0 };
        int r = poll(&pfd, p.fd >= 0 ? 1 : 0, (int)(t * 1000.0 + 0.999));
        if (r > 0) {
            if (pfd.revents & POLLIN) fired |= CUI_APP_POLL_READABLE;
            if (pfd.revents & POLLOUT) fired |= CUI_APP_POLL_WRITABLE;
            if (pfd.revents & (POLLERR | POLLHUP)) fired |= CUI_APP_POLL_ERROR;
        }
    }
    if (st != CUI_APP_POLL_STOPPED) st = cui_app_poll_dispatch(app, fired);
    if (waited) *waited = now() - t0;
    return st;
}

/* ---- waking a blocking wait ---- */

struct wake_job { cui_app_waker *waker; double delay; int count; };

static void *wake_later(void *arg) {
    struct wake_job *job = arg;
    sleep_s(job->delay);
    for (int i = 0; i < job->count; i++) cui_app_waker_wake(job->waker);
    return NULL;
}

static void test_wakers(void) {
    cui_app *app = open_app(false);
    if (!app) { check(false, "W1", "an app opens"); return; }
    cui_app_waker *waker = cui_app_waker_acquire(app);
    check(waker != NULL, "W1", "the backend has a waker");
    if (!waker) { cui_app_destroy(app); return; }

    /* W1: a wake from another thread ends an idle wait */
    check(settle(app), "W1", "the app settles to idle");
    struct wake_job job = { waker, 0.05, 1 };
    pthread_t th;
    pthread_create(&th, NULL, wake_later, &job);
    double t0 = now();
    bool running = cui_app_frame_wait(app, 5.0);   /* (the cap is a watchdog) */
    double dt = now() - t0;
    pthread_join(th, NULL);
    printf("  W1 woken after %.1f ms\n", dt * 1000);
    check(running && dt >= 0.04 && dt < 0.05 + 0.15, "W1", "a producer thread's wake ends cui_app_frame_wait(app, -1) within 150 ms");
    one_frame(app);

    /* W2: many wakes from four threads become one, and the drain resets them */
    check(settle(app), "W2", "the app settles to idle");
    struct wake_job many = { waker, 0, 25000 };
    pthread_t ths[4];
    for (int i = 0; i < 4; i++) pthread_create(&ths[i], NULL, wake_later, &many);
    for (int i = 0; i < 4; i++) pthread_join(ths[i], NULL);
    t0 = now();
    cui_app_frame_wait(app, 5.0);
    dt = now() - t0;
    check(dt < 0.05, "W2", "100000 wakes before the wait end it at once");
    one_frame(app);
    check(settle(app), "W2", "the app settles to idle again");
    t0 = now();
    cui_app_frame_wait(app, 0.1);
    dt = now() - t0;
    printf("  W2 next idle wait %.1f ms\n", dt * 1000);
    check(dt >= 0.08, "W2", "the next wait is not ended by the drained wakes");
    one_frame(app);

    /* W3: a wake through a held reference after cui_app_destroy is harmless */
    cui_app_destroy(app);
    cui_app_waker_wake(waker);
    cui_app_waker_wake(waker);
    cui_app_waker_release(waker);
    check(true, "W3", "a wake through a held reference after destroy does nothing");

    /* cui_app_wake without a reference */
    app = open_app(false);
    if (!app) return;
    check(settle(app), "W1", "a new app settles");
    t0 = now();
    cui_app_wake(app);
    cui_app_frame_wait(app, 5.0);
    check(now() - t0 < 0.05, "W1", "cui_app_wake before the wait ends it at once");
    cui_app_destroy(app);
}

/* W4: the cap bounds each wait */
static void test_cap(void) {
    cui_app *app = open_app(true);
    if (!app) { check(false, "W4", "a continuous app opens"); return; }
    cui_app_frame_wait(app, -1);
    cui_app_frame_begin(app);
    double worst = 0;
    for (int i = 0; i < 20; i++) {
        cui_app_frame_present(app);
        double t0 = now();
        cui_app_frame_wait(app, 0.002);
        double dt = now() - t0;
        if (dt > worst) worst = dt;
        cui_app_frame_begin(app);
    }
    cui_app_frame_present(app);
    printf("  W4 longest paced wait %.1f ms\n", worst * 1000);
    check(worst <= 1.0 / 60 + 0.008, "W4", "a paced wait with a cap lasts at most one period");
    cui_app_destroy(app);

    app = open_app(false);
    if (!app) return;
    check(settle(app), "W4", "an idle app settles");
    double t0 = now();
    cui_app_frame_wait(app, 0.03);
    double dt = now() - t0;
    printf("  W4 idle wait with a 30 ms cap: %.1f ms\n", dt * 1000);
    check(dt >= 0.025 && dt < 0.03 + 0.03, "W4", "an idle wait ends at the cap");
    cui_app_destroy(app);
}

/* ---- the host's event loop ---- */

static void test_embedding(void) {
    cui_app *app = open_app(false);
    if (!app) { check(false, "W5", "an app opens"); return; }
    const char *backend = cui_app_backend(app);
    bool has_fd = strcmp(backend, "headless") != 0;
    check(cui_app_poll_supported(app), "W5", "the backend waits in the host's loop");
    check(settle(app), "W5", "the app settles to idle");

    cui_app_poll p;
    int st = cui_app_poll_prepare(app, &p);
    check(st == CUI_APP_POLL_WAIT && p.timeout < 0, "W5", "idle: prepare says WAIT with no time limit");
    check(has_fd ? p.fd >= 0 && p.events == CUI_APP_POLL_READABLE : p.fd == -1, "W5",
          has_fd ? "the connection's descriptor, for reading" : "headless: no descriptor (fd -1)");
    /* another call on the app cancels the prepared wait; a dispatch after it is harmless */
    cui_app_set_title(app, "retitled");
#ifdef CUI_TEST_WAYLAND
    check(balanced(), "W5", "the call on the app ended the prepared read");
#endif
    st = cui_app_poll_dispatch(app, 0);
    check(st != CUI_APP_POLL_STOPPED, "W5", "dispatch after a cancelled wait is harmless");
    if (st == CUI_APP_POLL_BEGIN) one_frame(app);
    check(settle(app), "W5", "the app settles again");
    st = cui_app_poll_prepare(app, &p);
    check(st == CUI_APP_POLL_WAIT, "W5", "the next prepare arms a new wait");
    /* a second prepare ends the first */
    st = cui_app_poll_prepare(app, &p);
    check(st == CUI_APP_POLL_WAIT, "W5", "a second prepare in a row");
    cui_app_poll_cancel(app);
    cui_app_poll_cancel(app);
#ifdef CUI_TEST_WAYLAND
    check(balanced(), "W5", "cancel ends the read, twice is harmless, never two reads at once");
#endif
    /* cancel and keep going: the app stays usable */
    one_frame(app);
    check(settle(app), "W5", "cancel and keep the app open");

    /* the host asks for a frame before the wait (wake before registration) */
    cui_request_redraw(cui_app_ui(app));
    double waited = 0;
    st = CUI_APP_POLL_WAIT;
    for (int i = 0; i < 5 && st == CUI_APP_POLL_WAIT; i++) st = host_wait(app, 1.0, &waited);
    check(st == CUI_APP_POLL_BEGIN && waited < 1.0 / 60 + 0.01, "W5", "a redraw asked for before the wait: the frame begins within a period");
    one_frame(app);

    /* ... and during it: an idle WAIT, then the host's own wake (dispatch with nothing fired) */
    check(settle(app), "W5", "settles");
    st = cui_app_poll_prepare(app, &p);
    check(st == CUI_APP_POLL_WAIT && p.timeout < 0, "W5", "idle WAIT");
    cui_request_redraw(cui_app_ui(app));
    st = cui_app_poll_dispatch(app, 0);
    for (int i = 0; i < 5 && st == CUI_APP_POLL_WAIT; i++) st = host_wait(app, 1.0, &waited);
    check(st == CUI_APP_POLL_BEGIN, "W5", "a redraw asked for during the wait begins the frame");
    one_frame(app);

    /* idle: nothing fired is not news */
    check(settle(app), "W6", "settles");
    st = cui_app_poll_prepare(app, &p);
    st = cui_app_poll_dispatch(app, 0);
    check(st == CUI_APP_POLL_WAIT, "W6", "a wait that ends with nothing fired does not begin an idle frame");
    st = host_wait(app, 0.05, &waited);
    check(st == CUI_APP_POLL_WAIT && waited >= 0.04, "W6", "the next wait waits again");

#ifdef CUI_TEST_X11
    /* W6: an event for the window ends the wait on its descriptor */
    Display *other = XOpenDisplay(NULL);
    Window win = (Window)(uintptr_t)cui_app_native_window(app);
    st = cui_app_poll_prepare(app, &p);
    XResizeWindow(other, win, 230, 150);
    XSync(other, False);
    struct pollfd pfd = { p.fd, POLLIN, 0 };
    int r = poll(&pfd, 1, 2000);
    check(st == CUI_APP_POLL_WAIT && r == 1, "W6", "a window event makes the descriptor readable");
    st = cui_app_poll_dispatch(app, CUI_APP_POLL_READABLE);
    check(st == CUI_APP_POLL_BEGIN, "W6", "dispatch takes the event in and begins the idle frame");
    one_frame(app);
    /* an event that arrived before prepare: BEGIN without waiting */
    check(settle(app), "W6", "settles");
    XResizeWindow(other, win, 240, 160);
    XSync(other, False);
    sleep_s(0.05);
    st = cui_app_poll_prepare(app, &p);
    if (st == CUI_APP_POLL_BEGIN) st = cui_app_poll_dispatch(app, 0);
    else if (st == CUI_APP_POLL_WAIT) st = cui_app_poll_dispatch(app, CUI_APP_POLL_READABLE);
    check(st == CUI_APP_POLL_BEGIN, "W6", "an event already sent begins the frame");
    one_frame(app);
    XCloseDisplay(other);
#endif

#ifdef CUI_TEST_WAYLAND
    /* the socket is full: wait to write as well, and a writable-only wake sends, never reads */
    check(settle(app), "W5", "settles");
    long reads = wl.read;
    wl.flush_eagain = true;
    st = cui_app_poll_prepare(app, &p);
    check(st == CUI_APP_POLL_WAIT && p.events == (CUI_APP_POLL_READABLE | CUI_APP_POLL_WRITABLE), "W5", "EAGAIN from flush: wait to write too");
    st = cui_app_poll_dispatch(app, CUI_APP_POLL_WRITABLE);
    check(st == CUI_APP_POLL_WAIT && wl.read == reads && balanced(), "W5", "writable alone: the read is cancelled, not read");
    /* a frame's feedback (buffer release, frame callback) is not news for an idle app */
    cui_app_frame_begin(app);
    cui_draw_rect(cui_app_ui(app), (cui_rect){ 0, 0, 50, 50 }, (cui_corners){ 0 }, (cui_color){ 200, 0, 0, 255 });
    cui_app_frame_present(app);
    check(settle(app), "W6", "settles after a picture");
    int begins = 0;
    for (int i = 0; i < 5; i++) if (host_wait(app, 0.05, NULL) == CUI_APP_POLL_BEGIN) begins++;
    check(begins == 0 && balanced(), "W6", "the compositor's frame feedback does not begin idle frames");
    /* a read that fails: the connection is gone, the read ended */
    st = cui_app_poll_prepare(app, &p);
    wl.read_broken = true;
    st = cui_app_poll_dispatch(app, CUI_APP_POLL_READABLE);
    check(st == CUI_APP_POLL_STOPPED && balanced(), "W5", "a failed read stops the app and ends the prepared read");
    cui_app_destroy(app);
    app = open_app(false);
    if (!app) return;
    check(settle(app), "W5", "settles");
    wl.flush_broken = true;
    st = cui_app_poll_prepare(app, &p);
    check(st == CUI_APP_POLL_STOPPED && balanced(), "W5", "a failed flush stops the app and cancels the prepared read");
    cui_app_destroy(app);
    app = open_app(false);
    if (!app) return;
    check(settle(app), "W5", "settles");
#endif

    /* the app stops while its descriptor is ready */
    st = cui_app_poll_prepare(app, &p);
    cui_app_quit(app);
    st = cui_app_poll_dispatch(app, CUI_APP_POLL_READABLE);
    check(st == CUI_APP_POLL_STOPPED, "W5", "stopped wins over a ready descriptor");
    st = cui_app_poll_prepare(app, &p);
    check(st == CUI_APP_POLL_STOPPED, "W5", "prepare after the stop says STOPPED");
#ifdef CUI_TEST_WAYLAND
    check(balanced(), "W5", "every prepared read ended in one read or one cancel");
    printf("  W5 prepared %ld, read %ld, cancelled %ld\n", wl.prepared, wl.read, wl.cancelled);
#endif
    cui_app_destroy(app);
}

/* W7: present + wait + begin is a frame */
static void test_split_frames(void) {
    cui_app *app = open_app(false);
    if (!app) { check(false, "W7", "an app opens"); return; }
    cui_color color = { 255, 0, 255, 255 };
    bool ok = cui_app_frame_present(app) && cui_app_frame_wait(app, 1.0);
    cui_app_frame_begin(app);
    cui_ctx *ui = cui_app_ui(app);
    cui_vec2 size = cui_viewport_size(ui);
    cui_draw_rect(ui, (cui_rect){ -2, -2, size.x + 4, size.y + 4 }, (cui_corners){ 0 }, color);
    ok = ok && cui_app_frame_present(app);
    const cui_draw_data *dd = cui_get_draw_data(ui);
    int w = dd->width_px, h = dd->height_px;
    unsigned char *px = w > 0 && h > 0 ? calloc((size_t)w * h, 4) : NULL;
    ok = ok && px && cui_app_screenshot(app, px, w, h);
    for (int i = 0; ok && i < w * h * 4; i += 4)
        if (px[i] != 255 || px[i + 1] != 0 || px[i + 2] != 255) ok = false;
    free(px);
    check(ok, "W7", "a frame from present + wait + begin draws as cui_app_frame's does");
    cui_app_quit(app);
    check(!cui_app_frame(app), "W7", "cui_app_frame after quit is false");
    cui_app_destroy(app);

    /* the backend can be named, and a wrong name fails cleanly */
    app = cui_app_create(&(cui_app_desc){ .hidden = true, .backend = "no-such-backend" });
    check(app == NULL && strstr(cui_app_last_error(), "no-such-backend") != NULL, "W7", "an unknown backend fails with cui_app_last_error naming it");
    if (app) cui_app_destroy(app);
}

/* W8: a connection that fails or hangs up ends the app, and nothing touches it again. Which
 * backend the app has decides the case (the linux build chooses at run time). */
static void test_lost(void) {
    cui_app *app = open_app(false);
    if (!app) { check(false, "W8", "an app opens"); return; }
    check(settle(app), "W8", "settles");
    char backend[32];
    snprintf(backend, sizeof backend, "%s:", cui_app_backend(app));
    cui_app_poll p;
    int st = cui_app_poll_prepare(app, &p);
    if (!strcmp(backend, "headless:")) {
        /* no connection to lose: an error bit without a descriptor changes nothing */
        st = cui_app_poll_dispatch(app, CUI_APP_POLL_ERROR);
        check(p.fd == -1 && st != CUI_APP_POLL_STOPPED, "W8", "headless: an error bit without a descriptor is ignored");
        cui_app_destroy(app);
        return;
    }
    /* the host's wait reports the hangup */
    check(st == CUI_APP_POLL_WAIT && p.fd >= 0, "W8", "a wait on the connection's descriptor");
    shutdown(p.fd, SHUT_RDWR);
    struct pollfd pfd = { p.fd, POLLIN, 0 };
    check(poll(&pfd, 1, 1000) == 1 && (pfd.revents & (POLLHUP | POLLERR)), "W8", "the descriptor reports the hangup");
    st = cui_app_poll_dispatch(app, CUI_APP_POLL_READABLE | CUI_APP_POLL_ERROR);
    check(st == CUI_APP_POLL_STOPPED, "W8", "dispatch of an error stops the app without reading the connection");
    check(strncmp(cui_app_last_error(), backend, strlen(backend)) == 0, "W8", "cui_app_last_error names the backend and why");
#ifdef CUI_TEST_WAYLAND
    check(balanced(), "W8", "the prepared read ended exactly once");
#endif
    cui_app_set_title(app, "after the loss");
    cui_app_set_size(app, 300, 200);
    cui_app_minimize(app);
    cui_app_restore(app);
    cui_app_maximize(app);
    cui_app_set_position(app, 10, 10);
    cui_window_placement place;
    check(cui_app_window_state(app) == CUI_WINDOW_NORMAL && !cui_app_placement(app, &place), "W8", "window calls after the loss do nothing");
    check(cui_app_poll_prepare(app, &p) == CUI_APP_POLL_STOPPED, "W8", "prepare after the loss says STOPPED");
    cui_app_frame_begin(app);
    check(!cui_app_frame_present(app), "W8", "a frame after the loss is not presented");
    unsigned char px[4];
    check(!cui_app_screenshot(app, px, 1, 1), "W8", "no screenshot after the loss");
    cui_app_destroy(app);
    check(true, "W8", "the app is destroyed without the connection");
    /* the blocking wait finds the connection closed */
    app = open_app(false);
    if (!app) { check(false, "W8", "a second app opens"); return; }
    check(settle(app), "W8", "settles");
    cui_app_poll_prepare(app, &p);
    int fd = p.fd;
    cui_app_poll_cancel(app);
    shutdown(fd, SHUT_RDWR);
    check(!cui_app_frame_wait(app, 1.0), "W8", "cui_app_frame_wait on a closed connection stops the app");
    check(strncmp(cui_app_last_error(), backend, strlen(backend)) == 0, "W8", "with the reason");
#ifdef CUI_TEST_WAYLAND
    check(balanced(), "W8", "no read was left prepared");
#endif
    cui_app_destroy(app);
    /* an OpenGL app: its renderer is abandoned with the connection, so neither cui_app_destroy
     * nor a renderer sharing the context (cui_gl_of is NULL for it) makes an OpenGL call */
    app = cui_app_create(&(cui_app_desc){
        .title = "wake test gl", .width = 200, .height = 120, .hidden = true,
        .renderer = CUI_RENDERER_OPENGL,
    });
    if (app && cui_gl_of(cui_app_ui(app))) {
        check(settle(app), "W8", "an OpenGL app settles");
        cui_app_poll_prepare(app, &p);
        fd = p.fd;
        cui_app_poll_cancel(app);
        shutdown(fd, SHUT_RDWR);
        check(!cui_app_frame_wait(app, 1.0), "W8", "the OpenGL app stops with its connection");
        check(cui_gl_of(cui_app_ui(app)) == NULL, "W8", "its OpenGL renderer is abandoned: no OpenGL call from then on");
    } else {
        check(true, "W8", "no OpenGL renderer here: the abandoned-renderer case is skipped");
    }
    if (app) cui_app_destroy(app);
    app = open_app(false);
    check(app && settle(app), "W8", "a new app on a new connection works");
    if (app) cui_app_destroy(app);
}

/* W9: a wakeup asked for during an idle wait (another task of the host's) moves the deadline
 * earlier; asking again does not push it later */
static void test_wakeup_during_wait(void) {
    cui_app *app = open_app(false);
    if (!app) { check(false, "W9", "an app opens"); return; }
    cui_ctx *ui = cui_app_ui(app);
    check(settle(app), "W9", "settles");
    cui_app_poll p;
    int st = cui_app_poll_prepare(app, &p);
    check(st == CUI_APP_POLL_WAIT && p.timeout < 0, "W9", "idle: no time limit");
    double t0 = now();
    cui_request_wakeup(ui, 0.1f);
    st = cui_app_poll_dispatch(app, 0);
    check(st == CUI_APP_POLL_WAIT, "W9", "the wakeup is not due yet: wait again");
    st = cui_app_poll_prepare(app, &p);
    check(st == CUI_APP_POLL_WAIT && p.timeout >= 0 && p.timeout <= 0.1 + 0.005, "W9", "the next prepare waits at most the wakeup");
    sleep_s(0.03);
    cui_request_wakeup(ui, 0.1f);   /* the same relative wakeup again: the deadline stays */
    st = cui_app_poll_dispatch(app, 0);
    st = cui_app_poll_prepare(app, &p);
    check(st == CUI_APP_POLL_WAIT && p.timeout <= 0.1 - 0.02, "W9", "asking again does not push the deadline later");
    double waited = 0;
    for (int i = 0; i < 20 && st != CUI_APP_POLL_BEGIN && st != CUI_APP_POLL_STOPPED; i++) st = host_wait(app, 0.5, NULL);
    waited = now() - t0;
    check(st == CUI_APP_POLL_BEGIN && waited >= 0.095 && waited < 0.3, "W9", "the frame begins at the wakeup");
    printf("  W9 began after %.3f s\n", waited);
    cui_app_destroy(app);
}

int main(void) {
    test_wakers();
    test_cap();
    test_embedding();
    test_split_frames();
    test_lost();
    test_wakeup_during_wait();
    printf("%d failure(s)\n", failures);
    return failures;
}
