---
name: titan-cui
description: Build, review, and test desktop and browser GUIs in Titan 0.6 with titan-cui 0.1 (cui, cui.app, cui.layout, cui.theme, cui.draw, cui.files, cui.icons, cui.web and the generated component modules cui.controls, cui.inputs, cui.overlay, cui.charts, cui.instruments and the rest of CUI's catalog) and the titan-cui-browser companion rock, the header-free bindings to the CUI immediate-mode C99 library. Covers the frame loop and async rules, named options, value/cell out-parameters, results and `into`, in-place arrays with capacities, 1-based indexes, conditional and unconditional begin/end + defer vs closure scopes, TextBuffer, paint functions and other callbacks as Titan closures, ownership (close/defer, borrowed contexts, images), Linux window backends, offscreen and window tests, SQLite persistence through a writer Task, static linking, and building and hosting the same program in a web page. Load alongside titan-programmer (and titan-async / titan-sqlite3 when used).
---

# Using `titan-cui`

Load `titan-programmer` first for Titan syntax. Draft for titan-cui 0.1 on Titan 0.6.5: native targets plus the browser companion rock `titan-cui-browser`.

## Navigate the manual

When installed via LuaRocks, `doc/` and `skills/` sit side by side in the rock directory (`luarocks show --rock-dir titan-cui`).

| Need | Read |
| --- | --- |
| Module map, platforms | [`doc/index.md`](../../doc/index.md) |
| First window step by step | [`doc/tutorials/first-window.md`](../../doc/tutorials/first-window.md) |
| Install, backends, `--static` | [`doc/how-to/install-and-build.md`](../../doc/how-to/install-and-build.md) |
| Build and host a browser app, compose the bindings | [`doc/how-to/browser.md`](../../doc/how-to/browser.md) |
| SQLite persistence without blocking frames | [`doc/how-to/persist-with-sqlite.md`](../../doc/how-to/persist-with-sqlite.md) |
| Offscreen and window tests | [`doc/how-to/test-offscreen.md`](../../doc/how-to/test-offscreen.md) |
| Names, parameters, out-parameters, scopes | [`doc/explanation/binding-conventions.md`](../../doc/explanation/binding-conventions.md) |
| Frame loop, async rules, idle cost, `wake_mode` | [`doc/explanation/frame-loop-and-async.md`](../../doc/explanation/frame-loop-and-async.md) |
| Paint functions, input hooks and other callbacks | [`doc/explanation/callbacks.md`](../../doc/explanation/callbacks.md) |
| close/defer, borrowed contexts, images | [`doc/explanation/ownership-and-lifetimes.md`](../../doc/explanation/ownership-and-lifetimes.md) |
| Wayland/X11/headless selection | [`doc/explanation/linux-backends.md`](../../doc/explanation/linux-backends.md) |
| Browser presenters, input, authority, limits | [`doc/explanation/browser-presenter.md`](../../doc/explanation/browser-presenter.md) |
| Exact signatures | `doc/reference/cui*.md` (the 11 component modules' pages are generated from CUI's own catalog) |

## Mandatory rules

1. **Header-free.** Application code never writes `foreign import` and never passes `-I`; it uses `cui.Color`, `cui.Size`, `cui.Rect`, cells and records only. Code that uses only APIs available on both targets builds natively and with `-T browser` unchanged; put calls to the native-only `cui.files` or the browser-only `cui.web` in target variant files (`x.native.titan` / `x.browser.titan`).
2. **Close with `defer`, one window at a time.** `const window = app.create {...}` then `defer window:close()`; offscreen: `const ui = cui.Context.offscreen(w, h)` then `defer ui:close()`. Never close or frame the context lent by `window:ui()`. A process (or browser instance) has at most one open `App` (`app.create` raises `app.active` until the previous one is closed); offscreen contexts are unlimited.
3. **The frame body never waits.** No `timer.sleep`, SQLite, channel receive or other suspending call between two `window:frame()` calls. Background Tasks update the model and call `window:request_redraw()` (allowed from any Task). Slow work goes through a non-waiting queue (see the todo-cui `writer`).
4. **Named options or positional required parameters, never mixed.** `controls.button(ui, "OK")` or `controls.button { ui = ui, label = "OK", variant = cui.BUTTON_PRIMARY }`.
5. **Out-parameters return values.** `local changed, v = controls.checkbox(ui, label, value)`; store `v` back. Use `value_cell = cui.Bool(...)` (cells) for shared state. Never pass both forms. Indexes converted from CUI list indexes are 1-based; `0` means none where the function's reference says so.
6. **Scopes.** Use `layout.begin_row {...}` + `defer layout.end_row(ui)` in hot loops or when you need `break`/`return`; `layout.column { ..., body = function () ... end }` elsewhere. Conditional scopes: `if overlay.begin_dialog {...} then defer overlay.end_dialog(ui) ... end`. Never end, capture or close the frame inside a closure scope's body (`frame.scope`), or while an explicit `begin_*` is still open (`scope.unbalanced`); use `window:quit()` there.
7. **Callbacks only do their job.** Paint functions (`draw.canvas`), input hooks (`ui:set_input_hook`), routes, axis labels, file lists and tree callbacks are ordinary Titan closures that run synchronously inside a C call. Inside them: read and change your own state, call queries and `request_redraw`, use the `DrawList` you were given. Never build widgets, frame, deliver input or close (`callback.reentry`, `input.reentry`), and never suspend (no waits; no `io.print` either, which can yield in the browser). An error raised in a callback comes out of the titan-cui call that ran it, with its original trace, after CUI finished that call.
8. **Canvases paint at the end of the frame.** In `draw.canvas(ui, id, w, h, function (d, w, h) ... end)` use only `d:*` methods in canvas-local points; the size is the canvas's final size in that frame. Never keep `d`.
9. **Give boxes explicit ids** when you need `ui:rect_of(id)`; `ui:last_rect()` reports the last component.
10. **Still windows need a reason to frame.** On X11, Wayland, headless and in the browser, `frame()` returns on input, a redraw request or a CUI deadline (and `false` once the window is closing or quit); in between, when `window:wake_mode()` is `"embedded"` (natively) or `"browser"`, the owner Task is parked, not polling. A loop that expects frames without input (a test driving a static scene) calls `window:request_redraw()` first or creates the App with `continuous = true`.

## Component modules

`cui.controls`, `cui.inputs`, `cui.overlay`, `cui.charts`, `cui.instruments` and the other component modules are generated from CUI's catalog; every function names its C origin (`@cui_origin`) in the reference.

- **Options are named parameters**, never an options record: `charts.line_chart { ui = ui, id = "load", series = s, height = 120.0 }`.
- **Results** come back as records (`instruments.DotChartResult`); pass `into = r` to reuse one record every frame instead of allocating.
- **Arrays the component edits** are edited in place: `instruments.event_track { ..., times = times, capacity = 64 }` reads `times`, writes the edited events back and never grows it past `capacity` (a `times` longer than `capacity`, or a negative `capacity`, raises before CUI runs).
- **Indexes converted from CUI's 0-based list indexes are 1-based**, in parameters, results and records alike; `0` means none where the reference says so, and some APIs encode additional information: `charts.sankey` combines 1-based node and link indexes, while `controls.end_swipe_item` returns a raw action code. Index members of input records are required: `charts.SankeyLink { from = 1, to = 2, value = 3.0 }`.
- **Parallel arrays must match**: `labels`, `icons` and similar lists have one entry per item, or the call raises naming the parameter.
- **Output buffers** take a capacity and return how many results there are plus only the ones written: `const total, hunks, stats = data.diff_compute(old, new, 0, 16)` gives `#hunks <= 16` and `total` may be larger; a `total` of `-1` means CUI could not allocate (an empty result, not zero differences). Line and column numbers in results (diff hunk starts, for example) are positions, not indexes, and keep CUI's 0-based meaning.
- **Helpers without a Context** take no `ui`: `inputs.date_today()`, `inputs.date_from_days(n)`, `devtools.cron_next(line, after, utc_offset)` (nil when the line never runs), `data.tree_sort(nodes, root, cmp)` (its comparison callback may not touch any Context).
- **Buffers CUI writes into** are state records that own their storage: `data.LogBuffer.new(line_capacity, text_capacity)` / `buf:append(level, text)` / `buf:line(i)` (1-based), `data.TerminalBuffer`, `cui.NodeView`. Keep one per widget for as long as the widget is shown; their storage is private, so use their methods (`NodeView` has `set_x`, `set_y` and `set_zoom` for pan and zoom).
- **Scopes come in two kinds.** A conditional scope's `begin_*` returns whether the scope opened (some unconditional ones also return an interaction boolean; the reference says which): `if overlay.begin_dialog {...} then defer overlay.end_dialog(ui) ... end`, and nothing is ended when it returned `false`. An unconditional one (`instruments.begin_toolbar_group(ui)`) is always ended. Each also has a closure form (`overlay.dialog { ..., body = function () ... end }`). An `end_*` that does not match the innermost open `begin_*` raises `scope.mismatch`.
- **Arrays a scope writes back at its end** (a tree table's nodes, a reorder's order, a data grid's selection) are borrowed from `begin_*` to `end_*`: a second `begin_*` with an array already borrowed raises; don't edit a borrowed array of integers (such as the reorder order) at all, and for arrays of records change fields rather than replacing elements or the length, or `end_*` skips that array's write-back and raises.

## Platforms

- **Linux and the BSDs:** the default provider holds headless plus Wayland and X11 when their headers were found at build time; the window backend is chosen at `app.create`: `backend = "wayland" | "x11" | "headless"` (unset or `"auto"` defers to `CUI_BACKEND`), else `CUI_BACKEND` (unless `auto`), else Wayland or X11 when the environment names a display, then headless (one notice on stderr per reason a backend is passed over; `CUI_QUIET=1` silences it). A named backend that cannot open raises `app.create` with the reason; `window:backend()` reports the choice. That provider loads window-system libraries at run time; programs never link them.
- **macOS, Windows:** Cocoa and Win32. `window:wake_mode()` is `"embedded"` on X11/Wayland/headless, `"n1"` (bounded waits, `async_poll_ms`/`async_idle_ms`) on macOS and Windows, `"blocking"` for an App created outside any async Task, `"browser"` in the browser.
- **Static linking:** on Linux, macOS and the BSDs `titanc --static` needs no `-l` or framework flags; the provider records them. Windows has no `--static`: programs use `cui.dll`.
- **Browser:** install `titan-cui-browser`, build with `titanc -T browser --tree app -o out --exe out/app.mjs main`, copy `$(titanc --print-root)/lib/titan-browser/0.6/cui/` next to the page, and compose `cui.bindings.mjs` with exactly one mount profile (`cui-panel` for a page-owned canvas + textarea, recommended; `cui-page` for a trusted app that creates its own elements), plus `cui-webgl` wherever the browser has WebGL2, `cui-capture` for WebGL2 screenshots, `cui-clipboard` for copy-out and `cui-hud` for a HUD's hit target. Load the image with `import create from "./app.mjs"`; SQLite on OPFS needs a secure context and the browser SDK's storage worker files, and an image using `titan.thread` also needs cross-origin isolation headers. `cui.files` is native-only, `App:file_dialog()` returns `nil`, `app.open_url()` returns `false`. `cui.web.attach_hud` draws CUI into a host page's own WebGL2 context. Never write a handwritten `bindings.js`.
- **Upgrading `titan-browser`:** `titan-cui-browser` is a source rock compiled against the installed `titan-browser`; reinstall it (`luarocks install titan-cui-browser`) after every `titan-browser` upgrade. Only 0.6.5 is tested.

## Testing

- Offscreen: `ui:frame(body)`, `ui:input_mouse_move/_button/_key/_text`, `ui:render_rgba()` (straight RGBA, like `Screenshot.rgba`); assert colors with `theme.resolve(ui, cui.COLOR_*)` probes rather than exact checksums. Offscreen tests also run in the browser target (`titanc -T browser --test`).
- Windows: the repository runs Linux window tests on `CUI_TEST_BACKEND` (`x11` in a private Xvfb `-noreset`, `wayland` in a private headless `cage`, or `headless`), each with an empty private `XDG_RUNTIME_DIR` (unless `CUI_USE_DISPLAY=1`); Cocoa and Win32 tests use the desktop session. Set `CUI_REQUIRE_APP=1` in required CI cells; run executables under `timeout`. `CUI_TEST_FORCE_N1=1` exercises the macOS/Windows polling loop on Linux.
- Visual proof: `CUI_SCREENSHOT=out.png ./app` tries to save a PNG after `CUI_SCREENSHOT_FRAMES` frames (default 90) and leaves the frame loop; on Linux without a display add `CUI_BACKEND=headless`. `make screenshot` runs every example on the test display with the software renderer (animated examples with `--snapshot`, a fixed model) and checks each PNG.
