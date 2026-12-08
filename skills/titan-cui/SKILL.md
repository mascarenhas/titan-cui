---
name: titan-cui
description: Build, review, and test desktop and browser GUIs in Titan 0.6 with titan-cui 0.1 (cui, cui.app, cui.layout, cui.theme, cui.draw, cui.files, cui.icons, cui.controls, cui.inputs, cui.overlay, cui.web) and the titan-cui-browser companion rock, the header-free bindings to the CUI immediate-mode C99 library. Covers the frame loop and async rules, named options, value/cell out-parameters, begin/end + defer vs closure scopes, TextBuffer, paint functions and other callbacks as Titan closures, ownership (close/defer, borrowed contexts, images), Linux window backends, offscreen and window tests, SQLite persistence through a writer Task, static linking, and building and hosting the same program in a web page. Load alongside titan-programmer (and titan-async / titan-sqlite3 when used).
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
| Exact signatures | `doc/reference/cui*.md` |

## Mandatory rules

1. **Header-free.** Application code never writes `foreign import` and never passes `-I`; it uses `cui.Color`, `cui.Size`, `cui.Rect`, cells and records only. The same sources build natively and with `-T browser`.
2. **Close with `defer`, one window at a time.** `const window = app.create {...}` then `defer window:close()`; offscreen: `const ui = cui.Context.offscreen(w, h)` then `defer ui:close()`. Never close or frame the context lent by `window:ui()`. A process (or browser instance) has at most one open `App` (`app.create` raises `app.active` until the previous one is closed); offscreen contexts are unlimited.
3. **The frame body never waits.** No `timer.sleep`, SQLite, channel receive or other suspending call between two `window:frame()` calls. Background Tasks update the model and call `window:request_redraw()` (allowed from any Task). Slow work goes through a non-waiting queue (see the todo-cui `writer`).
4. **Named options or positional required parameters, never mixed.** `controls.button(ui, "OK")` or `controls.button { ui = ui, label = "OK", variant = cui.BUTTON_PRIMARY }`.
5. **Out-parameters return values.** `local changed, v = controls.checkbox(ui, label, value)`; store `v` back. Use `value_cell = cui.Bool(...)` (cells) for shared state. Never pass both forms. Indexes are 1-based (`0` = none).
6. **Scopes.** Use `layout.begin_row {...}` + `defer layout.end_row(ui)` in hot loops or when you need `break`/`return`; `layout.column { ..., body = function () ... end }` elsewhere. Conditional scopes: `if overlay.begin_dialog {...} then defer overlay.end_dialog(ui) ... end`. Never end, capture or close the frame inside a scope body (`frame.scope`); use `window:quit()` there.
7. **Callbacks only do their job.** Paint functions (`draw.canvas`), input hooks (`ui:set_input_hook`), routes, axis labels, file lists and tree callbacks are ordinary Titan closures that run synchronously inside a C call. Inside them: read and change your own state, call queries and `request_redraw`, use the `DrawList` you were given. Never build widgets, frame, deliver input or close (`callback.reentry`, `input.reentry`), and never suspend (no waits; no `io.print` either, which can yield in the browser). An error raised in a callback comes out of the titan-cui call that ran it, with its original trace, after CUI finished that call.
8. **Canvases paint at the end of the frame.** In `draw.canvas(ui, id, w, h, function (d, w, h) ... end)` use only `d:*` methods in canvas-local points; the size is the canvas's final size in that frame. Never keep `d`.
9. **Give boxes explicit ids** when you need `ui:rect_of(id)`; `ui:last_rect()` reports the last component.
10. **Still windows need a reason to frame.** On X11, Wayland, headless and in the browser, `frame()` returns only on input, a redraw request or a CUI deadline, and an idle window costs no CPU. A loop that expects frames without input (a test driving a static scene) calls `window:request_redraw()` first or creates the App with `continuous = true`.

## Platforms

- **Linux and the BSDs:** one provider holds Wayland, X11 and headless; the window backend is chosen at `app.create`: `backend = "wayland" | "x11" | "headless"`, else `CUI_BACKEND`, else the first that works (a notice on stderr when one is passed over). A named backend that cannot open raises `app.create` with the reason; `window:backend()` reports the choice. Programs never link a window system's library.
- **macOS, Windows:** Cocoa and Win32. `window:wake_mode()` is `"embedded"` on X11/Wayland/headless, `"n1"` (bounded polling, `async_poll_ms`/`async_idle_ms`) on macOS and Windows, `"blocking"` outside any Task, `"browser"` in the browser.
- **Static linking:** `titanc --static` needs no `-l` or framework flags; the provider records them.
- **Browser:** install `titan-cui-browser`, build with `titanc -T browser --tree app -o out --exe out/app.mjs main`, copy `$(titanc --print-root)/lib/titan-browser/0.6/cui/` next to the page, and compose `cui.bindings.mjs` with exactly one mount profile (`cui-panel` for a page-owned canvas + textarea, recommended; `cui-page` for a trusted app that creates its own elements), plus `cui-capture` for WebGL2 screenshots and `cui-clipboard` for copy-out. Load the image with `import create from "./app.mjs"`; SQLite needs cross-origin isolation headers. `cui.files` is native-only, `file_dialog` returns `nil`, `open_url` returns `false`. `cui.web.attach_hud` draws CUI into a host page's own WebGL2 context. Never write a handwritten `bindings.js`.

## Testing

- Offscreen: `ui:frame(body)`, `ui:input_mouse_move/_button/_key/_text`, `ui:render_rgba()` (straight RGBA, like `Screenshot.rgba`); assert colors with `theme.resolve(ui, cui.COLOR_*)` probes rather than exact checksums. Offscreen tests also run in the browser target (`titanc -T browser --test`).
- Windows: the repository runs window tests on `CUI_TEST_BACKEND` (`x11` in a private Xvfb `-noreset`, `wayland` in a private headless `cage`, or `headless`), each with an empty private `XDG_RUNTIME_DIR`. Set `CUI_REQUIRE_APP=1` in required CI cells; run executables under `timeout`. `CUI_TEST_FORCE_N1=1` exercises the macOS/Windows polling loop on Linux.
- Visual proof: `CUI_SCREENSHOT=out.png ./app`.
