# Linux window backends

On Linux and the BSDs, titan-cui's default `linux` provider always includes the headless backend and can include Wayland and X11 when their build prerequisites are available, choosing one when the window opens. A compatible Unix static executable can therefore open on each included backend without linking the window systems' libraries, loading them on demand instead, so it also starts where they are not installed. This page explains how that works and what it costs. [Install and build](../how-to/install-and-build.md) covers the knobs.

## Why not one backend per build

CUI upstream builds one backend per library: `-DCUI_PLATFORM=x11` links `libX11`, `-DCUI_PLATFORM=wayland` links `libwayland-client` and friends. That suits applications that ship separate packages per desktop. A Titan program is often one executable, sometimes built with its Titan providers linked in (`--static`), so the choice belongs at run time. A program linked against `libwayland-client.so.0` also fails to start on a server without Wayland libraries, even when it only wants the headless backend for screenshots. titan-cui follows the pattern of SDL and GLFW instead: compiled-in backends open the window systems' libraries with `dlopen` when a backend is tried.

The single-backend providers remain available (`CUI_PLATFORM=x11`, `wayland`, `headless`) for anyone who wants the upstream shape. The `linux` provider is the default.

## How a backend is chosen

When `cui.app.create` runs, CUI's dispatcher (`cui_platform_multi.c`, from the vendored `mascarenhas/CUI` fork; see `vendor/cui/VENDOR.md`) picks the backend:

1. An explicit non-`"auto"` `create{ backend = ... }` option wins, then a non-`"auto"` `CUI_BACKEND`. If the named backend cannot open a window, `create` raises with the reason (for example `wayland: no compositor to connect to`). No other backend is tried: a program that asks for Wayland gets Wayland or an error.
2. Otherwise (unset, empty, or `"auto"`), automatic mode considers only compiled, environment-indicated displays before headless: Wayland when `WAYLAND_DISPLAY` is set or `$XDG_RUNTIME_DIR/wayland-0` exists, then X11 when `DISPLAY` is set, then headless. The first that opens a window wins. Failed attempts are reported once per reason on stderr, for example `cui: Wayland unavailable (wayland: cannot load libwayland-client.so.0); trying X11`. `CUI_QUIET=1` silences these lines.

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

The `linux` provider declares `libdl`, `libm`, and `libpthread` as its link inputs (in addition to Titan and application dependencies). The provider records these with `titanc --export-lib`, so `titanc --static` links them without `-l` flags. `make audit-linux` checks the guarantee:

- No object in the archive refers to a window-system function except through the tables, and none refers to window-system data.
- Each table lists exactly the functions its backend calls, and the installed library defines every one of them.
- The provider and the `hello-cui` example, dynamic and `--static`, need no library that the same programs built on the headless provider do not need, apart from `libdl`, `libm`, and `libpthread`. No window-system symbol is undefined in them, nor in any other example already built dynamically.
- One `--static` program, built without `-l` flags, is exercised on the compiled backends whose test runners are available (Xvfb for X11, cage for Wayland, and headless).

`make c-test` runs the choosing cases:
- auto picks X11 under Xvfb and Wayland under cage;
- a dead `WAYLAND_DISPLAY` falls back to X11 with the notice, and fifty create/close rounds leave the descriptor count unchanged and check that RSS growth stays below 8 MiB;
- a named backend without a display fails with its reason, after which headless opens;
- no display means headless;
- the system theme applies after a fallback and on reopen;
- B7 hides Wayland libraries in a mount namespace when available, and uses a simulated load failure otherwise, so auto picks X11 and reports `cannot load libwayland-client.so.0`.

## Costs and limits

- Every included backend is compiled into the `linux` provider and kept by the linker, because the choice happens at run time, so a multi-backend binary is larger than a headless-only build.
- Upstream CMake requires X11 or Wayland for `CUI_VULKAN`; the `titan-cui` rock does not enable it.
- The build needs the headers of each backend it compiles (Xlib; wayland-client, wayland-cursor, wayland-egl, xkbcommon, wayland-protocols and wayland-scanner). A backend whose headers are missing is left out with a message, and `CUI_REQUIRE_BACKENDS=wayland,x11` turns that into an error.
- Wayland's OpenGL path depends on the compositor's EGL support and is not exercised by the headless cage compositor used in tests, which presents in software.
