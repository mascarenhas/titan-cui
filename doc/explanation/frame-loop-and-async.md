# Frame loop and async

## Rules

1. **One window, one owner.** A process has at most one open `App` (`app.create` raises `app.active` while another is open; CUI's platform layers keep a single current window and OpenGL context). Only the Task that created it calls `frame`, builds widgets, takes screenshots, and closes it. Offscreen `Context`s are not limited.
2. **The frame body never waits.** No `timer.sleep`, SQLite call, channel receive or other suspending call between two `frame()` calls. Background Tasks update your model and call `app:request_redraw()`.
3. **Scope bodies stay in their frame.** A closure container's body (`layout.column { body = ... }`, `ui:id_scope`, `overlay.dialog`, `layout.split`, …) cannot end, capture or close the frame that opened it: `frame()`, `screenshot()`, `close()`, `Context:end_frame()` and `Context:close()` raise `frame.scope` there. Call `app:quit()` to stop after the current frame.
4. **Paint only draws.** A `draw.canvas` paint function receives a `DrawList` and its size and draws; any other `cui` call inside it raises `draw.reentry`.

Programs that import `cui.app` run `main` as an async Task (the module imports `async`), exactly as in the browser, so timers, sockets and SQLite work beside the interface.

## What `app:frame()` does (native)

CUI's `cui_app_frame` ends the previous frame, presents it, waits for input or animation, and begins the next frame, all in one call. The wait happens inside C, so while it blocks, no other Titan Task runs. When `frame()` is called from a Task, before entering the wait it:

1. lets the scheduler run: one `async.yield()` for every ready Task, then a zero-length timer wait so Tasks whose timers are already due run too, then up to 6 more passes (8 total) while libuv still reports due work;
2. asks CUI to wake up within a bound: the next libuv timer deadline, capped at `async_poll_ms` (default 16 ms) when libuv has work pending, and `async_idle_ms` (default 100 ms) otherwise.

The idle cap exists because a Task that is only waiting for the scheduler (not for a timer or I/O) is invisible to libuv; without the cap it could wait until the next input event.

**Cost in this release:** a native window rebuilds its interface about 10 times per second when idle and up to about 60 times per second while async work is pending. CUI's software presenter skips unchanged pixels, but layout still runs. A future release replaces the bounded wait with a wake-up from libuv, removing both costs without changing the API.

What matters is the Task that *calls* `frame()`, not the one that created the `App`. When `frame()` runs outside any Task (`--no-uv-bootstrap`, embedding), no scheduler pass happens and CUI sleeps natively until input or its own wake-up.

## The browser

The browser `App` (companion rock `titan-cui-browser`) implements the same functions: `frame()` presents, suspends the calling Task until the next animation frame or timer, and begins the next frame. The same program runs unchanged on both targets as long as it follows the rules above.

## Screenshots

`app:screenshot()` ends the current frame and captures it as straight (not premultiplied) RGBA, like `Context:render_rgba()`; call it last in a frame body, outside closure scope bodies. Widgets called after a successful screenshot raise `frame.closed` until the next `frame()`. If the capture fails (for example on the first frame after a resize, when the previous, larger frame no longer fits), it returns `nil` and the frame stays open.
