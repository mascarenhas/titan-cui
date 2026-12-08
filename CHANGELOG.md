# Changelog

## 0.1.0 (unreleased)

First release of titan-cui: Titan bindings to [CUI](https://github.com/yappologistic/CUI)
1.5.0, an immediate-mode C99 GUI library.

- One `cui` provider with header-free modules: `cui`, `cui.app`, `cui.layout`,
  `cui.theme`, `cui.draw`, `cui.icons`, `cui.controls`, `cui.inputs`,
  `cui.overlay`, the native-only `cui.files` and the browser-only `cui.web`.
  Applications never write `foreign import`. Requires Titan 0.6.5.
- Native windows on Linux and the BSDs from one provider holding Wayland, X11
  and a headless backend, chosen when the window opens (`backend` option,
  `CUI_BACKEND`, else the first that works); the window-system libraries are
  loaded at run time, so one `--static` program runs on all three. Cocoa on
  macOS, Win32 on Windows. `--static` builds need no extra linker flags.
- The browser: the companion rock `titan-cui-browser` runs the same programs
  in a web page with WebGL2 or CUI's software renderer on a Canvas 2D, with
  keyboard, IME and paste through a hidden textarea, generated host bindings
  in separate grant sets (confined panel, full page, capture, clipboard), and
  no animation frames while idle. `cui.web.attach_hud` draws CUI into a host
  page's own WebGL2 context.
- Paint functions, input hooks, input routes, chart axis labels, file lists
  and tree callbacks are Titan closures. A paint function draws at the end of
  the frame with the canvas's final size; an error raised in a callback is
  raised from the titan-cui call that ran it, with its original traceback.
- On X11, Wayland and headless an idle window waits inside the async
  scheduler: no CPU while idle, and timers, sockets and other Tasks run beside
  the interface. macOS and Windows use bounded polling; `App:wake_mode()`
  reports which.
- One open window per process: `app.create` raises `app.active` while another
  `App` is open (CUI keeps a single current window and OpenGL context).
  Offscreen contexts are unlimited.
- Builds with LuaRocks and Titan alone: no CMake; the native rock needs no
  WebAssembly toolchain.
- Vendored CUI patches, kept for upstream submission: a headless app backend;
  Lua and Titan syntax colors in the code block, code editor and diff viewer;
  a split frame loop with a thread-safe wake and a poll protocol for host
  event loops; run-time Linux backend selection; the OpenGL renderer's
  shader sources for other GL hosts; and the API catalog's reading of
  declarations with a bare `unsigned` or `signed`.
- Examples: `hello-cui` and `todo-cui` (SQLite persistence with
  `titan.sqlite3`; a browser build stores its database in OPFS), unchanged
  between native and browser builds.
