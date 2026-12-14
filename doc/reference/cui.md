# `cui` reference

Core types shared by every `cui.*` module: packed `Color`s and semantic tokens, layout `Size`s, geometry records, state cells, `TextBuffer`, the `Context` (offscreen contexts and the context an `App` lends), and `Error`. The generated enum constants (`cui.BUTTON_PRIMARY`, `cui.TONE_SUCCESS`, `cui.KEY_K`, …) are summarized at the end of this page.

```titan signature
local cui = import "cui"
```

## Declarations

### `VERSION`

```titan signature
const VERSION: string = "0.4.0"
```

titan-cui version.

### `CUI_VERSION`

```titan signature
const CUI_VERSION: string = ffi.CUI_VERSION_STRING as string
```

Version of the vendored CUI library.

### `Error`

```titan signature
record Error
  const operation: string
  const message: string
end
```

Error raised by titan-cui for creation failures and misuse.
Catch it with `catch` and test `error is cui.Error`.
Module initialization registers a `__tostring` metamethod via
`string.convertible` returning `self:text()` (`"operation: message"`), so
`string.tostring`, `string.format("%s", ...)`, and uncaught errors format
cleanly on native and browser targets instead of printing
`(error object is a userdata value)`.

### `Error:text`

```titan signature
function Error:text(): string
```

`"operation: message"`, for logs.

Returns: Formatted error text.

### `Color`

```titan signature
type Color = integer
```

A color packed as `0xRRGGBBAA`. Semantic tokens (`cui.COLOR_*`) are
`(token << 24) | 0xC51D00` with alpha 0, exactly CUI's `CUI_TOKEN_COLOR`, so they
follow the theme (light/dark, accent) until the renderer resolves them.

### `TRANSPARENT`

```titan signature
const TRANSPARENT: Color = 0
```

Fully transparent.

### `rgb`

```titan signature
function rgb(hex: integer): Color
```

Opaque color from `0xRRGGBB` (`cui.rgb(0x3b82f6)`).

- `hex`: 24-bit RGB value.

Returns: Packed color with alpha 255.

### `rgba`

```titan signature
function rgba(hex: integer): Color
```

Color from `0xRRGGBBAA` (`cui.rgba(0x3b82f680)`).

- `hex`: 32-bit RGBA value.

Returns: Packed color.

### `token`

```titan signature
function token(t: Token): Color
```

The semantic color of a `cui.TOKEN_*` value (`cui.token(cui.TOKEN_ACCENT) == cui.COLOR_ACCENT`).

- `t`: Token value.

Returns: Theme-reactive color.

### `series`

```titan signature
function series(n: integer): Color
```

The `n`-th chart series color (`CUI_COLOR_SERIES(n)`): `series(0)` is the first palette color; repeats modulo six.

- `n`: Zero-based series number.

Returns: Theme-reactive color.

### `is_token`

```titan signature
function is_token(c: Color): boolean
```

Whether `c` is a semantic token rather than a literal RGBA color.

- `c`: Color.

Returns: True for `cui.COLOR_*`/`cui.token(...)` values.

### `Size`

```titan module
union Size
  fit()
  grow(weight: float)
  px(points: float)
  pct(percent: float)
end
```

A layout size along one axis.

### `FIT`

```titan signature
const FIT: Size = Size.fit()
```

Fit the content (`CUI_FIT`).

### `FILL`

```titan signature
const FILL: Size = Size.grow(1.0)
```

Take the remaining space (`CUI_FILL`).

### `px`

```titan signature
function px(points: float): Size
```

Fixed size in points; integral sizes from 0 to 512 are cached (no allocation).

- `points`: Size in logical points.

Returns: Fixed size.

### `grow`

```titan signature
function grow(weight: float): Size
```

Weighted share of the remaining space; `grow(1.0)` is `cui.FILL`.

- `weight`: Relative weight.

Returns: Growing size.

### `pct`

```titan signature
function pct(percent: float): Size
```

Percentage of the parent.

- `percent`: 0..100.

Returns: Percentage size.

### `Vec2`

```titan signature
record Vec2
  const x: float
  const y: float
end
```

A 2D vector in logical points.

### `Rect`

```titan signature
record Rect
  const x: float
  const y: float
  const w: float
  const h: float
end
```

A rectangle in logical points (window coordinates unless stated otherwise).

### `Rect:contains`

```titan signature
function Rect:contains(x: float, y: float): boolean
```

Whether the point lies inside the rectangle (left/top inclusive).

- `x`: Point x.
- `y`: Point y.

Returns: True when inside.

### `Bool`

```titan signature
record Bool
end
```

A boolean cell backed by persistent C storage (`bool *`), for state that
several widgets share or that CUI keeps a pointer to. One allocation per cell.

### `Bool.new`

```titan signature
function Bool.new(value: boolean?): Bool
```

New cell (default `false`).

- `value`: Initial value.

Returns: Cell.

### `Bool:get`

```titan signature
function Bool:get(): boolean
```

Current value.

Returns: Value.

### `Bool:set`

```titan signature
function Bool:set(value: boolean)
```

Store a value.

- `value`: New value.

### `Bool:toggle`

```titan signature
function Bool:toggle(): boolean
```

Flip the value.

Returns: The new value.

### `Int`

```titan signature
record Int
end
```

An integer cell backed by persistent C storage (`int *`).

### `Int.new`

```titan signature
function Int.new(value: integer?): Int
```

New cell (default 0).

- `value`: Initial value (must fit a C `int`).

Returns: Cell.

### `Int:get`

```titan signature
function Int:get(): integer
```

Current value.

Returns: Value.

### `Int:set`

```titan signature
function Int:set(value: integer)
```

Store a value.

- `value`: New value (must fit a C `int`).

### `Float`

```titan signature
record Float
end
```

A float cell backed by persistent C storage (`float *`, single precision).

### `Float.new`

```titan signature
function Float.new(value: float?): Float
```

New cell (default 0).

- `value`: Initial value.

Returns: Cell.

### `Float:get`

```titan signature
function Float:get(): float
```

Current value.

Returns: Value.

### `Float:set`

```titan signature
function Float:set(value: float)
```

Store a value.

- `value`: New value.

### `Double`

```titan signature
record Double
end
```

A double cell backed by persistent C storage (`double *`).

### `Double.new`

```titan signature
function Double.new(value: float?): Double
```

New cell (default 0).

- `value`: Initial value.

Returns: Cell.

### `Double:get`

```titan signature
function Double:get(): float
```

Current value.

Returns: Value.

### `Double:set`

```titan signature
function Double:set(value: float)
```

Store a value.

- `value`: New value.

### `TextBuffer`

```titan signature
record TextBuffer
end
```

Mutable UTF-8 text for CUI's text fields (`char *buf, size_t cap`).
Holds NUL-terminated C storage that persists across frames; editing normally
reuses the buffer, growing (doubling up to `max_capacity`) when an edit fills
more than half of it so the next frame has room.

### `TextBuffer.new`

```titan signature
function TextBuffer.new(text: string?, capacity: integer?, max_capacity: integer?): TextBuffer
```

New buffer holding `text`.

- `text`: Initial text (default empty).
- `capacity`: Initial capacity in bytes including the terminator (default max(256, 2 * #text + 64)).
- `max_capacity`: Growth limit in bytes (default 1 MiB).

Returns: Buffer.

### `TextBuffer:text`

```titan signature
function TextBuffer:text(): string
```

The current text (copied up to the terminator).

Returns: Text.

### `TextBuffer:len`

```titan signature
function TextBuffer:len(): integer
```

Length of the text in bytes.

Returns: Byte length.

### `TextBuffer:is_empty`

```titan signature
function TextBuffer:is_empty(): boolean
```

Whether the text is empty.

Returns: True when empty.

### `TextBuffer:capacity`

```titan signature
function TextBuffer:capacity(): integer
```

Current capacity in bytes, including the terminator.

Returns: Capacity.

### `TextBuffer:set`

```titan signature
function TextBuffer:set(text: string)
```

Replace the text; grows up to `max_capacity`, then truncates at a UTF-8 boundary. While the buffer is lent to a callback-capable CUI edit (a file browser's path while its listing runs, for example), `set`, `clear`, and another CUI edit of this buffer (a widget of another Context) raise `cui.Error` `text_buffer.leased`: CUI keeps writing the buffer's storage until its call returns.

- `text`: New text.

### `TextBuffer:clear`

```titan signature
function TextBuffer:clear()
```

Clear the text. Raises `text_buffer.leased` like `set` while the buffer is lent to a callback-capable CUI edit.

### `Context`

```titan signature
record Context
end
```

The UI context of one CUI instance. `cui.app` lends one per window
(`app:ui()`); `Context.offscreen` creates one that renders into memory with the
software renderer (tests, image export, headless tools).

### `Context.offscreen`

```titan signature
function Context.offscreen(width: integer?, height: integer?, scale: float?, theme: ThemeMode?, accent: Accent?,
                           no_default_fonts: boolean): Context
```

New offscreen context rendering with the software renderer (one thread, so
pixels are deterministic). Does not need a window system.

- `width`: Viewport width in points, 1..16384 (default 800).
- `height`: Viewport height in points, 1..16384 (default 600).
- `scale`: Pixels per point, finite in (0, 16] (default 1); each physical side must stay within 16384 pixels.
- `theme`: `cui.THEME_LIGHT` (default) or `cui.THEME_DARK`.
- `accent`: `cui.ACCENT_*` (default `cui.ACCENT_NEUTRAL`).
- `no_default_fonts`: Skip the embedded Inter/Geist/Lucide fonts.

Returns: Context; close it with `defer ui:close()`. Invalid sizes or scales raise `context.offscreen` before anything native is created.

### `Context:close`

```titan signature
function Context:close()
```

Close an offscreen context (idempotent). Borrowed contexts cannot be closed directly (`context.borrowed` while live); use the `App` or `Hud` `close` method instead. Once state and ownership prerequisites pass, calling `close` inside a closure scope body raises `frame.scope` and inside a callback raises `callback.reentry`. Images closed earlier are destroyed here.

### `Context:is_closed`

```titan signature
function Context:is_closed(): boolean
```

Whether the context was closed (always allowed).

Returns: True after close.

### `Context:set_viewport`

```titan signature
function Context:set_viewport(width: integer, height: integer, scale: float?)
```

Change the offscreen viewport (between frames). Invalid values raise `context.set_viewport` and leave the viewport unchanged.

- `width`: Width in points, 1..16384.
- `height`: Height in points, 1..16384.
- `scale`: Pixels per point, finite in (0, 16] (default: unchanged); each physical side must stay within 16384 pixels.

### `Context:begin_frame`

```titan signature
function Context:begin_frame(dt: float?)
```

Begin an offscreen frame. Images closed during the previous frame are destroyed here.

- `dt`: Seconds since the previous frame (default 1/60).

### `Context:end_frame`

```titan signature
function Context:end_frame()
```

End the offscreen frame (layout, paint functions, draw data; `render_rgba` makes pixels). Borrowed contexts raise `context.borrowed` while live. Once state and ownership prerequisites pass, calling `end_frame` inside a closure scope body raises `frame.scope` and inside a callback raises `callback.reentry`. A paint function's error is raised from here after the frame ended.

### `Context:frame`

```titan signature
function Context:frame(body: function(Context), dt: float?)
```

Run `body` between `begin_frame` and `end_frame`. When `body` raises, the scopes it left open are closed (innermost first), the frame ends, and the error propagates. When it returns with `begin_*` scopes still open, they are closed the same way, the frame ends, then `scope.unbalanced` is raised unless ending those scopes or the frame raises first (for example from a forced-end or paint callback). If a scope or frame unwinder fails before C finishes, the Context becomes broken (`context.broken`) and only `close()` and `is_closed()` stay legal.

- `body`: Builds the UI.
- `dt`: Seconds since the previous frame (default 1/60).

### `Context:render_rgba`

```titan signature
function Context:render_rgba(): string
```

Software-render the last ended frame to straight (not premultiplied) RGBA bytes (repeatable until the next frame).

Returns: `width_px * height_px * 4` bytes, rows top to bottom.

### `Context:render_size`

```titan signature
function Context:render_size(): (integer, integer)
```

Pixel size of the last ended offscreen frame.

Returns: Width and height in pixels (0, 0 before the first frame).

### `Context:input_mouse_move`

```titan signature
function Context:input_mouse_move(x: float, y: float)
```

Feed a pointer move (window points).

### `Context:input_mouse_button`

```titan signature
function Context:input_mouse_button(button: MouseButton, down: boolean)
```

Feed a mouse button change.

- `button`: `cui.MOUSE_LEFT`, `cui.MOUSE_RIGHT`, or `cui.MOUSE_MIDDLE`.
- `down`: Pressed.

### `Context:input_mouse_leave`

```titan signature
function Context:input_mouse_leave()
```

The pointer left the window.

### `Context:input_scroll`

```titan signature
function Context:input_scroll(dx: float, dy: float)
```

Feed a wheel scroll in lines (+dy scrolls up).

### `Context:input_key`

```titan signature
function Context:input_key(key: Key, down: boolean, mods: integer?)
```

Feed a key change.

- `key`: `cui.KEY_*`.
- `down`: Pressed.
- `mods`: `cui.MOD_*` bits (default 0).

### `Context:input_text`

```titan signature
function Context:input_text(utf8: string)
```

Feed committed UTF-8 text.

### `Context:input_focus`

```titan signature
function Context:input_focus(focused: boolean)
```

Feed window focus.

### `Context:input_touch`

```titan signature
function Context:input_touch(finger: integer, down: boolean, x: float, y: float)
```

Feed a touch landing or lifting. `finger` is the touch slot, 1 to `cui.TOUCH_MAX` (10); other values are ignored.

### `Context:input_touch_move`

```titan signature
function Context:input_touch_move(finger: integer, x: float, y: float)
```

Feed a touch move of slot `finger` (1-based).

### `Context:input_touch_cancel`

```titan signature
function Context:input_touch_cancel(finger: integer)
```

A system gesture stole the finger (slot `finger`, 1-based). CUI's touch-gesture recognizer tracks cancellation distinctly from a normal lift so cancelling a finger never triggers a tap, click, or scroll fling; raw `Context:touch_released(finger)` still returns `true` on the cancellation frame (`0.4.0` does not expose a separate cancelled query).

### `Context:input_pointer_kind`

```titan signature
function Context:input_pointer_kind(kind: PointerKind)
```

Set the pointer kind (`cui.POINTER_MOUSE`, `cui.POINTER_TOUCH`, or `cui.POINTER_PEN`). Passing `cui.POINTER_MOUSE` or `cui.POINTER_PEN` sets the mouse-API pointer kind (default `cui.POINTER_MOUSE`) carried by subsequent `input_mouse_move` and `input_mouse_button` calls: calling `input_pointer_kind(cui.POINTER_PEN)` once keeps `cui.POINTER_PEN` across the full pen stroke until `input_pointer_kind(cui.POINTER_MOUSE)` restores mouse. Passing `cui.POINTER_TOUCH` sets `last_pointer_kind()` only until the next mouse or touch event and does not change the mouse-API kind. Neither `input_scroll` nor `input_mouse_leave` changes `last_pointer_kind()`. Touch calls (`input_touch*`) report `cui.POINTER_TOUCH` without altering the mouse-API pointer kind, except while a mouse or pen button is held (palm isolation keeps the active `POINTER_MOUSE` or `POINTER_PEN` kind).

All `input_*` methods raise `input.reentry` inside a callback (including a helper callback). With an input hook installed, the hook runs inside input-event methods (`input_mouse_*`, `input_scroll`, `input_key`, `input_text`, `input_focus`, `input_touch*`) and its error is raised from them after the input was delivered.

### `Context:set_input_hook`

```titan signature
function Context:set_input_hook(hook: (function(InputEvent): boolean)?)
```

Install (or with nil remove) a hook that sees every input before CUI does. It runs synchronously while input is delivered (`input_*`, and `app:frame()` for window input) and returns true to consume the event. It may change application state and call `request_redraw`; widgets, frame transitions and input delivery raise inside it. Inside a hook or route, changing the hook raises `input.hook`. See [callbacks](../explanation/callbacks.md).

- `hook`: Receives a copy of each event (one `InputEvent` allocation per event; none without a hook).

### `Context:dispatch_input`

```titan signature
function Context:dispatch_input(ev: InputEvent, route: function(InputEvent): boolean)
```

Deliver one captured `KEY`, `TEXT` or `FOCUS` event through `route` (CUI's component input). Requires an open frame (`frame.closed` outside a frame); call it before building widgets. The input hook is suspended meanwhile. The route's error is raised from here.

- `ev`: The event (`cui.InputEvent { kind = ..., ... }`).
- `route`: Returns true when it handled the event (stops CUI's default actions).

### `InputEvent`

```titan signature
record InputEvent
  const kind: InputEventKind
  const x: float
  const y: float
  const dx: float
  const dy: float
  const button: MouseButton
  const key: Key
  const mods: integer
  const finger: integer
  const down: boolean
  const focused: boolean
  const text: string?
end
```

One input event, as an input hook or route sees it. Fields that do not apply to `kind` are zero. `finger` is the 1-based touch slot for `INPUT_TOUCH` and `INPUT_TOUCH_MOVE`. `text` (for `INPUT_TEXT`) is a copy that stays valid.

### `InputEvent.new`

```titan signature
function InputEvent.new(kind: InputEventKind, x: float?, y: float?, dx: float?, dy: float?, button: MouseButton?,
                        key: Key?, mods: integer?, finger: integer?, down: boolean, focused: boolean,
                        text: string?): InputEvent
```

A new event for `Context:dispatch_input`. Every field is optional except `kind`; omitted numbers are 0, omitted booleans are false and `text` stays nil.

### `FileEntry`

```titan signature
record FileEntry
  const name: string
  const dir: boolean
  const size: integer
  const modified: integer
end
```

One entry a file-list function returns for a folder: name (no path), whether it is a folder, size in bytes, and modification time in seconds since the epoch.

### `Context:viewport_size`

```titan signature
function Context:viewport_size(): Vec2
```

Drawable area in logical points.

### `Context:dpi_scale`

```titan signature
function Context:dpi_scale(): float
```

Pixels per point.

### `Context:time`

```titan signature
function Context:time(): float
```

Seconds since the context started.

### `Context:delta_time`

```titan signature
function Context:delta_time(): float
```

Seconds since the previous frame.

### `Context:frame_count`

```titan signature
function Context:frame_count(): integer
```

Frames begun so far.

### `Context:needs_redraw`

```titan signature
function Context:needs_redraw(): boolean
```

True while something animates or input is settling.

### `Context:next_wakeup`

```titan signature
function Context:next_wakeup(): float
```

Seconds until CUI wants a frame; negative means only on input.

### `Context:request_redraw`

```titan signature
function Context:request_redraw()
```

Ask for another frame as soon as possible. On a window's context (`app:ui()`) it may be called from any Task on the UI thread: a `frame()` waiting for input wakes up and begins the frame.

### `Context:request_wakeup`

```titan signature
function Context:request_wakeup(seconds: float)
```

Ask for a frame within `seconds` even without input. On a window's context it may be called from any Task on the UI thread: a waiting `frame()` re-plans, and the earliest deadline wins.

### `Context:gl_epoch`

```titan signature
function Context:gl_epoch(): integer
```

The generation of the GPU context the Context draws with, for another renderer that shares it (titan-gpu, your own OpenGL or WebGL2 code; see [sharing the GPU context](cui-draw.md#sharing-the-gpu-context)). It is positive while there is a context to share: a window's OpenGL context (`app:ui()`), the browser App's WebGL2 context, a Hud's host context. It is 0 when there is none: the software renderer, the Canvas 2D presenter, an offscreen context, a lost WebGL2 context, a native window whose display connection was lost (its OpenGL context went with it, and CUI makes no OpenGL call from then on), an abandoned Hud, a closed App or Hud.

A sharer remembers the epoch it saw and compares it before every use: any other number means the objects it made in the context are gone (the App closed, the WebGL2 context was lost and restored). Epochs are never reused, by any Context.

### `Context:gl_acquire`

```titan signature
function Context:gl_acquire(who: string): (integer, integer)
```

Take the GPU context for exclusive use, for one pass of another renderer, and give it back with `gl_release(ticket)` (`defer`). While it is held, every call that can reach the context raises `gl.busy`: frames (`app:frame()`, `Hud:begin_frame`), images and render targets, `screenshot`, `render`, `close`, and another `gl_acquire`.

- `who`: names the holder in `gl.busy` messages.

Returns: the epoch (as `gl_epoch`) and a positive ticket, never handed out before.

Raises, in this order: `gl.unavailable` when the epoch is 0; `callback.reentry` inside a CUI callback; `gl.busy` while held; `gl.wrong_task` on an App's context from a coroutine other than the Task that created the App. A Hud's context may be acquired from any coroutine: its host decides.

### `Context:gl_release`

```titan signature
function Context:gl_release(ticket: integer)
```

Give the GPU context back. Never raises: a ticket that is not the active one (already released, stale, 0) changes nothing, so a late release can never free a newer holder's context.

### `Context:gl_owns_errors`

```titan signature
function Context:gl_owns_errors(): boolean
```

Whether the GL error flag of the shared context is the Context's own: true for an App's window or canvas (a sharer may read and clear `glGetError`), false for a Hud's context, which belongs to its host (a sharer must leave the flag alone).

### `Context:key_pressed`

```titan signature
function Context:key_pressed(key: Key): boolean
```

Key pressed this frame (with repeat).

### `Context:key_down`

```titan signature
function Context:key_down(key: Key): boolean
```

Key held down.

### `Context:shortcut`

```titan signature
function Context:shortcut(mods: integer, key: Key): boolean
```

Shortcut pressed this frame, e.g. `ui:shortcut(cui.MOD_PRIMARY, cui.KEY_K)`.

### `Context:key_mods`

```titan signature
function Context:key_mods(): integer
```

Modifier bits held now (`cui.MOD_*`).

### `Context:mouse_pos`

```titan signature
function Context:mouse_pos(): Vec2
```

Pointer position in window points.

### `Context:mouse_down`

```titan signature
function Context:mouse_down(button: MouseButton): boolean
```

Mouse button held.

### `Context:mouse_clicked`

```titan signature
function Context:mouse_clicked(button: MouseButton): boolean
```

Mouse button clicked this frame.

### `Context:wants_keyboard`

```titan signature
function Context:wants_keyboard(): boolean
```

A text field has keyboard focus (do not treat typing as shortcuts).

### `Context:wants_mouse`

```titan signature
function Context:wants_mouse(): boolean
```

The pointer is over UI that takes it.

### `Context:set_cursor`

```titan signature
function Context:set_cursor(cursor: Cursor)
```

Request a cursor for this frame (`cui.CURSOR_*`).

### `Context:cursor`

```titan signature
function Context:cursor(): Cursor
```

The cursor requested for this frame.

### `Context:set_clipboard_text`

```titan signature
function Context:set_clipboard_text(text: string)
```

Set clipboard text handled by the current platform (no system access is guaranteed, especially in a browser without the clipboard grant).

### `Context:clipboard_text`

```titan signature
function Context:clipboard_text(): string
```

Read clipboard text handled by the current platform (`""` without a platform hook; no system access is guaranteed, especially in a browser without the clipboard grant).

### `Context:window_focused`

```titan signature
function Context:window_focused(): boolean
```

The window has focus.

### `Context:focused_id`

```titan signature
function Context:focused_id(): integer
```

Id of the component with keyboard focus (0 for none).

### `Context:focus_id`

```titan signature
function Context:focus_id(id: integer)
```

Give keyboard focus to a component id when it is next built (0 clears).

### `Context:dropped_file_count`

```titan signature
function Context:dropped_file_count(): integer
```

Files dropped on the window this frame (dropzones claim theirs first).

### `Context:file_drag_active`

```titan signature
function Context:file_drag_active(): boolean
```

Files are being dragged over the window (where the platform reports it).

### `Context:input_repeated`

```titan signature
function Context:input_repeated(): boolean
```

Inside a `dispatch_input` route: whether this key-down repeats a physically held key.

### `Context:key_action_down`

```titan signature
function Context:key_action_down(key: Key): boolean
```

The key is held and no component blocked its default action (`key_down` is the physical state). Keys outside `cui.KEY_*` answer false.

### `Context:is_click_on_press`

```titan signature
function Context:is_click_on_press(): boolean
```

Whether clicks currently trigger on press (`set_click_on_press`, `click_on_press_scope`).

### `Context:touch_count`

```titan signature
function Context:touch_count(): integer
```

Touches down this frame.

### `Context:touch_down`

```titan signature
function Context:touch_down(finger: integer): boolean
```

Whether touch slot `finger` is down. Touch slots are 1-based, 1 to `cui.TOUCH_MAX` (10); 0 reads the first active touch (the one that landed earliest, or on the frame the last finger lifts, that finger). Other values answer false.

### `Context:touch_pressed`

```titan signature
function Context:touch_pressed(finger: integer): boolean
```

Whether touch slot `finger` (1-based; 0 = the first active touch) landed this frame.

### `Context:touch_released`

```titan signature
function Context:touch_released(finger: integer): boolean
```

Whether touch slot `finger` (1-based; 0 = the first active touch) lifted this frame (including when cancelled by `input_touch_cancel`; `0.4.0` does not expose a separate cancelled query).

### `Context:touch_pos`

```titan signature
function Context:touch_pos(finger: integer): Vec2
```

Position of touch slot `finger` (1-based; 0 = the first active touch) in window points. A finger that lifted this frame keeps its last position for that frame, so a tap can be placed. A slot with no touch, or an invalid `finger`, answers (-1000000, -1000000).

### `Context:last_pointer_kind`

```titan signature
function Context:last_pointer_kind(): PointerKind
```

Kind of the most recent pointer input (`cui.POINTER_MOUSE`, `cui.POINTER_TOUCH`, or `cui.POINTER_PEN`).

### `Context:set_touch_gestures`

```titan signature
function Context:set_touch_gestures(enabled: boolean)
```

Enable or disable CUI's built-in touch-gesture recognizer (single-finger touch-scroll with inertia, 8-point slop deferral inside scrollable areas, axis arbitration, and 2-finger pinch-to-wheel fallback outside [`DrawList:touch_region`](cui-draw.md#drawlisttouch_region)). Enabled by default on `titan-cui` Contexts and Apps.

Use `false` only for raw-touch-only offscreen tests or custom backends that synthesize mouse events themselves. Do not disable touch gestures on browser `App`s: the browser presenter feeds touch strictly through touch slots, so disabling the recognizer makes every widget ignore touch in the browser.

### `Context:claim_touch`

```titan signature
function Context:claim_touch()
```

Claim an active pending single-finger touch gesture (for example, a drag handle inside a [`DrawList:touch_region`](cui-draw.md#drawlisttouch_region) with `yield_scroll = true`) so an enclosing scroll area does not steal it. The claim latches for the next frame's `begin_frame`, transitioning the gesture from pending to direct and replaying the press at the touch landing point before hit testing.

### `Context:title_bar_hit_test`

```titan signature
function Context:title_bar_hit_test(x: float, y: float): TitleBarHit
```

What the last frame's title bar has at (x, y) in window points, for a custom window frame: `cui.TITLE_BAR_CAPTION` (the bar's empty space and its title; moves the window), `cui.TITLE_BAR_MAXIMIZE` (the maximize button), or `cui.TITLE_BAR_NONE` (everything else, and always when no title bar was built).

### `Context:make_id`

```titan signature
function Context:make_id(str: string): integer
```

Id CUI would derive from `str` in the current id scope.

### `Context:push_id`

```titan signature
function Context:push_id(str: string)
```

Push a string onto the id stack.

### `Context:push_id_int`

```titan signature
function Context:push_id_int(value: integer)
```

Push an integer onto the id stack (list rows).

### `Context:pop_id`

```titan signature
function Context:pop_id()
```

Pop the id stack.

### `Context:id_scope`

```titan signature
function Context:id_scope(id: string, body: function())
```

Run `body` inside a string id scope.

### `Context:id_scope_int`

```titan signature
function Context:id_scope_int(value: integer, body: function())
```

Run `body` inside an integer id scope.

### `Context:last_id`

```titan signature
function Context:last_id(): integer
```

Id of the most recent component.

### `Context:last_rect`

```titan signature
function Context:last_rect(): Rect
```

Rectangle of the most recent component (latest layout).

### `Context:rect_of`

```titan signature
function Context:rect_of(id: integer): Rect
```

Rectangle of any component or box id from the latest layout.

### `Context:last_hovered`

```titan signature
function Context:last_hovered(): boolean
```

The most recent component is hovered.

### `Context:is_disabled`

```titan signature
function Context:is_disabled(): boolean
```

Inside a disabled scope.

### `Context:push_disabled`

```titan signature
function Context:push_disabled(disabled: boolean)
```

Disable (or not) the following components until `pop_disabled`.

### `Context:pop_disabled`

```titan signature
function Context:pop_disabled()
```

End the latest `push_disabled`.

### `Context:disabled_scope`

```titan signature
function Context:disabled_scope(disabled: boolean, body: function())
```

Run `body` with components disabled (or not).

### `Context:push_focus_scope`

```titan signature
function Context:push_focus_scope(id: integer, active: boolean)
```

Restrict Tab navigation to components built inside an active scope.

### `Context:pop_focus_scope`

```titan signature
function Context:pop_focus_scope()
```

End the latest `push_focus_scope`.

### `Context:focus_scope`

```titan signature
function Context:focus_scope(id: integer, active: boolean, body: function())
```

Run `body` inside a focus scope.

### `Context:set_click_on_press`

```titan signature
function Context:set_click_on_press(enabled: boolean)
```

Trigger clicks on press instead of release (persists across frames).

### `Context:push_click_on_press`

```titan signature
function Context:push_click_on_press(enabled: boolean)
```

Override click-on-press for the following components.

### `Context:pop_click_on_press`

```titan signature
function Context:pop_click_on_press()
```

End the latest `push_click_on_press`.

### `Context:click_on_press_scope`

```titan signature
function Context:click_on_press_scope(enabled: boolean, body: function())
```

Run `body` with click-on-press overridden for its components; restored when `body` returns or raises. Like every closure scope, `body` must not end the frame (`frame.scope`).


## Generated constants

Generated from the vendored headers by `tools/gen_cui_bindings.lua`; values come from the C enums, so platform-dependent ones such as `MOD_PRIMARY` are correct per target. Each named enum also has a transparent `type` alias used in signatures.

| Type | Constants |
| --- | --- |
| `cui.Accent` | `cui.ACCENT_NEUTRAL`, `cui.ACCENT_VIOLET`, `cui.ACCENT_BLUE`, `cui.ACCENT_GREEN`, `cui.ACCENT_AMBER`, `cui.ACCENT_ORANGE`, `cui.ACCENT_CORAL`, `cui.ACCENT_ROSE`, `cui.ACCENT_COUNT` |
| `cui.Align` | `cui.ALIGN_DEFAULT`, `cui.ALIGN_START`, `cui.ALIGN_CENTER`, `cui.ALIGN_END`, `cui.ALIGN_STRETCH` |
| `cui.AnnotationKind` | `cui.ANNOTATION_X`, `cui.ANNOTATION_Y`, `cui.ANNOTATION_POINT` |
| `cui.AxisUnits` | `cui.AXIS_NUMBER`, `cui.AXIS_HOURS` |
| `cui.BoardCap` | `cui.BOARD_CAP_NONE`, `cui.BOARD_CAP_ARROW`, `cui.BOARD_CAP_DOT` |
| `cui.BoardDash` | `cui.BOARD_SOLID`, `cui.BOARD_DASHED`, `cui.BOARD_DOTTED` |
| `cui.BoardPath` | `cui.BOARD_CURVE`, `cui.BOARD_STRAIGHT`, `cui.BOARD_ELBOW` |
| `cui.ButtonVariant` | `cui.BUTTON_DEFAULT`, `cui.BUTTON_SECONDARY`, `cui.BUTTON_PRIMARY`, `cui.BUTTON_OUTLINE`, `cui.BUTTON_GHOST`, `cui.BUTTON_DANGER`, `cui.BUTTON_LINK` |
| `cui.ControlSize` | `cui.SIZE_MD`, `cui.SIZE_SM`, `cui.SIZE_LG` |
| `cui.Cursor` | `cui.CURSOR_ARROW`, `cui.CURSOR_HAND`, `cui.CURSOR_TEXT`, `cui.CURSOR_RESIZE_EW`, `cui.CURSOR_RESIZE_NS`, `cui.CURSOR_MOVE`, `cui.CURSOR_NOT_ALLOWED`, `cui.CURSOR_COUNT` |
| `cui.CurveMode` | `cui.CURVE_SMOOTH`, `cui.CURVE_FREE`, `cui.CURVE_LINEAR`, `cui.CURVE_STEP` |
| `cui.Density` | `cui.DENSITY_DEFAULT`, `cui.DENSITY_TOUCH` |
| `cui.DiffMode` | `cui.DIFF_SPLIT`, `cui.DIFF_INLINE` |
| `cui.DiffRowKind` | `cui.DIFF_ROW_SAME`, `cui.DIFF_ROW_REMOVED`, `cui.DIFF_ROW_ADDED`, `cui.DIFF_ROW_CHANGED`, `cui.DIFF_ROW_FOLD` |
| `cui.Dir` | `cui.COLUMN`, `cui.ROW`, `cui.STACK`, `cui.GRID` |
| `cui.Direction` | `cui.DIRECTION_INHERIT`, `cui.DIRECTION_LTR`, `cui.DIRECTION_RTL`, `cui.DIRECTION_AUTO` |
| `cui.Elevation` | `cui.ELEVATION_NONE`, `cui.ELEVATION_RESTING`, `cui.ELEVATION_RAISED`, `cui.ELEVATION_FLOATING` |
| `cui.FormatAlign` | `cui.FORMAT_ALIGN_LEFT`, `cui.FORMAT_ALIGN_CENTER`, `cui.FORMAT_ALIGN_RIGHT`, `cui.FORMAT_ALIGN_JUSTIFY` |
| `cui.FormatList` | `cui.FORMAT_LIST_NONE`, `cui.FORMAT_LIST_BULLETS`, `cui.FORMAT_LIST_NUMBERS`, `cui.FORMAT_LIST_CHECKS` |
| `cui.GanttState` | `cui.GANTT_AUTO`, `cui.GANTT_DONE`, `cui.GANTT_ACTIVE`, `cui.GANTT_PLANNED` |
| `cui.GaugeStyle` | `cui.GAUGE_AUTO`, `cui.GAUGE_ARC`, `cui.GAUGE_SEGMENTS`, `cui.GAUGE_RING` |
| `cui.GradientTrack` | `cui.GRADIENT_HUE`, `cui.GRADIENT_TEMPERATURE`, `cui.GRADIENT_OPACITY` |
| `cui.HttpMethod` | `cui.HTTP_GET`, `cui.HTTP_POST`, `cui.HTTP_PUT`, `cui.HTTP_PATCH`, `cui.HTTP_DELETE`, `cui.HTTP_HEAD`, `cui.HTTP_OPTIONS` |
| `cui.InputEventKind` | `cui.INPUT_MOUSE_MOVE`, `cui.INPUT_MOUSE_BUTTON`, `cui.INPUT_MOUSE_LEAVE`, `cui.INPUT_SCROLL`, `cui.INPUT_KEY`, `cui.INPUT_TEXT`, `cui.INPUT_FOCUS`, `cui.INPUT_TOUCH`, `cui.INPUT_TOUCH_MOVE` |
| `cui.JobStatus` | `cui.JOB_PENDING`, `cui.JOB_RUNNING`, `cui.JOB_PASSED`, `cui.JOB_FAILED`, `cui.JOB_SKIPPED`, `cui.JOB_CANCELED` |
| `cui.Justify` | `cui.JUSTIFY_START`, `cui.JUSTIFY_CENTER`, `cui.JUSTIFY_END`, `cui.JUSTIFY_BETWEEN`, `cui.JUSTIFY_AROUND` |
| `cui.Key` | `cui.KEY_NONE`, `cui.KEY_TAB`, `cui.KEY_ENTER`, `cui.KEY_ESCAPE`, `cui.KEY_BACKSPACE`, `cui.KEY_DELETE`, `cui.KEY_SPACE`, `cui.KEY_LEFT`, `cui.KEY_RIGHT`, `cui.KEY_UP`, `cui.KEY_DOWN`, `cui.KEY_HOME` … (75 total) |
| `cui.LoaderStyle` | `cui.LOADER_DOTS`, `cui.LOADER_BARS`, `cui.LOADER_PULSE`, `cui.LOADER_ORBIT`, `cui.LOADER_GRID` |
| `cui.LogLevel` | `cui.LOG_TRACE`, `cui.LOG_DEBUG`, `cui.LOG_INFO`, `cui.LOG_WARN`, `cui.LOG_ERROR`, `cui.LOG_LEVEL_COUNT` |
| `cui.Mod` | `cui.MOD_SHIFT`, `cui.MOD_CTRL`, `cui.MOD_ALT`, `cui.MOD_SUPER` |
| `cui.MouseButton` | `cui.MOUSE_LEFT`, `cui.MOUSE_RIGHT`, `cui.MOUSE_MIDDLE` |
| `cui.Placement` | `cui.PLACE_BOTTOM_START`, `cui.PLACE_BOTTOM`, `cui.PLACE_BOTTOM_END`, `cui.PLACE_TOP_START`, `cui.PLACE_TOP`, `cui.PLACE_TOP_END`, `cui.PLACE_RIGHT_START`, `cui.PLACE_LEFT_START`, `cui.PLACE_RIGHT`, `cui.PLACE_LEFT` |
| `cui.PointerKind` | `cui.POINTER_MOUSE`, `cui.POINTER_TOUCH`, `cui.POINTER_PEN` |
| `cui.QueryType` | `cui.QUERY_TEXT`, `cui.QUERY_NUMBER`, `cui.QUERY_CHOICE`, `cui.QUERY_BOOL` |
| `cui.Severity` | `cui.SEVERITY_ERROR`, `cui.SEVERITY_WARNING`, `cui.SEVERITY_INFO`, `cui.SEVERITY_HINT` |
| `cui.Side` | `cui.SIDE_RIGHT`, `cui.SIDE_LEFT`, `cui.SIDE_BOTTOM`, `cui.SIDE_TOP` |
| `cui.SpinnerStyle` | `cui.SPINNER_ARC`, `cui.SPINNER_COMET`, `cui.SPINNER_DOT_MATRIX`, `cui.SPINNER_FILL_DRAIN`, `cui.SPINNER_RADAR`, `cui.SPINNER_RIPPLE`, `cui.SPINNER_UPLOAD`, `cui.SPINNER_DOWNLOAD`, `cui.SPINNER_TRANSFER`, `cui.SPINNER_ORBIT`, `cui.SPINNER_BOUNCE`, `cui.SPINNER_SCAN` … (15 total) |
| `cui.Status` | `cui.STATUS_IDLE`, `cui.STATUS_BUSY`, `cui.STATUS_SUCCESS`, `cui.STATUS_ERROR` |
| `cui.TabsVariant` | `cui.TABS_UNDERLINE`, `cui.TABS_PILL` |
| `cui.TagStatus` | `cui.TAG_PENDING`, `cui.TAG_IN_PROGRESS`, `cui.TAG_SUBMITTED`, `cui.TAG_IN_REVIEW`, `cui.TAG_SUCCESS`, `cui.TAG_FAILED`, `cui.TAG_EXPIRED`, `cui.TAG_CUSTOM` |
| `cui.TaskStatus` | `cui.TASK_PENDING`, `cui.TASK_RUNNING`, `cui.TASK_DONE`, `cui.TASK_FAILED`, `cui.TASK_SKIPPED` |
| `cui.TextAlign` | `cui.TEXT_START`, `cui.TEXT_CENTER`, `cui.TEXT_RIGHT`, `cui.TEXT_LEFT`, `cui.TEXT_END` |
| `cui.ThemeMode` | `cui.THEME_LIGHT`, `cui.THEME_DARK` |
| `cui.TimelineRuler` | `cui.TIMELINE_FRAMES`, `cui.TIMELINE_SECONDS`, `cui.TIMELINE_TIMECODE` |
| `cui.TitleBarHit` | `cui.TITLE_BAR_NONE`, `cui.TITLE_BAR_CAPTION`, `cui.TITLE_BAR_MAXIMIZE` |
| `cui.Token` | `cui.TOKEN_NONE`, `cui.TOKEN_BACKGROUND`, `cui.TOKEN_SURFACE`, `cui.TOKEN_SURFACE_RAISED`, `cui.TOKEN_SURFACE_MUTED`, `cui.TOKEN_FOREGROUND`, `cui.TOKEN_TEXT_SECONDARY`, `cui.TOKEN_TEXT_MUTED`, `cui.TOKEN_BORDER`, `cui.TOKEN_BORDER_SUBTLE`, `cui.TOKEN_BORDER_STRONG`, `cui.TOKEN_ACCENT` … (36 total) |
| `cui.Tone` | `cui.TONE_NEUTRAL`, `cui.TONE_INFO`, `cui.TONE_SUCCESS`, `cui.TONE_WARNING`, `cui.TONE_DANGER`, `cui.TONE_VIOLET`, `cui.TONE_TEAL`, `cui.TONE_ROSE`, `cui.TONE_ACCENT` |
| `cui.ToolbarStyle` | `cui.TOOLBAR_PLAIN`, `cui.TOOLBAR_GROUPED`, `cui.TOOLBAR_FLOATING` |
| `cui.VoiceOwner` | `cui.VOICE_YOU`, `cui.VOICE_REPLY` |
| `cui.VoiceState` | `cui.VOICE_IDLE`, `cui.VOICE_LISTENING`, `cui.VOICE_THINKING`, `cui.VOICE_SPEAKING`, `cui.VOICE_MUTED` |
| `cui.WindowButton` | `cui.WINDOW_BUTTON_MINIMIZE`, `cui.WINDOW_BUTTON_MAXIMIZE`, `cui.WINDOW_BUTTON_RESTORE`, `cui.WINDOW_BUTTON_CLOSE` |

Other constants (unnamed enums, color tokens, macros): `cui.FONT_BODY`, `cui.FONT_MEDIUM`, `cui.FONT_DISPLAY`, `cui.FONT_MONO`, `cui.FONT_ICONS`, `cui.CHANGED`, `cui.SUBMITTED`, `cui.FOCUSED`, `cui.BLURRED`, `cui.TOUR_NONE`, `cui.TOUR_NEXT`, `cui.TOUR_BACK`, `cui.TOUR_DONE`, `cui.TOUR_SKIPPED`, `cui.TREE_HAS_CHILDREN`, `cui.TREE_OPEN`, `cui.TREE_SELECTED`, `cui.TREE_LOADING`, `cui.TREE_DROP_BEFORE`, `cui.TREE_DROP_INSIDE`, `cui.TREE_DROP_AFTER`, `cui.DIFF_IGNORE_EOL`, `cui.COMMENT_LIKE`, `cui.COMMENT_REPLY`, `cui.PLAYER_TOGGLE`, `cui.PLAYER_PREV`, `cui.PLAYER_NEXT`, `cui.PLAYER_SEEK`, `cui.PLAYER_SPEED`, `cui.RESPONSE_COPY`, `cui.RESPONSE_REGENERATE`, `cui.RESPONSE_UP`, `cui.RESPONSE_DOWN`, `cui.RESPONSE_SHARE`, `cui.COMPOSER_SEND`, `cui.COMPOSER_STOP`, `cui.COMPOSER_ATTACH`, `cui.COMPOSER_REMOVE`, `cui.COMPOSER_MODEL`, `cui.COMPOSER_RECORD` … (91 total).
