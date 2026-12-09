# Changelog

## 0.1.0 (unreleased)

First release of titan-cui: Titan bindings to [CUI](https://github.com/yappologistic/CUI)
1.5.0, an immediate-mode C99 GUI library.

- One `cui` provider with header-free modules: `cui`, `cui.app`, `cui.layout`,
  `cui.theme`, `cui.draw`, `cui.icons`, the native-only `cui.files`, the
  browser-only `cui.web`, and eleven component modules generated from CUI's
  API catalog and C declarations (`cui.controls`, `cui.inputs`,
  `cui.navigation`, `cui.overlay`, `cui.data`, `cui.charts`, `cui.planning`,
  `cui.devtools`, `cui.ai`, `cui.instruments`, `cui.social`), each with a
  generated reference page. Applications never write `foreign import`.
  Requires `titan >= 0.6.5, < 0.7` (0.6.5 is the tested release).
- Native windows on Linux and the BSDs from one provider holding a headless
  backend plus Wayland and X11 when their headers were found at build time,
  chosen when the window opens (a `backend` option other than `"auto"`, else
  `CUI_BACKEND`, else Wayland or X11 when the environment names a display,
  then headless); the
  window-system libraries are loaded at run time, so one `--static` program
  runs on every backend it includes. Cocoa on macOS, Win32 on Windows.
  `--static` builds (Linux, macOS and the BSDs) need no extra linker flags.
- The browser: the companion rock `titan-cui-browser` runs the same programs
  in a web page with WebGL2 or CUI's software renderer on a Canvas 2D, with
  keyboard, IME and paste through a hidden textarea, generated host bindings
  in separate grant sets (confined panel, full page, capture, clipboard), and
  no animation frames while idle. `cui.web.attach_hud` draws CUI into a host
  page's own WebGL2 context. It is a source rock compiled against the
  installed `titan-browser` (it requires `titan-browser >= 0.6.5, < 0.7`;
  only 0.6.5 is tested): reinstall it after upgrading `titan-browser`.
- Paint functions, input hooks, input routes, chart axis labels, file lists,
  tree callbacks and comparison functions are Titan closures. A paint function
  draws at the end of the frame with the canvas's final size; an error raised
  in a callback is raised from the titan-cui call that ran it, with its
  original traceback, and once one callback has failed the rest of that call
  is refused rather than run.
- On X11, Wayland and headless an idle window parks its Task inside the async
  scheduler instead of polling, and timers, sockets and other Tasks run
  beside the interface. macOS and Windows use bounded waits; `App:wake_mode()`
  reports which.
- One open window per process: `app.create` raises `app.active` while another
  `App` is open (CUI keeps a single current window and OpenGL context).
  Offscreen contexts are unlimited.
- CUI list indexes normalized by the bindings are 1-based, including selected
  items, pages, touch fingers and tree nodes. The generated component functions refuse (with
  the call's `cui.Error`) a string that CUI reads as NUL-terminated text when
  it holds a NUL byte, instead of truncating it; counted byte strings keep
  their NUL bytes.
- Every `begin_*` call pairs with its `end_*` in the same frame; an unpaired,
  crossed or too deeply nested scope raises `scope.unbalanced`,
  `scope.mismatch` or `scope.depth` instead of corrupting CUI's layout stack.
- Window placement, backdrops and custom title bars (`App:placement`,
  `App:set_position`, `App:set_backdrop`, `App:set_custom_title_bar`),
  localized component strings (`theme.set_strings`), animation helpers, focus
  and wheel queries, and the remaining Context queries of CUI's core API.
- Builds with LuaRocks and Titan alone: no CMake; the native rock needs no
  WebAssembly toolchain.
- Vendored CUI patches, kept for upstream submission: a headless app backend;
  Lua and Titan syntax colors in the code block, code editor and diff viewer;
  a split frame loop with a thread-safe wake and a poll protocol for host
  event loops; run-time Linux backend selection; the OpenGL renderer's
  shader sources for other GL hosts; the API catalog's reading of
  declarations with a bare `unsigned` or `signed`; and no scratch state
  shared between contexts on different threads.
- Six examples, each one source tree for native windows (dynamic, and
  `--static` outside Windows) and a web page: `hello-cui`; `todo-cui` (SQLite
  persistence with `titan.sqlite3`; a browser build stores its database in
  OPFS); `caffeine-instrument` (a port of CUI's caffeine example: dot chart,
  event track, readouts); `orbital-hud` (a live canvas trajectory in a fixed
  panel, a transparent overlay, and a HUD drawn into a host page's WebGL2
  scene); `async-dashboard` (seeded offline telemetry from async Tasks, a
  command palette, and a pause that stops the producers and the redraws); and
  `workbench-studio` (code editor with Titan and Lua colors, diff view, log
  view, assistant, kanban board and file tree in split panes).
