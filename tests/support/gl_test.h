/* Test-only OpenGL helpers for the GPU sharing suites (tests/gl_share_app_test.native.titan,
 * tests/hud_test.native.titan). Everything is resolved at run time: the test executable links
 * no OpenGL or EGL library.
 *
 *   gl_test_*:  draw into a texture through a framebuffer of our own, and leave dirty pixel
 *               store state behind, through any loader (a CUI context's own).
 *   gl_host_*:  a host that owns its OpenGL context without a window system (Mesa's
 *               surfaceless EGL platform, a pbuffer as the default framebuffer), and a loader
 *               that counts every call of every function it resolves. */
#ifndef CUI_TESTS_GL_TEST_H
#define CUI_TESTS_GL_TEST_H

#if !defined(_WIN32)
#include <dlfcn.h>
#endif
#include <stddef.h>
#include <stdlib.h>
#include <string.h>

typedef void *(*gl_test_loader)(const char *name);

/* ---- through any loader ---- */

typedef void (*gl_test_v_e)(unsigned);
typedef void (*gl_test_v_ei)(unsigned, int);
typedef void (*gl_test_v_eu)(unsigned, unsigned);
typedef void (*gl_test_v_iu)(int, unsigned *);
typedef void (*gl_test_v_icu)(int, const unsigned *);
typedef void (*gl_test_v_iiii)(int, int, int, int);
typedef void (*gl_test_v_ffff)(float, float, float, float);
typedef void (*gl_test_v_eeeui)(unsigned, unsigned, unsigned, unsigned, int);
typedef unsigned (*gl_test_u_e)(unsigned);
typedef unsigned char (*gl_test_b_u)(unsigned);

#define GL_TEST_FN(type, name) type name = (type)loader("gl" #name)

/* Fills texture `tex` (w x h) through a framebuffer of its own: GL rows 0 .. h/2 - 1 (the
 * bottom half of the picture) blue, the rest red, alpha 255. Leaves framebuffer 0 bound and the
 * scissor test off. Returns the framebuffer status (0x8CD5 when complete). */
static inline unsigned gl_test_paint_halves(gl_test_loader loader, unsigned tex, int w, int h) {
    GL_TEST_FN(gl_test_v_iu, GenFramebuffers);
    GL_TEST_FN(gl_test_v_icu, DeleteFramebuffers);
    GL_TEST_FN(gl_test_v_eu, BindFramebuffer);
    GL_TEST_FN(gl_test_v_eeeui, FramebufferTexture2D);
    GL_TEST_FN(gl_test_u_e, CheckFramebufferStatus);
    GL_TEST_FN(gl_test_v_iiii, Viewport);
    GL_TEST_FN(gl_test_v_iiii, Scissor);
    GL_TEST_FN(gl_test_v_e, Enable);
    GL_TEST_FN(gl_test_v_e, Disable);
    GL_TEST_FN(gl_test_v_ffff, ClearColor);
    GL_TEST_FN(gl_test_v_e, Clear);
    unsigned fbo = 0;
    GenFramebuffers(1, &fbo);
    BindFramebuffer(0x8D40 /* FRAMEBUFFER */, fbo);
    FramebufferTexture2D(0x8D40, 0x8CE0 /* COLOR_ATTACHMENT0 */, 0x0DE1 /* TEXTURE_2D */, tex, 0);
    unsigned status = CheckFramebufferStatus(0x8D40);
    Viewport(0, 0, w, h);
    Enable(0x0C11 /* SCISSOR_TEST */);
    Scissor(0, 0, w, h / 2);
    ClearColor(0.0f, 0.0f, 1.0f, 1.0f);
    Clear(0x4000 /* COLOR_BUFFER_BIT */);
    Scissor(0, h / 2, w, h - h / 2);
    ClearColor(1.0f, 0.0f, 0.0f, 1.0f);
    Clear(0x4000);
    Disable(0x0C11);
    BindFramebuffer(0x8D40, 0);
    DeleteFramebuffers(1, &fbo);
    return status;
}

/* What a careless renderer sharing the context leaves behind: a pixel pack and unpack buffer
 * bound, pack and unpack row lengths, skips and alignment that would make CUI read and write
 * outside its memory, and the scissor test on. Returns the buffer (delete it with
 * gl_test_clean). */
static inline unsigned gl_test_dirty(gl_test_loader loader) {
    GL_TEST_FN(gl_test_v_iu, GenBuffers);
    GL_TEST_FN(gl_test_v_eu, BindBuffer);
    GL_TEST_FN(gl_test_v_ei, PixelStorei);
    GL_TEST_FN(gl_test_v_e, Enable);
    GL_TEST_FN(gl_test_v_iiii, Scissor);
    unsigned buf = 0;
    GenBuffers(1, &buf);
    BindBuffer(0x88EB /* PIXEL_PACK_BUFFER */, buf);
    BindBuffer(0x88EC /* PIXEL_UNPACK_BUFFER */, buf);
    PixelStorei(0x0D02 /* PACK_ROW_LENGTH */, 4096);
    PixelStorei(0x0D03 /* PACK_SKIP_ROWS */, 64);
    PixelStorei(0x0D04 /* PACK_SKIP_PIXELS */, 64);
    PixelStorei(0x0D05 /* PACK_ALIGNMENT */, 8);
    PixelStorei(0x0CF3 /* UNPACK_SKIP_ROWS */, 64);
    PixelStorei(0x0CF4 /* UNPACK_SKIP_PIXELS */, 64);
    PixelStorei(0x0CF5 /* UNPACK_ALIGNMENT */, 8);
    Enable(0x0C11);
    Scissor(0, 0, 1, 1);
    return buf;
}

/* Unbinds and deletes the buffer gl_test_dirty made (the rest stays as CUI left it). */
static inline void gl_test_clean(gl_test_loader loader, unsigned buf) {
    GL_TEST_FN(gl_test_v_eu, BindBuffer);
    GL_TEST_FN(gl_test_v_icu, DeleteBuffers);
    BindBuffer(0x88EB, 0);
    BindBuffer(0x88EC, 0);
    DeleteBuffers(1, &buf);
}

/* 1 while `tex` names a texture (glIsTexture), 0 once it was deleted. */
static inline int gl_test_is_texture(gl_test_loader loader, unsigned tex) {
    GL_TEST_FN(gl_test_b_u, IsTexture);
    return IsTexture(tex) ? 1 : 0;
}

/* ---- a host-owned context (surfaceless EGL) ---- */

static void *(*gl_host_gpa)(const char *);
static long gl_host_count;

#if !defined(_WIN32)
static void *gl_host_egl, *gl_host_dpy, *gl_host_surf, *gl_host_ctx;

static inline const char *gl_host_open(int width, int height, int gles) {
    if (!gl_host_egl) gl_host_egl = dlopen("libEGL.so.1", RTLD_NOW | RTLD_LOCAL);
    if (!gl_host_egl) return "libEGL.so.1 not found";
    void *(*GetPlatformDisplay)(unsigned, void *, const long *) = (void *(*)(unsigned, void *, const long *))dlsym(gl_host_egl, "eglGetPlatformDisplay");
    unsigned (*Initialize)(void *, int *, int *) = (unsigned (*)(void *, int *, int *))dlsym(gl_host_egl, "eglInitialize");
    unsigned (*BindAPI)(unsigned) = (unsigned (*)(unsigned))dlsym(gl_host_egl, "eglBindAPI");
    unsigned (*ChooseConfig)(void *, const int *, void **, int, int *) = (unsigned (*)(void *, const int *, void **, int, int *))dlsym(gl_host_egl, "eglChooseConfig");
    void *(*CreatePbufferSurface)(void *, void *, const int *) = (void *(*)(void *, void *, const int *))dlsym(gl_host_egl, "eglCreatePbufferSurface");
    void *(*CreateContext)(void *, void *, void *, const int *) = (void *(*)(void *, void *, void *, const int *))dlsym(gl_host_egl, "eglCreateContext");
    unsigned (*MakeCurrent)(void *, void *, void *, void *) = (unsigned (*)(void *, void *, void *, void *))dlsym(gl_host_egl, "eglMakeCurrent");
    gl_host_gpa = (void *(*)(const char *))dlsym(gl_host_egl, "eglGetProcAddress");
    if (!GetPlatformDisplay || !Initialize || !BindAPI || !ChooseConfig || !CreatePbufferSurface || !CreateContext
        || !MakeCurrent || !gl_host_gpa) return "EGL 1.5 entry points missing";
    gl_host_dpy = GetPlatformDisplay(0x31DD /* EGL_PLATFORM_SURFACELESS_MESA */, NULL, NULL);
    if (!gl_host_dpy) return "no surfaceless EGL display";
    int major = 0, minor = 0;
    if (!Initialize(gl_host_dpy, &major, &minor)) return "eglInitialize failed";
    if (!BindAPI(gles ? 0x30A0 /* EGL_OPENGL_ES_API */ : 0x30A2 /* EGL_OPENGL_API */)) return "eglBindAPI failed";
    const int cfg_attrs[] = { 0x3033 /* SURFACE_TYPE */, 0x0001 /* PBUFFER_BIT */,
                              0x3040 /* RENDERABLE_TYPE */, gles ? 0x0040 /* ES3 */ : 0x0008 /* OPENGL */,
                              0x3024, 8, 0x3023, 8, 0x3022, 8, 0x3021, 8, 0x3038 /* NONE */ };
    void *cfg = NULL;
    int n = 0;
    if (!ChooseConfig(gl_host_dpy, cfg_attrs, &cfg, 1, &n) || n < 1) return "no EGL config";
    const int surf_attrs[] = { 0x3057 /* WIDTH */, width, 0x3056 /* HEIGHT */, height, 0x3038 };
    gl_host_surf = CreatePbufferSurface(gl_host_dpy, cfg, surf_attrs);
    if (!gl_host_surf) return "eglCreatePbufferSurface failed";
    const int core_attrs[] = { 0x3098 /* MAJOR */, 3, 0x30FB /* MINOR */, 3, 0x30FD /* PROFILE_MASK */, 1 /* CORE */, 0x3038 };
    const int es_attrs[] = { 0x3098, 3, 0x30FB, 0, 0x3038 };
    gl_host_ctx = CreateContext(gl_host_dpy, cfg, NULL, gles ? es_attrs : core_attrs);
    if (!gl_host_ctx) return "eglCreateContext failed";
    if (!MakeCurrent(gl_host_dpy, gl_host_surf, gl_host_surf, gl_host_ctx)) return "eglMakeCurrent failed";
    return NULL;
}

static inline void *gl_host_proc(const char *name) { return gl_host_gpa ? gl_host_gpa(name) : NULL; }

static inline void gl_host_release_current(void) {
    unsigned (*MakeCurrent)(void *, void *, void *, void *) = (unsigned (*)(void *, void *, void *, void *))dlsym(gl_host_egl, "eglMakeCurrent");
    MakeCurrent(gl_host_dpy, NULL, NULL, NULL);
}

static inline void gl_host_make_current(void) {
    unsigned (*MakeCurrent)(void *, void *, void *, void *) = (unsigned (*)(void *, void *, void *, void *))dlsym(gl_host_egl, "eglMakeCurrent");
    MakeCurrent(gl_host_dpy, gl_host_surf, gl_host_surf, gl_host_ctx);
}

/* Destroys the context and its surface (the display stays initialized for the next open). */
static inline void gl_host_close(void) {
    unsigned (*MakeCurrent)(void *, void *, void *, void *) = (unsigned (*)(void *, void *, void *, void *))dlsym(gl_host_egl, "eglMakeCurrent");
    unsigned (*DestroyContext)(void *, void *) = (unsigned (*)(void *, void *))dlsym(gl_host_egl, "eglDestroyContext");
    unsigned (*DestroySurface)(void *, void *) = (unsigned (*)(void *, void *))dlsym(gl_host_egl, "eglDestroySurface");
    MakeCurrent(gl_host_dpy, NULL, NULL, NULL);
    if (gl_host_ctx) DestroyContext(gl_host_dpy, gl_host_ctx);
    if (gl_host_surf) DestroySurface(gl_host_dpy, gl_host_surf);
    gl_host_ctx = gl_host_surf = NULL;
}
#else
static inline const char *gl_host_open(int width, int height, int gles) {
    (void)width;
    (void)height;
    (void)gles;
    return "surfaceless EGL is not available on Windows";
}
static inline void *gl_host_proc(const char *name) { return gl_host_gpa ? gl_host_gpa(name) : NULL; }
static inline void gl_host_release_current(void) {}
static inline void gl_host_make_current(void) {}
static inline void gl_host_close(void) {}
#endif

/* A sentinel error the host leaves pending (GL_INVALID_ENUM), and the flag read once. */
static inline void gl_host_raise_error(void) {
    void (*Enable)(unsigned) = (void (*)(unsigned))gl_host_proc("glEnable");
    Enable(0xFFFF);
}

static inline unsigned gl_host_take_error(void) {
    unsigned (*GetError)(void) = (unsigned (*)(void))gl_host_proc("glGetError");
    return GetError();
}

/* The pixel at (x, y) of the default framebuffer, y from the top, as 0xRRGGBBAA. */
static inline unsigned gl_host_pixel(int x, int y, int height) {
    void (*BindFramebuffer)(unsigned, unsigned) = (void (*)(unsigned, unsigned))gl_host_proc("glBindFramebuffer");
    void (*PixelStorei)(unsigned, int) = (void (*)(unsigned, int))gl_host_proc("glPixelStorei");
    void (*ReadPixels)(int, int, int, int, unsigned, unsigned, void *) = (void (*)(int, int, int, int, unsigned, unsigned, void *))gl_host_proc("glReadPixels");
    unsigned char p[4] = { 0, 0, 0, 0 };
    BindFramebuffer(0x8D40, 0);
    PixelStorei(0x0D05, 1);
    ReadPixels(x, height - 1 - y, 1, 1, 0x1908 /* RGBA */, 0x1401 /* UNSIGNED_BYTE */, p);
    return (unsigned)p[0] << 24 | (unsigned)p[1] << 16 | (unsigned)p[2] << 8 | p[3];
}

static inline void gl_host_clear(float r, float g, float b) {
    void (*ClearColor)(float, float, float, float) = (void (*)(float, float, float, float))gl_host_proc("glClearColor");
    void (*Clear)(unsigned) = (void (*)(unsigned))gl_host_proc("glClear");
    ClearColor(r, g, b, 1.0f);
    Clear(0x4000);
}

static inline long gl_host_calls(void) { return gl_host_count; }

/* The counting loader: every function CUI's OpenGL renderer resolves comes back wrapped, so
 * every call it makes through them is counted before it is made. */
#define GL_HOST_WRAP(ret, name, params, args) \
    static inline ret gl_host_w_##name params { \
        static ret (*real) params; \
        if (!real) real = (ret (*) params)gl_host_proc("gl" #name); \
        gl_host_count++; \
        return real args; \
    }
#define GL_HOST_WRAPV(name, params, args) \
    static inline void gl_host_w_##name params { \
        static void (*real) params; \
        if (!real) real = (void (*) params)gl_host_proc("gl" #name); \
        gl_host_count++; \
        real args; \
    }
GL_HOST_WRAPV(Enable, (unsigned a), (a))
GL_HOST_WRAPV(Disable, (unsigned a), (a))
GL_HOST_WRAPV(BlendFunc, (unsigned a, unsigned b), (a, b))
GL_HOST_WRAPV(BlendEquation, (unsigned a), (a))
GL_HOST_WRAPV(Viewport, (int a, int b, int c, int d), (a, b, c, d))
GL_HOST_WRAPV(Scissor, (int a, int b, int c, int d), (a, b, c, d))
GL_HOST_WRAPV(ClearColor, (float a, float b, float c, float d), (a, b, c, d))
GL_HOST_WRAPV(Clear, (unsigned a), (a))
GL_HOST_WRAPV(GenTextures, (int a, unsigned *b), (a, b))
GL_HOST_WRAPV(DeleteTextures, (int a, const unsigned *b), (a, b))
GL_HOST_WRAPV(BindTexture, (unsigned a, unsigned b), (a, b))
GL_HOST_WRAPV(TexParameteri, (unsigned a, unsigned b, int c), (a, b, c))
GL_HOST_WRAPV(TexImage2D, (unsigned a, int b, int c, int d, int e, int f, unsigned g, unsigned h, const void *i), (a, b, c, d, e, f, g, h, i))
GL_HOST_WRAPV(TexSubImage2D, (unsigned a, int b, int c, int d, int e, int f, unsigned g, unsigned h, const void *i), (a, b, c, d, e, f, g, h, i))
GL_HOST_WRAPV(PixelStorei, (unsigned a, int b), (a, b))
GL_HOST_WRAPV(ActiveTexture, (unsigned a), (a))
GL_HOST_WRAPV(DrawElements, (unsigned a, int b, unsigned c, const void *d), (a, b, c, d))
GL_HOST_WRAP(const unsigned char *, GetString, (unsigned a), (a))
GL_HOST_WRAPV(GenBuffers, (int a, unsigned *b), (a, b))
GL_HOST_WRAPV(DeleteBuffers, (int a, const unsigned *b), (a, b))
GL_HOST_WRAPV(BindBuffer, (unsigned a, unsigned b), (a, b))
GL_HOST_WRAPV(BufferData, (unsigned a, ptrdiff_t b, const void *c, unsigned d), (a, b, c, d))
GL_HOST_WRAPV(GenVertexArrays, (int a, unsigned *b), (a, b))
GL_HOST_WRAPV(DeleteVertexArrays, (int a, const unsigned *b), (a, b))
GL_HOST_WRAPV(BindVertexArray, (unsigned a), (a))
GL_HOST_WRAPV(EnableVertexAttribArray, (unsigned a), (a))
GL_HOST_WRAPV(VertexAttribPointer, (unsigned a, int b, unsigned c, unsigned char d, int e, const void *f), (a, b, c, d, e, f))
GL_HOST_WRAP(unsigned, CreateShader, (unsigned a), (a))
GL_HOST_WRAPV(ShaderSource, (unsigned a, int b, const char *const *c, const int *d), (a, b, c, d))
GL_HOST_WRAPV(CompileShader, (unsigned a), (a))
GL_HOST_WRAPV(GetShaderiv, (unsigned a, unsigned b, int *c), (a, b, c))
GL_HOST_WRAPV(GetShaderInfoLog, (unsigned a, int b, int *c, char *d), (a, b, c, d))
GL_HOST_WRAPV(DeleteShader, (unsigned a), (a))
GL_HOST_WRAP(unsigned, CreateProgram, (void), ())
GL_HOST_WRAPV(AttachShader, (unsigned a, unsigned b), (a, b))
GL_HOST_WRAPV(LinkProgram, (unsigned a), (a))
GL_HOST_WRAPV(GetProgramiv, (unsigned a, unsigned b, int *c), (a, b, c))
GL_HOST_WRAPV(GetProgramInfoLog, (unsigned a, int b, int *c, char *d), (a, b, c, d))
GL_HOST_WRAPV(DeleteProgram, (unsigned a), (a))
GL_HOST_WRAPV(UseProgram, (unsigned a), (a))
GL_HOST_WRAP(int, GetUniformLocation, (unsigned a, const char *b), (a, b))
GL_HOST_WRAPV(Uniform1i, (int a, int b), (a, b))
GL_HOST_WRAPV(Uniform2f, (int a, float b, float c), (a, b, c))
GL_HOST_WRAPV(BindAttribLocation, (unsigned a, unsigned b, const char *c), (a, b, c))
GL_HOST_WRAPV(ReadPixels, (int a, int b, int c, int d, unsigned e, unsigned f, void *g), (a, b, c, d, e, f, g))
GL_HOST_WRAPV(Finish, (void), ())
GL_HOST_WRAP(unsigned, GetError, (void), ())

/* Resolves through the host, wrapping every function in the list above; a name not in it
 * resolves to NULL, so a call the list misses fails loudly instead of going uncounted. */
static inline void *gl_host_counting_proc(const char *name) {
    void (*f)(void) = NULL;
#define GL_HOST_ENTRY(n) if (!strcmp(name, "gl" #n)) f = (void (*)(void))gl_host_w_##n
    GL_HOST_ENTRY(Enable); GL_HOST_ENTRY(Disable); GL_HOST_ENTRY(BlendFunc); GL_HOST_ENTRY(BlendEquation);
    GL_HOST_ENTRY(Viewport); GL_HOST_ENTRY(Scissor); GL_HOST_ENTRY(ClearColor); GL_HOST_ENTRY(Clear);
    GL_HOST_ENTRY(GenTextures); GL_HOST_ENTRY(DeleteTextures); GL_HOST_ENTRY(BindTexture);
    GL_HOST_ENTRY(TexParameteri); GL_HOST_ENTRY(TexImage2D); GL_HOST_ENTRY(TexSubImage2D);
    GL_HOST_ENTRY(PixelStorei); GL_HOST_ENTRY(ActiveTexture); GL_HOST_ENTRY(DrawElements);
    GL_HOST_ENTRY(GetString); GL_HOST_ENTRY(GenBuffers); GL_HOST_ENTRY(DeleteBuffers); GL_HOST_ENTRY(BindBuffer);
    GL_HOST_ENTRY(BufferData); GL_HOST_ENTRY(GenVertexArrays); GL_HOST_ENTRY(DeleteVertexArrays);
    GL_HOST_ENTRY(BindVertexArray); GL_HOST_ENTRY(EnableVertexAttribArray); GL_HOST_ENTRY(VertexAttribPointer);
    GL_HOST_ENTRY(CreateShader); GL_HOST_ENTRY(ShaderSource); GL_HOST_ENTRY(CompileShader);
    GL_HOST_ENTRY(GetShaderiv); GL_HOST_ENTRY(GetShaderInfoLog); GL_HOST_ENTRY(DeleteShader);
    GL_HOST_ENTRY(CreateProgram); GL_HOST_ENTRY(AttachShader); GL_HOST_ENTRY(LinkProgram);
    GL_HOST_ENTRY(GetProgramiv); GL_HOST_ENTRY(GetProgramInfoLog); GL_HOST_ENTRY(DeleteProgram);
    GL_HOST_ENTRY(UseProgram); GL_HOST_ENTRY(GetUniformLocation); GL_HOST_ENTRY(Uniform1i);
    GL_HOST_ENTRY(Uniform2f); GL_HOST_ENTRY(BindAttribLocation); GL_HOST_ENTRY(ReadPixels); GL_HOST_ENTRY(Finish);
    GL_HOST_ENTRY(GetError);
#undef GL_HOST_ENTRY
    void *p = NULL;
    if (f) memcpy(&p, &f, sizeof p);
    return p;
}

#endif
