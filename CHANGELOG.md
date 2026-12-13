# Changelog

## 0.3.3 (2026-12-13)

- Avoid two synchronous WebGL2 `getError` calls per nonempty App frame
  when streaming vertices and indices (`titan-gpu#3`). A GL flag alone no
  longer raises `app.present` for these uploads; the frame can be stale or
  missing until a successful upload. Thrown errors still propagate. Texture
  creation and updates, shader compilation, linking, and context restoration
  keep their checks. No new WebGL grants are needed.

## 0.3.2 (2026-12-12)

Browser modifier synchronization, dual-mode UI/headless browser guidance,
readable uncaught `cui.Error` formatting, and offscreen test documentation
fixes. Requires `titan >= 0.6.6, < 0.7` and `titan-browser >= 0.6.6, < 0.7`.

- Synchronize `ui:key_mods()` from browser pointer (`pointerdown`,
  `pointermove`, `pointerup`) and wheel (`wheel`) events by emitting a
  `KEY_NONE` modifier update before the event whenever modifier flags change,
  fixing unfocused `Ctrl+Drag`, `Shift+Click`, and modified wheel interactions
  (`#6`).
- Barrier modifier-changing `INPUT_KEY` events after mouse button
  press/release or scroll events in `InputQueue:feed`, so same-frame
  `pointerup` + `keyup` preserves release-time modifiers during that frame and
  clears them on the following frame (`#6`).
- Register `string.convertible` (`__tostring`) on `cui.Error` at module
  initialization so uncaught `cui.Error` values format as `"operation: message"`
  on native and browser targets instead of `(error object is a userdata value)`
  (`titan#477`).
- Document and verify dual-mode UI + headless CLI browser images compiled once
  with Titan 0.6.6's `compile()` and instantiated headlessly without
  `cui-panel`/`cui-webgl` bindings or dummy DOM elements (`#7`).
- Clarify `CUI_TEST_BACKEND=headless` (`make test`), `CUI_BACKEND=headless`
  (runtime executable), and `CUI_PLATFORM=headless` (build-time provider) in
  `doc/how-to/test-offscreen.md` (`#8`).

## 0.3.1 (2026-12-10)

Mobile touch clicks, virtual-keyboard gating, and two-finger pinch-to-zoom for
browser apps. Strictly additive (`HTMLElement.blur` added to `cui.bindings.mjs`);
every `0.3.0` Titan declaration is kept.

- Defer `pointerleave` (and post-release moves, buttons, and scrolls) across a
  frame barrier after a pointer release in `InputQueue:feed`, so fast touch taps
  keep `mouse_inside` true through hit-testing instead of clearing `ui->hot`
  before `cui__interact` registers the click.
- Stop calling `textarea.focus()` unconditionally on touch `pointerdown` and
  set `-webkit-tap-highlight-color: transparent` and `user-select: none` on the
  canvas: tapping buttons, switches, sliders, or viewports on phones and tablets
  no longer flashes the screen or opens the on-screen keyboard. On touch, the
  hidden textarea focuses only on a tap when `cui_wants_keyboard` is true (a
  text field or editor took focus) and blurs cleanly when focus leaves (never
  mid-drag).
- Add two-finger pinch-to-zoom on touch pointers: landing a second finger
  cancels the first finger's press off-canvas before the next frame (zero stray
  clicks) and spreads/pinches emit vertical `INPUT_SCROLL` at the midpoint.

## 0.3.0 (2026-12-10)

Sharing the GPU context with another renderer, and CUI overlays over host
OpenGL contexts natively. Strictly additive: every `0.2.0` declaration is kept.

- `cui.Context` owns its GPU context for other renderers (titan-gpu, your own
  OpenGL or WebGL2 code) through four primitive-typed methods:
  - `gl_epoch()` names the generation of the context's objects (0 when there
    is nothing to share: software renderer, Canvas 2D, offscreen, lost,
    closed). It is never reused.
  - `gl_acquire(who)` returns `(epoch, ticket)` for one exclusive pass.
    While it is held, frames, image calls, `screenshot`, `render` and `close`
    raise `gl.busy`. On an App it raises `gl.wrong_task` off the App's Task,
    `callback.reentry` in callbacks, and `gl.unavailable` without a context.
  - `gl_release(ticket)` is idempotent and never raises; a stale ticket
    changes nothing.
  - `gl_owns_errors()` is true for an App's context and false for a Hud's.
- `cui.draw` lends render targets: `create_target(ui, w, h)` is an Image
  without pixels for another renderer to attach to its own framebuffer and draw
  into, with zero copies. The Image stays CUI's. Natively, `gl_loader(ui)` and
  `gl_texture_name(image)` return the raw loader and texture name. In the
  browser, `gl_context(ui)` and `gl_texture(image)` return borrowed
  `browser.BrowserHandle` values typed `value`, so that `cui.draw` does not
  carry the browser interface. `Image:close()` makes no GPU call, so it is
  legal while another renderer holds the context; the texture is deleted when
  the next frame begins, which waits for the release.
- `cui.hud` (native only) draws a CUI overlay into an OpenGL 3.3 core or
  OpenGL ES 3 context the host owns (GLFW, SDL with `SDL_GL_*`, EGL):
  `attach(loader)`, `begin_frame`/`end_frame`, `render()` (the whole bound
  framebuffer), `close()`, and `abandon()`. `abandon()` makes no OpenGL call
  and is safe inside callbacks, inside scope bodies and while another renderer
  holds the context; the Hud's Context is freed (and closed) as soon as the
  last of them ends. A dropped Hud is freed the same way.
- The browser WebGL2 presenter keeps a generation serial of its own (renewed at
  every restore) for `gl_epoch`. No new WebGL grants.
- Vendored `patches/0009-render-gl-share.patch` (upstream `git format-patch`,
  with a fake-GL test in CUI's suite) adds four functions to CUI's OpenGL
  renderer: `cui_gl_of`, `cui_gl_loader_of`, `cui_gl_texture_name` and
  `cui_gl_abandon`. It also:
  - range-checks texture ids before narrowing;
  - resets the pixel pack state and pack buffer before readback, and the
    unpack skips and unpack buffer before uploads;
  - stops a host scissor from clipping CUI's clear;
  - abandons an App's OpenGL renderer when its display connection is lost, so
    `gl_epoch()` becomes 0 and no OpenGL call reaches the dead context.

## 0.2.0 (2026-12-10)

High-level typed model modules built in pure Titan atop the 0.1.0 bindings,
with full backwards compatibility for existing `0.1.0` callers.

- Four new pure-Titan modules compiled into both `titan-cui` and
  `titan-cui-browser`:
  - `cui.views`: `Column<|T|>`, `Tree<|T|>` (with typed `Drop<|T|>`,
    `Moved<|T|>`, `TreeEvents<|T|>`, `Load<|T|>` lazy loading, `tree_of`,
    `lazy_tree`, drag-and-drop, churn-safe compaction with multi-Context
    reset and keyboard focus handover), `Table<|T|>` (plain `show` and
    virtualized `grid` with staged atomic sorting and row-tracking
    selection/cursor/anchor), and `List<|T|>` (plain and reorderable with
    stable per-item identity and external-change drag cancellation).
  - `cui.kanban`: `Board<|T|>`, `Lane<|T|>`, `Move<|T|>`, and
    `BoardEvents<|T|>` with single-owner lanes/cards, `const {T}` snapshots,
    and typed cross-lane/within-lane drops.
  - `cui.forms`: `Choice<|T|>` (segmented, radio group, select, and detached
    `labels()` for `navigation.tabs`), `Form` (text, toggle, number, choice,
    and custom rows with validation, submission, and guarded `reset`), plus
    `submitted` and `changed` input-flag predicates.
  - `cui.commands`: `Palette` with shortcut activation, close-before-run
    dispatch, recursive-`show` protection, and per-palette id scoping.
- Strictly additive low-level `cui.data` primitives (`data.data_grid_with`,
  `data.tree_table_menu_with`, and `data.tree_table_row_clicked` backed by
  vendored `patches/0008-tree-table-row-clicked.patch`), preserving all 1,926
  pinned `0.1.0` declarations unchanged.
- Scope safety guard in `src/cui/scope.titan`: opening a `data.data_grid` or
  `data.tree_table` (pair or closure form, including `views.Table:grid` and
  `views.Tree:show`) inside another open grid or tree table on the same
  `Context` now raises `cui.Error` instead of silently overwriting the outer
  build state (distinct `Context`s and plain `data.table` / `Table:show` stay
  allowed).
- New outside-consumer API contract and purity gate (`make api-contract`,
  `tools/api_contract.lua`, `tests/contract/{ok,bad}/`) checking qualifiers,
  owner generics, union payloads, and zero `foreign`/`ffi.`/source imports in
  the high-level modules on both native and browser providers.
- Migrated `workbench-studio`, `async-dashboard`, and `todo-cui` to the
  `0.2.0` models (`orbital-hud` keeps its split ratio in a `cui.Float` cell)
  while keeping `caffeine-instrument` at zero per-frame allocations and every
  example within its `0.1.0` size budget; added reference pages,
  `doc/explanation/model-views.md`, four how-to guides, and updated
  `skills/titan-cui/SKILL.md`.

## 0.1.0 (2026-12-09)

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
