# Linux window backends

On Linux and the BSDs, titan-cui's `cui` provider holds three window backends, Wayland, X11 and headless, and a program chooses one when it opens its window. A program built once, even `--static`, therefore runs on a Wayland desktop, on an X11 one and on a machine with no display at all. It links none of the window systems' libraries, so it also starts where they are not installed. This page explains how that works and what it costs. [Install and build](../how-to/install-and-build.md) covers the knobs.

## Why not one backend per build

CUI upstream builds one backend per library: `-DCUI_PLATFORM=x11` links `libX11`, `-DCUI_PLATFORM=wayland` links `libwayland-client` and friends. That suits applications that ship separate packages per desktop. A Titan program is often one executable, sometimes fully static, so the choice belongs at run time. A program linked against `libwayland-client.so.0` also fails to start on a server without Wayland libraries, even when it only wants the headless backend for screenshots. titan-cui follows the pattern of SDL and GLFW instead: all backends compiled in, the window systems' libraries opened with `dlopen` when a backend is tried.

The single-backend providers remain available (`CUI_PLATFORM=x11`, `wayland`, `headless`) for anyone who wants the upstream shape. The `linux` provider is the default.

## How a backend is chosen

When `cui.app.create` runs, CUI's dispatcher (`cui_platform_multi.c`, from `patches/0004-linux-runtime-backends.patch`) picks the backend:

1. `create{ backend = ... }`, then `CUI_BACKEND`, name one backend. If it cannot open a window, `create` raises with the reason (for example `wayland: no compositor to connect to`). No other backend is tried: a program that asks for Wayland gets Wayland or an error.
2. Otherwise CUI tries, in order, Wayland when `WAYLAND_DISPLAY` is set or `$XDG_RUNTIME_DIR/wayland-0` exists, X11 when `DISPLAY` is set, and headless. The first that opens a window wins. A backend passed over is reported once per process on stderr, for example `cui: Wayland unavailable (wayland: cannot load libwayland-client.so.0); trying X11`. `CUI_QUIET=1` silences these lines.

Each try runs in two steps:
- The backend's *probe* loads its libraries.
- Its *init* opens the display connection and the window.

A failed init leaves nothing behind (no connection, no window, no keymap), so the next backend starts clean. The chosen backend serves the app until it closes. The next `create` chooses again, so a program that closes its window and opens another picks up a compositor that started in between.

`follow_system_theme` asks the chosen backend for the system's dark or light preference once the window is open, since before that there is no backend to ask. `CUI_THEME` still overrides it.

## How the libraries are loaded

Each backend has a table of the functions it calls (`cui_dynsym_x11.h`, `cui_dynsym_wayland.h`), filled from the library with `dlsym`. Including that header after the system headers turns every call into a call through the table, including calls inside Xlib's macros and the inline request functions Wayland's protocol headers define. The backend source code is otherwise unchanged from upstream.

| Backend | Opened when tried | Opened for OpenGL only |
| --- | --- | --- |
| Wayland | `libwayland-client.so.0` (1.20 or newer), `libwayland-cursor.so.0`, `libxkbcommon.so.0` | `libwayland-egl.so.1`, `libEGL.so.1` |
| X11 | `libX11.so.6` | `libGL.so.1` |
| headless | nothing | — |

The window systems' libraries are opened by their stable sonames with `RTLD_NOW | RTLD_LOCAL` and are never closed: libX11 and libwayland install handlers and per-thread state that must outlive any one window. `libEGL.so.1` and `libGL.so.1` are loaded by CUI's own OpenGL code, as in every build. When an OpenGL library is missing, the window draws with CUI's software renderer.

Wayland needs one more step. Protocol requests refer to the core interface descriptions (`wl_surface_interface`, `wl_seat_interface`, and so on), which are *data* exported by `libwayland-client`. A reference to data cannot go through a function table. Linked as is, those references would add `libwayland-client` back as a dependency. The build therefore generates its own copies of the core interfaces from the `wayland.xml` installed beside `wayland-scanner`, and compiles every Wayland file with a header (`cui_wl_rename.h`, generated from the same file) that gives them private names. libwayland matches interfaces by name string, not by address, so the copies are interchangeable with the library's, and they never clash with a libwayland another part of the process loaded.

## What a program links

A program built on the `linux` provider needs `libdl`, `libm` and the thread library from the system, on top of what any Titan program needs. On current glibc these all live in `libc` anyway. The provider records these with `titanc --export-lib`, so `titanc --static` links them without `-l` flags. `make audit-linux` checks the guarantee:

- No object in the archive refers to a window-system function except through the tables, and none refers to window-system data.
- Each table lists exactly the functions its backend calls, and the installed library defines every one of them.
- The provider and the examples, dynamic and `--static`, need no library that the same programs built on the headless provider do not need, apart from `libdl`, `libm` and `libpthread`. No window-system symbol is undefined in them.
- One `--static` program, built without `-l` flags, opens its window on X11 (Xvfb), Wayland (cage) and headless.

`make c-test` runs the choosing cases:
- auto picks X11 under Xvfb and Wayland under cage;
- a dead `WAYLAND_DISPLAY` falls back to X11 with the notice, and fifty create/close rounds keep descriptors and memory flat;
- a named backend without a display fails with its reason, after which headless opens;
- no display means headless;
- the system theme applies after a fallback and on reopen;
- with the Wayland libraries hidden in a mount namespace, auto picks X11 and reports `cannot load libwayland-client.so.0`.

## Costs and limits

- Every backend is compiled into every Linux program, and the linker keeps them all, because the choice happens at run time. Measured on x86-64 with gcc in the production profile: the archive's code is 84 KB larger than a headless-only build's (67 KB larger than an X11-only one), with 8 KB more data. A `--static` hello-cui grows by about 230 KB on disk, debug line tables included.
- The Vulkan renderer (`CUI_VULKAN`) needs a single-backend build: it is tied to one window system at build time.
- The build needs the headers of each backend it compiles (Xlib; wayland-client, wayland-cursor, wayland-egl, xkbcommon, wayland-protocols and wayland-scanner). A backend whose headers are missing is left out with a message, and `CUI_REQUIRE_BACKENDS=wayland,x11` turns that into an error.
- Wayland's OpenGL path depends on the compositor's EGL support and is not exercised by the headless cage compositor used in tests, which presents in software.
