# Changelog

## 0.5.0 (2026-12-21)

Titan 0.7.0 (ABI 3) compatibility release. Requires **Titan 0.7**
(`titan ~> 0.7`, `titan-browser ~> 0.7` for `titan-cui-browser`). Users on
Titan 0.6 should stay on `titan-cui` `0.4.0` (`luarocks install titan-cui 0.4.0`
and `luarocks install titan-cui-browser 0.4.0`).

- **Titan 0.7.0 (ABI 3) toolchain & packaging:** Bumped `titan-cui` and
  `titan-cui-browser` to `0.5.0-1` (`titan-cui == 0.5.0`), updated module paths
  to `0.7` / `TITAN_PATH_0_7`, and updated browser target checks to
  `target.tpk`, `${m//./_}.o` archive members, and `.wasm.trace.gz`.
- **Direct `clang` C compilation:** Replaced retired `titanc --cflag` with
  direct `clang` compilation of `vendor/cui` and `app_gate.c` (reading Wasm
  features from `lib/titan-browser/0.7/target.tpk` on browser builds) and
  passing the compiled `.o` files via `-X` for library builds.

## 0.4.0 (2026-12-13)

Mobile touch-scrolling with inertia, slider directional lock and touch density,
visible missing-glyph `.notdef` rendering with `theme.has_glyph`, 32 new Lucide
icons (`168 → 200`), viewport touch and safe-area metadata, virtual-keyboard
focus discipline, and window close interception. Additive Titan API over
`0.3.3`: all `0.3.x` declarations, `draw.canvas`, `CanvasResult`, `Image`,
`Vec2`, `cui.Size`, and `Context` fields are unchanged (source-compatible with
`titan-gpu 0.2.0`). Native `titan-gpu 0.2.0` (`gpu.so`) loads unchanged against
`cui.so 0.4.0`; on the browser target, reinstall (rebuild) `titan-gpu-browser`
against `titan-cui-browser 0.4.0` (as its rockspec requires), and installing
`titan-gpu` alongside `titan-cui 0.4.0` via LuaRocks requires a `titan-gpu`
patch lifting its `< 0.4` constraint.

### Touch scrolling, multi-touch routing, and canvas regions
- Add CUI's touch-gesture recognizer (`Context:set_touch_gestures`, enabled by
  default on `titan-cui` Contexts and Apps): single-finger touch-scrolling on
  `layout.begin_scroll` / `layout.scroll` with frame-rate-independent inertia
  (obeying reduced motion), 8-point slop deferral of child presses and text
  focus, axis arbitration, inertia arrest on tap, RTL horizontal scroll
  support, touch exclusion of the 12-point overlay scrollbar strip, and
  off-canvas cancel on focus loss. Note: because touch gestures default to
  enabled on offscreen `Context`s, offscreen tests that manually feed both
  mouse and touch events can call `ui:set_touch_gestures(false)` for raw-only
  mode (do not disable on browser `App`s).
- Change `Context:input_touch_cancel` (present since `0.3.x`) so CUI's gesture
  recognizer tracks cancelled touches distinctly from normal lifts and never
  fires a tap, click, or scroll fling on cancel (raw `Context:touch_released`
  still returns `true` on the cancel frame).
- Route browser touch events (`pointerType === "touch"`) to CUI's 10 real
  multi-touch slots (`cui_input_touch`, `cui_input_touch_move`,
  `cui_input_touch_cancel`) with `pointermove` `coalesce = "none"`, per-slot
  in-queue move coalescing, slot-reuse and pointer-kind frame barriers, and
  pen/palm isolation (preventing palm touches from hijacking or releasing a pen
  stroke). Behavior change for browser `Context:set_input_hook` callbacks:
  touch input now arrives directly as `INPUT_TOUCH` and `INPUT_TOUCH_MOVE`
  rather than `0.3.x`'s emulated mouse and scroll events, because pointer
  presses and pinch-to-wheel are now synthesized inside CUI.
- Add `DrawList:touch_region(x, y, w, h, yield_scroll?)` and
  `Context:claim_touch()` so canvases can opt into raw 2-finger pinch/pan
  without synthetic pinch-to-wheel double-zoom while existing apps without
  `touch_region` keep `0.3.x` touch and pinch-to-wheel behavior.

### Sliders and touch target density
- Add directional lock for `controls.slider` and `controls.range_slider` inside
  vertical scroll areas (horizontal drags capture live; vertical drags yield to
  the enclosing scroll area without mutating the value), plus a zero-drift
  `*value` write guard so untouched sliders no longer report spurious frame-1
  changes from float round-trip rounding.
- Add `cui.Density` (`cui.DENSITY_DEFAULT`, `cui.DENSITY_TOUCH`) with
  `theme.set_density` and `theme.density`: `DENSITY_TOUCH` enforces `>= 44 pt`
  touch targets (48 pt for `SIZE_LG`) across buttons, sliders, toggles, chips,
  nav items, pagination, menus, color buttons, and list/accordion/tree rows
  (WCAG 2.2 SC 2.5.5), and sizes number-input field boxes to `>= 44 pt` tall
  (with `38 pt` inline stepper buttons and `36 pt` clear/reveal buttons), while
  keeping `DENSITY_DEFAULT` unchanged on desktop.
- Preserve user-customized control heights (`Theme:set_control_height`) across
  light/dark mode and accent changes.

### Missing glyphs and Lucide icon expansion
- Rasterize a pixel-snapped hollow `.notdef` rectangle for visible code points
  missing from the font stack (in both unshaped and shaped text paths,
  including zero-advance `.notdef` fallback for the icon font) while keeping
  invisible/control code points (CR, soft hyphen, ZWJ, BOM, variation
  selectors, bidi marks, and Unicode space separators) blank.
- Add `theme.has_glyph(ui, codepoint, font?)` to test whether the active font
  stack maps a code point to a real glyph (excluding `.notdef`).
- Expand `cui.icons` from 168 to 200 canonical Lucide 1.91.0 icons, adding 32
  editor and RPG/token icons (`MOUSE_POINTER_2`, `MOUSE_POINTER`, `PAINTBRUSH`,
  `PAINT_BUCKET`, `ERASER`, `PIPETTE`, `FLAME`, `DOOR_OPEN`, `DOOR_CLOSED`,
  `WAVES`, `BAN`, `HAND`, `LIGHTBULB`, `FLIP_HORIZONTAL`, `FLIP_HORIZONTAL_2`,
  `FLIP_VERTICAL`, `ROTATE_CW`, `SQUARE_DASHED`, `GRID_2X2`, `TOGGLE_LEFT`,
  `TOGGLE_RIGHT`, `FOOTPRINTS`, `PERSON_STANDING`, `ARROW_UP_FROM_LINE`,
  `WIND`, `SKULL`, `BED`, `MOON_STAR`, `SWORDS`, `MOUNTAIN`, `CROSSHAIR`,
  `WAND_SPARKLES`). Note: upgrading the bundled icon font to Lucide 1.91.0
  refreshes the outlines of 6 existing icons (`CIRCLE_HELP`, `EYE_OFF`, `LINK`,
  `SEND`, `STAR`, `BADGE_CHECK`).

### Viewport touch metadata, keyboard discipline, and close interception
- Add `cui.PointerKind` (`cui.POINTER_MOUSE`, `cui.POINTER_TOUCH`,
  `cui.POINTER_PEN`), `Context:last_pointer_kind()`, and
  `Context:input_pointer_kind(kind)`.
- Add `App:has_coarse_pointer()`, `cui.app.SafeArea`, and `App:safe_area()`
  (backed under browser `cui-page` by a cached `matchMedia("(pointer: coarse)")`
  query and two hidden `position: fixed` ResizeObserver probe divs that track
  `env(safe-area-inset-*)` across resizes and 180° landscape flips; requires
  `viewport-fit=cover`; returns `false` / zeros on desktop and confined
  `cui-panel`).
- Tighten browser virtual-keyboard focus discipline: neither touch nor pen
  `pointerdown` focuses the hidden `<textarea>`; post-frame reconciliation on
  touch/pen focuses only when `wants_keyboard()` rises or a committed tap lands
  on the focused edit widget, and blurs when focus leaves with no buttons or
  touch slots held.
- Add `App:set_intercept_close(intercept)` and `App:close_requested()` (read-once
  native latch backed by upstream CUI close interception; browser `cui-page`
  attaches a `beforeunload` listener and `close_requested()` always returns
  `false` because the browser's own prompt serves as the confirmation dialog).
- Rebase vendored CUI onto the `mascarenhas/CUI` fork of `yappologistic/CUI`
  (`084e6f3`), consolidating prior `patches/0001`–`0009` and the `0.4.0` CUI
  changes into focused fork commits with an empty `patches/series`.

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
