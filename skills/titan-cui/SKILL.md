---
name: titan-cui
description: Build, review, and test native desktop GUIs in Titan 0.6 with titan-cui 0.1 (cui, cui.app, cui.layout, cui.theme, cui.draw, cui.files, cui.icons, cui.controls, cui.inputs, cui.overlay), the header-free bindings to the CUI immediate-mode C99 library. Covers the frame loop and async rules, named options, value/cell out-parameters, begin/end + defer vs closure scopes, TextBuffer, record-and-replay canvases, ownership (close/defer, borrowed contexts, images), offscreen and window tests, SQLite persistence through a writer Task, and static linking. Load alongside titan-programmer (and titan-async / titan-sqlite3 when used).
---

# Using `titan-cui`

Load `titan-programmer` first for Titan syntax. Draft for titan-cui 0.1 (Phase 1, native targets); the browser companion `titan-cui-browser` follows.

## Navigate the manual

When installed via LuaRocks, `doc/` and `skills/` sit side by side in the rock directory (`luarocks show --rock-dir titan-cui`).

| Need | Read |
| --- | --- |
| Module map, platforms | [`doc/index.md`](../../doc/index.md) |
| First window step by step | [`doc/tutorials/first-window.md`](../../doc/tutorials/first-window.md) |
| Install, backends, `--static` flags | [`doc/how-to/install-and-build.md`](../../doc/how-to/install-and-build.md) |
| SQLite persistence without blocking frames | [`doc/how-to/persist-with-sqlite.md`](../../doc/how-to/persist-with-sqlite.md) |
| Offscreen and window tests | [`doc/how-to/test-offscreen.md`](../../doc/how-to/test-offscreen.md) |
| Names, parameters, out-parameters, scopes | [`doc/explanation/binding-conventions.md`](../../doc/explanation/binding-conventions.md) |
| Frame loop, async rules, idle cost | [`doc/explanation/frame-loop-and-async.md`](../../doc/explanation/frame-loop-and-async.md) |
| close/defer, borrowed contexts, images | [`doc/explanation/ownership-and-lifetimes.md`](../../doc/explanation/ownership-and-lifetimes.md) |
| Exact signatures | `doc/reference/cui*.md` |

## Mandatory rules

1. **Header-free.** Application code never writes `foreign import` and never passes `-I`; it uses `cui.Color`, `cui.Size`, `cui.Rect`, cells and records only.
2. **Close with `defer`, one window at a time.** `const window = app.create {...}` then `defer window:close()`; offscreen: `const ui = cui.Context.offscreen(w, h)` then `defer ui:close()`. Never close or frame the context lent by `window:ui()`. A process has at most one open `App` (`app.create` raises `app.active` until the previous one is closed); offscreen contexts are unlimited.
3. **The frame body never waits.** No `timer.sleep`, SQLite, channel receive or other suspending call between two `window:frame()` calls. Background Tasks update the model and call `window:request_redraw()`. Slow work goes through a non-waiting queue (see the todo-cui `writer`).
4. **Named options or positional required parameters, never mixed.** `controls.button(ui, "OK")` or `controls.button { ui = ui, label = "OK", variant = cui.BUTTON_PRIMARY }`.
5. **Out-parameters return values.** `local changed, v = controls.checkbox(ui, label, value)`; store `v` back. Use `value_cell = cui.Bool(...)` (cells) for shared state. Never pass both forms. Indexes are 1-based (`0` = none).
6. **Scopes.** Use `layout.begin_row {...}` + `defer layout.end_row(ui)` in hot loops or when you need `break`/`return`; `layout.column { ..., body = function () ... end }` elsewhere. Conditional scopes: `if overlay.begin_dialog {...} then defer overlay.end_dialog(ui) ... end`. Never end, capture or close the frame inside a scope body (`frame.scope`); use `window:quit()` there.
7. **Canvases only draw.** In `draw.canvas(ui, id, w, h, function (d, w, h) ... end)` use only `d:*` methods in canvas-local points; read `ui:time()` etc. before the call. Never keep `d`.
8. **Give boxes explicit ids** when you need `ui:rect_of(id)`; `ui:last_rect()` reports the last component.

## Testing

- Offscreen: `ui:frame(body)`, `ui:input_mouse_move/_button/_key/_text`, `ui:render_rgba()` (straight RGBA, like `Screenshot.rgba`); assert colors with `theme.resolve(ui, cui.COLOR_*)` probes rather than exact checksums.
- Windows: X11 tests run in Xvfb with `-noreset`; headless builds need nothing. Set `CUI_REQUIRE_APP=1` in required CI cells; run executables under `timeout`.
- Visual proof: `CUI_SCREENSHOT=out.png ./app`.

## Static linking on Titan 0.6.4

Add the platform libraries: x11 `-l X11 -l m -l dl -l pthread`, headless `-l m -l pthread`, macOS `--ldflag=-framework --ldflag=Cocoa ...` (see the install how-to).
