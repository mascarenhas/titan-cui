/* Choosing the window backend at run time (patches/0004-linux-runtime-backends): one program
 * built against libcui-linux, run by `scripts/build_cui.lua c-test` in each environment of
 * the B cases (design §6.5), which say what it must find:
 *
 *   backend_test expect NAME [CYCLES [WHY]]
 *                                       auto picks NAME; a frame draws and reads back; with
 *                                       CYCLES, that many create/destroy rounds leave the open
 *                                       descriptors and the memory where they were; with WHY,
 *                                       cui_app_last_error names why a backend before NAME was
 *                                       passed over
 *   backend_test refuse NAME WORD       desc.backend = NAME fails, cui_app_last_error says WORD;
 *                                       then "headless" opens
 *   backend_test theme                  follow_system_theme with GTK_THEME=...dark: the app is
 *                                       dark after the backend is chosen, and again on reopen
 *
 * Linked with -Wl,--wrap=dlopen: CUI_TEST_DLOPEN_DENY (comma-separated sonames) makes those
 * fail to load, standing in for a system without them where a mount namespace cannot hide
 * them (B7).
 *
 * Prints "ok ..." or "FAIL ..." lines; exits with the number of failures. Built only for the
 * linux platform. */
#include <cui/cui_app.h>

#include <dirent.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <unistd.h>

void *__real_dlopen(const char *file, int mode);
void *__wrap_dlopen(const char *file, int mode);
void *__wrap_dlopen(const char *file, int mode) {
    const char *deny = getenv("CUI_TEST_DLOPEN_DENY");
    size_t n = file ? strlen(file) : 0;
    for (const char *p = deny; p && *p && n;) {
        const char *end = strchr(p, ',');
        size_t len = end ? (size_t)(end - p) : strlen(p);
        if (len == n && !strncmp(p, file, n)) return NULL;
        p = end ? end + 1 : p + len;
    }
    return __real_dlopen(file, mode);
}

static int failures;

/* AddressSanitizer keeps freed memory in quarantine, so resident memory says nothing under it;
 * its leak check at exit speaks instead. */
#if defined(__SANITIZE_ADDRESS__)
#define CUI_TEST_ASAN 1
#elif defined(__has_feature)
#if __has_feature(address_sanitizer)
#define CUI_TEST_ASAN 1
#endif
#endif

static void check(bool ok, const char *what, const char *detail) {
    printf("%s %s%s%s\n", ok ? "ok" : "FAIL", what, detail ? ": " : "", detail ? detail : "");
    fflush(stdout);
    if (!ok) failures++;
}

static cui_app *open_app(const char *backend, bool follow_theme) {
    return cui_app_create(&(cui_app_desc){
        .title = "backend test", .width = 160, .height = 100, .hidden = true,
        .renderer = CUI_RENDERER_SOFTWARE, .backend = backend, .follow_system_theme = follow_theme,
    });
}

/* One frame of a solid color, read back. */
static bool draws(cui_app *app) {
    cui_color color = { 20, 160, 90, 255 };
    if (!cui_app_frame(app)) return false;
    cui_ctx *ui = cui_app_ui(app);
    cui_vec2 size = cui_viewport_size(ui);
    cui_draw_rect(ui, (cui_rect){ -2, -2, size.x + 4, size.y + 4 }, (cui_corners){ 0 }, color);
    if (!cui_app_frame_present(app)) return false;
    const cui_draw_data *dd = cui_get_draw_data(ui);
    int w = dd->width_px, h = dd->height_px;
    unsigned char *px = w > 0 && h > 0 ? calloc((size_t)w * h, 4) : NULL;
    bool ok = px && cui_app_screenshot(app, px, w, h) && px[0] == color.r && px[1] == color.g && px[2] == color.b;
    free(px);
    return ok;
}

static int open_fds(void) {
    int n = 0;
    DIR *d = opendir("/proc/self/fd");
    if (!d) return -1;
    for (struct dirent *e; (e = readdir(d));) if (e->d_name[0] != '.') n++;
    closedir(d);
    return n - 1;   /* (the directory's own) */
}

static long resident_kb(void) {
    long pages = 0, rss = 0;
    FILE *f = fopen("/proc/self/statm", "r");
    if (!f) return -1;
    if (fscanf(f, "%ld %ld", &pages, &rss) != 2) rss = -1;
    fclose(f);
    return rss < 0 ? -1 : rss * (sysconf(_SC_PAGESIZE) / 1024);
}

static void expect(const char *name, int cycles, const char *why) {
    char detail[300];
    cui_app *app = open_app(NULL, false);
    snprintf(detail, sizeof detail, "got %s%s%s", app ? cui_app_backend(app) : "no app", app ? "" : ": ", app ? "" : cui_app_last_error());
    check(app && !strcmp(cui_app_backend(app), name), "auto chooses the expected backend", detail);
    if (!app) return;
    if (why) {
        snprintf(detail, sizeof detail, "%s", cui_app_last_error());
        check(strstr(cui_app_last_error(), why) != NULL, "the backend before it was passed over for the expected reason", detail);
    }
    check(draws(app), "a frame draws and reads back", cui_app_backend(app));
    cui_app_destroy(app);
    if (cycles <= 0) return;
    /* one round first: what is loaded once (the libraries, fonts) stays */
    app = open_app(NULL, false);
    if (app) cui_app_destroy(app);
    int fds = open_fds();
    long rss = resident_kb();
    bool all = true;
    for (int i = 0; i < cycles && all; i++) {
        app = open_app(NULL, false);
        all = app && !strcmp(cui_app_backend(app), name);
        if (app) cui_app_destroy(app);
    }
    int fds_after = open_fds();
    long rss_after = resident_kb();
    snprintf(detail, sizeof detail, "%d rounds", cycles);
    check(all, "every round chooses the same backend", detail);
    snprintf(detail, sizeof detail, "%d before, %d after", fds, fds_after);
    check(fds == fds_after, "create/destroy rounds keep the open descriptors", detail);
    snprintf(detail, sizeof detail, "%ld kB before, %ld kB after", rss, rss_after);
#ifndef CUI_TEST_ASAN
    check(rss_after - rss < 8192, "create/destroy rounds keep the memory", detail);
#else
    printf("  (memory not compared under AddressSanitizer: %s)\n", detail);
#endif
}

static void refuse(const char *name, const char *word) {
    char detail[300];
    cui_app *app = open_app(name, false);
    snprintf(detail, sizeof detail, "%s", app ? cui_app_backend(app) : cui_app_last_error());
    bool named = false;   /* (the reason names the backend, in any case) */
    for (const char *e = cui_app_last_error(); *e && !named; e++) named = strncasecmp(e, word, strlen(word)) == 0;
    check(!app && named, "a backend asked for by name that cannot open fails", detail);
    if (app) cui_app_destroy(app);
    app = open_app("headless", false);
    check(app && !strcmp(cui_app_backend(app), "headless"), "then the headless backend opens", app ? NULL : cui_app_last_error());
    if (app) {
        check(draws(app), "and draws", NULL);
        cui_app_destroy(app);
    }
}

static void theme(void) {
    for (int round = 0; round < 2; round++) {
        cui_app *app = open_app(NULL, true);
        check(app != NULL, round ? "reopen chooses again" : "the app opens after a backend fails", app ? cui_app_backend(app) : cui_app_last_error());
        if (!app) return;
        check(cui_get_theme_mode(cui_app_ui(app)) == CUI_THEME_DARK, "the system's dark theme is applied after the backend is chosen", cui_app_backend(app));
        check(draws(app), "a frame draws", NULL);
        cui_app_destroy(app);
    }
}

int main(int argc, char **argv) {
    if (argc >= 3 && !strcmp(argv[1], "expect")) expect(argv[2], argc >= 4 ? atoi(argv[3]) : 0, argc >= 5 ? argv[4] : NULL);
    else if (argc >= 4 && !strcmp(argv[1], "refuse")) refuse(argv[2], argv[3]);
    else if (argc >= 2 && !strcmp(argv[1], "theme")) theme();
    else {
        fprintf(stderr, "usage: backend_test expect NAME [CYCLES [WHY]] | refuse NAME WORD | theme\n");
        return 2;
    }
    printf("%d failure(s)\n", failures);
    return failures;
}
