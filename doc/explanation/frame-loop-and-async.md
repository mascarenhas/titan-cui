# Frame loop and async

## Rules

1. **One window, one owner.** A process has at most one open `App` (`app.create` raises `app.active` while another is open; CUI's platform layers keep a single current window and OpenGL context). `frame` belongs to the creating Task when one exists (a Task-owned native or browser App rejects other callers with `app.owner`); keep widget building and screenshot capture on that owner Task as application discipline. Other Tasks may call `request_redraw`, `quit`, `close`, and non-framing window methods (`set_title`, `size`, …). Offscreen `Context`s are not limited.
2. **The frame body never waits.** No `timer.sleep`, SQLite call, channel receive or other suspending call between two `frame()` calls. Background Tasks update your model and call `app:request_redraw()`.
3. **Scope bodies stay in their frame.** A closure container's body (`layout.column { body = ... }`, `ui:id_scope`, `overlay.dialog`, `layout.split`, …) cannot end, capture, or close the frame that opened it: on an eligible receiver, `frame()`, `screenshot()`, `close()`, `Context:end_frame()`, and `Context:close()` raise `frame.scope` (borrowed Contexts check borrowed ownership first and raise `context.borrowed` while live). Call `app:quit()` to stop after the current frame.
4. **Callbacks only do their job.** Paint functions, input hooks, routes, axis labels, file lists and tree callbacks run synchronously inside a C call. Inside them, frame operations, widgets, input delivery and closing raise `callback.reentry` (`input.reentry` for `input_*`). Queries, `request_redraw` and changes to your own state are fine. See [Callbacks](callbacks.md).

Programs that import `cui.app` run `main` as an async Task (the module imports `async`), so timers and supported async I/O work beside the interface (subject to each target's standard-library support; for example, the browser target does not provide raw sockets).

## What `app:frame()` does (native)

`frame()` presents the previous frame (paint functions run here), waits until the next frame is due, and begins it. A paint function's error is raised right after the present, before the wait, in every mode. How it waits depends on the platform and on whether it is called from a Task; `app:wake_mode()` tells which:

| `wake_mode()` | Where | The wait |
|---|---|---|
| `"embedded"` | X11, Wayland and headless, called from the owner Task | inside the async scheduler |
| `"n1"` | Windows and macOS, called from a Task | bounded platform waits |
| `"blocking"` | an `App` created outside any Task | CUI sleeps natively |

### Embedded (X11, Wayland, headless)

CUI tells `frame()` what it would wait for: the display connection's descriptor (none on headless) and the time until the next frame is due (an animation period, a caret blink, a key repeat). `frame()` then suspends the owner Task in the scheduler on a libuv watch of that descriptor and a libuv timer, so libuv does the only blocking and every other Task, timer and socket runs while the window waits. The wait ends when:

- input arrives on the display connection (it is then delivered, and input hooks run, inside `frame()`);
- the deadline passes;
- another Task calls `request_redraw`, `quit` or `close`, calls `request_redraw` or `request_wakeup` on the window's context (`app:ui()`; the earliest deadline wins), or calls a window method such as `set_title` (the owner then waits again).

The embedded wait avoids periodic UI frames while idle (not necessarily all timer activity or CPU in the runtime). Unrelated libuv activity (other Tasks' timers and sockets) does not trigger UI frames unless a redraw is requested. A frame that is due at once (continuous animation at the display rate, queued input) still lets ready Tasks, due timers and I/O run before it begins, so animation never starves the rest of the program; if one of them quits or closes the window meanwhile, `frame()` returns false instead of beginning the frame.

The wait has one owner. If the owner Task is cancelled while it waits, or the wait ends by an error, `frame()` hands CUI's prepared wait back before it raises, so the window stays usable from other Tasks (on Wayland, an abandoned prepared read would block every later display call). The libuv watch and timer belong to the `App`: `close()` closes them; an `App` dropped without `close()` has them closed by its own timer on the next loop turn after it is collected.

"Never blocks in C" refers to the idle wait. Presenting with vsync, a native file dialog and a modal OS resize loop still block the UI thread for their duration.

`async_poll_ms` and `async_idle_ms` are ignored in this mode.

### N1 (Windows, macOS)

CUI's own wait happens inside C, so while it blocks, no other Titan Task runs. Before entering it, `frame()`:

1. lets the scheduler run: one `async.yield()` for every ready Task, then a zero-length timer wait so Tasks whose timers are already due run too, then up to 6 more passes (8 total) while libuv still reports due work;
2. asks CUI to wake up within a bound: the next libuv timer deadline, capped at `async_poll_ms` (default 16 ms) when libuv has work pending, and `async_idle_ms` (default 100 ms) otherwise.

The idle cap exists because a Task that is only waiting for the scheduler (not for a timer or I/O) is invisible to libuv; without the cap it could wait until the next input event. The cost: the loop caps its wait at `async_idle_ms` (default 100 ms) while idle and `async_poll_ms` (default 16 ms) while async work is pending (nominal cap timings, not guaranteed frame rates). Setting `CUI_TEST_FORCE_N1=1` selects this mode on native platforms (used to test it on Linux).

### Blocking

A native App created outside a Task can call `frame()` outside a Task, where no scheduler pass happens and CUI waits natively until input or its own wake-up. An App created in a Task rejects calls outside that Task (`app.owner`). In the browser, `frame()` requires its owner Task.

## A still window

In embedded mode, `frame()` returns only on input, a redraw request, a deadline, or `quit`/`close`. Active touch-scroll drags and post-release inertia keep `ui:needs_redraw()` true until velocity settles or stops at the scroll bounds, after which the loop returns to sleeping idle with zero redraws. Native window close requests with `app:set_intercept_close(true)` also wake the loop while leaving `frame()` returning `true`, so the frame body can inspect `app:close_requested()` and prompt before calling `app:quit()`. A loop that expects frames without those (a test driving a static scene, a polling loop) must call `app:request_redraw()` first, or create the `App` with `continuous = true`. Ordinary interactive programs need neither: input and their background Tasks' `request_redraw` calls produce the frames they need.

## The browser

The browser `App` (companion rock `titan-cui-browser`) implements the same functions: `frame()` presents, suspends the calling Task until input, a redraw request, an animation frame or a deadline, and begins the next frame; `wake_mode()` returns `"browser"`. The same program runs unchanged on both targets as long as it follows the rules above.

## Screenshots

`app:screenshot()` captures the frame as straight (not premultiplied) RGBA, like `Context:render_rgba()`; call it last in a frame body, outside closure scope bodies and callbacks. Paint functions run during the capture. On the browser target, `screenshot()` ends the frame even if no image comes back (`nil`); on native targets, it ends the frame on capture (including when a size mismatch returns `nil` after frame completion) and leaves the frame open only when capture did not reach frame completion. Widgets called after the frame has ended raise `frame.closed` until the next `frame()`.
