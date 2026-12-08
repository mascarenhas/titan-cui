# Frame loop and async

## Rules

1. **One window, one owner.** A process has at most one open `App` (`app.create` raises `app.active` while another is open; CUI's platform layers keep a single current window and OpenGL context). Only the Task that created it calls `frame`, builds widgets and takes screenshots. Other Tasks may call `request_redraw`, `quit`, `close` and the window methods (`set_title`, `size`, …). Offscreen `Context`s are not limited.
2. **The frame body never waits.** No `timer.sleep`, SQLite call, channel receive or other suspending call between two `frame()` calls. Background Tasks update your model and call `app:request_redraw()`.
3. **Scope bodies stay in their frame.** A closure container's body (`layout.column { body = ... }`, `ui:id_scope`, `overlay.dialog`, `layout.split`, …) cannot end, capture or close the frame that opened it: `frame()`, `screenshot()`, `close()`, `Context:end_frame()` and `Context:close()` raise `frame.scope` there. Call `app:quit()` to stop after the current frame.
4. **Callbacks only do their job.** Paint functions, input hooks, routes, axis labels, file lists and tree callbacks run synchronously inside a C call. Inside them, frame operations, widgets, input delivery and closing raise `callback.reentry` (`input.reentry` for `input_*`). Queries, `request_redraw` and changes to your own state are fine. See [Callbacks](callbacks.md).

Programs that import `cui.app` run `main` as an async Task (the module imports `async`), exactly as in the browser, so timers, sockets and SQLite work beside the interface.

## What `app:frame()` does (native)

`frame()` presents the previous frame (paint functions run here), waits until the next frame is due, and begins it. A paint function's error is raised right after the present, before the wait, in every mode. How it waits depends on the platform and on whether it is called from a Task; `app:wake_mode()` tells which:

| `wake_mode()` | Where | The wait |
|---|---|---|
| `"embedded"` | X11, Wayland and headless, called from the owner Task | inside the async scheduler |
| `"n1"` | Windows and macOS, called from a Task | bounded platform waits |
| `"blocking"` | an `App` created outside any Task | CUI sleeps natively |

### Embedded (X11, Wayland, headless)

CUI tells `frame()` what it would wait for: the display connection's descriptor (none on headless) and the time until the next frame is due (an animation period, a caret blink, a key repeat). `frame()` then suspends the owner Task in the scheduler on a libuv watch of that descriptor and a libuv timer, so libuv does the only blocking and every other Task, timer and socket runs while the window is idle. The wait ends when:

- input arrives on the display connection (it is then delivered, and input hooks run, inside `frame()`);
- the deadline passes;
- another Task calls `request_redraw`, `quit` or `close`, calls `request_redraw` or `request_wakeup` on the window's context (`app:ui()`; the earliest deadline wins), or calls a window method such as `set_title` (the owner then waits again).

An idle window takes no frames and no CPU. Unrelated libuv activity (other Tasks' timers and sockets) does not wake it; only a redraw request does. A frame that is due at once (continuous animation at the display rate, queued input) still lets ready Tasks, due timers and I/O run before it begins, so animation never starves the rest of the program; if one of them quits or closes the window meanwhile, `frame()` returns false instead of beginning the frame.

The wait has one owner. If the owner Task is cancelled while it waits, or the wait ends by an error, `frame()` hands CUI's prepared wait back before it raises, so the window stays usable from other Tasks (on Wayland, an abandoned prepared read would block every later display call). The libuv watch and timer belong to the `App`: `close()` closes them; an `App` dropped without `close()` has them closed by its own timer on the next loop turn after it is collected.

"Never blocks in C" refers to the idle wait. Presenting with vsync, a native file dialog and a modal OS resize loop still block the UI thread for their duration.

`async_poll_ms` and `async_idle_ms` are ignored in this mode.

### N1 (Windows, macOS)

CUI's own wait happens inside C, so while it blocks, no other Titan Task runs. Before entering it, `frame()`:

1. lets the scheduler run: one `async.yield()` for every ready Task, then a zero-length timer wait so Tasks whose timers are already due run too, then up to 6 more passes (8 total) while libuv still reports due work;
2. asks CUI to wake up within a bound: the next libuv timer deadline, capped at `async_poll_ms` (default 16 ms) when libuv has work pending, and `async_idle_ms` (default 100 ms) otherwise.

The idle cap exists because a Task that is only waiting for the scheduler (not for a timer or I/O) is invisible to libuv; without the cap it could wait until the next input event. The cost: a window rebuilds its interface about 10 times per second when idle and up to about 60 times per second while async work is pending. Setting `CUI_TEST_FORCE_N1=1` selects this mode on any platform (used to test it on Linux).

### Blocking

What matters is the Task that *calls* `frame()`. When `frame()` runs outside any Task (from a libuv callback, or a program without the async Runtime), no scheduler pass happens and CUI sleeps natively until input or its own wake-up.

## A still window

In embedded mode, `frame()` returns only on input, a redraw request or a deadline. A loop that expects frames without either (a test driving a static scene, a polling loop) must call `app:request_redraw()` first, or create the `App` with `continuous = true`. Ordinary interactive programs need neither: input and their background Tasks' `request_redraw` calls produce the frames they need.

## The browser

The browser `App` (companion rock `titan-cui-browser`) implements the same functions: `frame()` presents, suspends the calling Task until input, a redraw request, an animation frame or a deadline, and begins the next frame; `wake_mode()` returns `"browser"`. The same program runs unchanged on both targets as long as it follows the rules above.

## Screenshots

`app:screenshot()` ends the current frame and captures it as straight (not premultiplied) RGBA, like `Context:render_rgba()`; call it last in a frame body, outside closure scope bodies and callbacks. Paint functions run during the capture. Widgets called after a successful screenshot raise `frame.closed` until the next `frame()`. If the capture fails (for example on the first frame after a resize, when the previous, larger frame no longer fits), it returns `nil` and the frame stays open.
