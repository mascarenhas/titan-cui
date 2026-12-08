# `cui` reference

Core types shared by every `cui.*` module: packed `Color`s and semantic tokens, layout `Size`s, geometry records, state cells, `TextBuffer`, the `Context` (offscreen contexts and the context an `App` lends), and `Error`. The generated enum constants (`cui.BUTTON_PRIMARY`, `cui.TONE_SUCCESS`, `cui.KEY_K`, …) are summarized at the end of this page.

```titan
local cui = import "cui"
```

## Declarations

### `VERSION`

```titan
const VERSION: string = "0.1.0"
```

titan-cui version.

### `CUI_VERSION`

```titan
const CUI_VERSION: string = ffi.CUI_VERSION_STRING as string
```

Version of the vendored CUI library.

### `Error`

```titan
record Error
  const operation: string
  const message: string
end
```

Error raised by titan-cui for creation failures and misuse.
Catch it with `catch` and test `error is cui.Error`.

### `Error:text`

```titan
function Error:text(): string
```

`"operation: message"`, for logs.

Returns: Formatted error text.

### `Color`

```titan
type Color = integer
```

A color packed as `0xRRGGBBAA`. Semantic tokens (`cui.COLOR_*`) are
`(token << 24) | 0xC51D00` with alpha 0, exactly CUI's `CUI_TOKEN_COLOR`, so they
follow the theme (light/dark, accent) until the renderer resolves them.

### `TRANSPARENT`

```titan
const TRANSPARENT: Color = 0
```

Fully transparent.

### `rgb`

```titan
function rgb(hex: integer): Color
```

Opaque color from `0xRRGGBB` (`cui.rgb(0x3b82f6)`).

- `hex`: 24-bit RGB value.

Returns: Packed color with alpha 255.

### `rgba`

```titan
function rgba(hex: integer): Color
```

Color from `0xRRGGBBAA` (`cui.rgba(0x3b82f680)`).

- `hex`: 32-bit RGBA value.

Returns: Packed color.

### `token`

```titan
function token(t: Token): Color
```

The semantic color of a `cui.TOKEN_*` value (`cui.token(cui.TOKEN_ACCENT) == cui.COLOR_ACCENT`).

- `t`: Token value.

Returns: Theme-reactive color.

### `series`

```titan
function series(n: integer): Color
```

The `n`-th chart series color (`CUI_COLOR_SERIES(n)`): series 1..6, repeating.

- `n`: Series number from 0.

Returns: Theme-reactive color.

### `is_token`

```titan
function is_token(c: Color): boolean
```

Whether `c` is a semantic token rather than a literal RGBA color.

- `c`: Color.

Returns: True for `cui.COLOR_*`/`cui.token(...)` values.

### `Size`

```titan
union Size
  fit()
  grow(weight: float)
  px(points: float)
  pct(percent: float)
end
```

A layout size along one axis.

### `FIT`

```titan
const FIT: Size = Size.fit()
```

Fit the content (`CUI_FIT`).

### `FILL`

```titan
const FILL: Size = Size.grow(1.0)
```

Take the remaining space (`CUI_FILL`).

### `px`

```titan
function px(points: float): Size
```

Fixed size in points; integral sizes from 0 to 512 are cached (no allocation).

- `points`: Size in logical points.

Returns: Fixed size.

### `grow`

```titan
function grow(weight: float): Size
```

Weighted share of the remaining space; `grow(1.0)` is `cui.FILL`.

- `weight`: Relative weight.

Returns: Growing size.

### `pct`

```titan
function pct(percent: float): Size
```

Percentage of the parent.

- `percent`: 0..100.

Returns: Percentage size.

### `Vec2`

```titan
record Vec2
  const x: float
  const y: float
end
```

A 2D vector in logical points.

### `Rect`

```titan
record Rect
  const x: float
  const y: float
  const w: float
  const h: float
end
```

A rectangle in logical points (window coordinates unless stated otherwise).

### `Rect:contains`

```titan
function Rect:contains(x: float, y: float): boolean
```

Whether the point lies inside the rectangle (left/top inclusive).

- `x`: Point x.
- `y`: Point y.

Returns: True when inside.

### `Bool`

```titan
record Bool
end
```

A boolean cell backed by persistent C storage (`bool *`), for state that
several widgets share or that CUI keeps a pointer to. One allocation per cell.

### `Bool.new`

```titan
function Bool.new(value: boolean?): Bool
```

New cell (default `false`).

- `value`: Initial value.

Returns: Cell.

### `Bool:get`

```titan
function Bool:get(): boolean
```

Current value.

Returns: Value.

### `Bool:set`

```titan
function Bool:set(value: boolean)
```

Store a value.

- `value`: New value.

### `Bool:toggle`

```titan
function Bool:toggle(): boolean
```

Flip the value.

Returns: The new value.

### `Int`

```titan
record Int
end
```

An integer cell backed by persistent C storage (`int *`).

### `Int.new`

```titan
function Int.new(value: integer?): Int
```

New cell (default 0).

- `value`: Initial value (must fit a C `int`).

Returns: Cell.

### `Int:get`

```titan
function Int:get(): integer
```

Current value.

Returns: Value.

### `Int:set`

```titan
function Int:set(value: integer)
```

Store a value.

- `value`: New value (must fit a C `int`).

### `Float`

```titan
record Float
end
```

A float cell backed by persistent C storage (`float *`, single precision).

### `Float.new`

```titan
function Float.new(value: float?): Float
```

New cell (default 0).

- `value`: Initial value.

Returns: Cell.

### `Float:get`

```titan
function Float:get(): float
```

Current value.

Returns: Value.

### `Float:set`

```titan
function Float:set(value: float)
```

Store a value.

- `value`: New value.

### `Double`

```titan
record Double
end
```

A double cell backed by persistent C storage (`double *`).

### `Double.new`

```titan
function Double.new(value: float?): Double
```

New cell (default 0).

- `value`: Initial value.

Returns: Cell.

### `Double:get`

```titan
function Double:get(): float
```

Current value.

Returns: Value.

### `Double:set`

```titan
function Double:set(value: float)
```

Store a value.

- `value`: New value.

### `TextBuffer`

```titan
record TextBuffer
end
```

Mutable UTF-8 text for CUI's text fields (`char *buf, size_t cap`).
Holds NUL-terminated C storage that persists across frames; typing never
allocates. The buffer grows (doubling up to `max_capacity`) when an edit fills
more than half of it, so the next frame has room.

### `TextBuffer.new`

```titan
function TextBuffer.new(text: string?, capacity: integer?, max_capacity: integer?): TextBuffer
```

New buffer holding `text`.

- `text`: Initial text (default empty).
- `capacity`: Initial capacity in bytes including the terminator (default max(256, 2 * #text + 64)).
- `max_capacity`: Growth limit in bytes (default 1 MiB).

Returns: Buffer.

### `TextBuffer:text`

```titan
function TextBuffer:text(): string
```

The current text (copied up to the terminator).

Returns: Text.

### `TextBuffer:len`

```titan
function TextBuffer:len(): integer
```

Length of the text in bytes.

Returns: Byte length.

### `TextBuffer:is_empty`

```titan
function TextBuffer:is_empty(): boolean
```

Whether the text is empty.

Returns: True when empty.

### `TextBuffer:capacity`

```titan
function TextBuffer:capacity(): integer
```

Current capacity in bytes, including the terminator.

Returns: Capacity.

### `TextBuffer:set`

```titan
function TextBuffer:set(text: string)
```

Replace the text; grows up to `max_capacity`, then truncates at a UTF-8 boundary.

- `text`: New text.

### `TextBuffer:clear`

```titan
function TextBuffer:clear()
```

Clear the text.

### `Context`

```titan
record Context
end
```

The UI context of one CUI instance. `cui.app` lends one per window
(`app:ui()`); `Context.offscreen` creates one that renders into memory with the
software renderer (tests, image export, headless tools).

### `Context.offscreen`

```titan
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

```titan
function Context:close()
```

Close an offscreen context (idempotent). Contexts lent by an App are closed by the App. Inside a closure scope body it raises `frame.scope`; inside a callback, `callback.reentry`. Images closed earlier are destroyed here.

### `Context:is_closed`

```titan
function Context:is_closed(): boolean
```

Whether the context was closed (always allowed).

Returns: True after close.

### `Context:set_viewport`

```titan
function Context:set_viewport(width: integer, height: integer, scale: float?)
```

Change the offscreen viewport (between frames). Invalid values raise `context.set_viewport` and leave the viewport unchanged.

- `width`: Width in points, 1..16384.
- `height`: Height in points, 1..16384.
- `scale`: Pixels per point, finite in (0, 16] (default: unchanged); each physical side must stay within 16384 pixels.

### `Context:begin_frame`

```titan
function Context:begin_frame(dt: float?)
```

Begin an offscreen frame. Images closed during the previous frame are destroyed here.

- `dt`: Seconds since the previous frame (default 1/60).

### `Context:end_frame`

```titan
function Context:end_frame()
```

End the offscreen frame (layout, paint functions, draw data; `render_rgba` makes pixels). Inside a closure scope body it raises `frame.scope`; inside a callback, `callback.reentry`. A paint function's error is raised from here after the frame ended.

### `Context:frame`

```titan
function Context:frame(body: function(Context), dt: float?)
```

Run `body` between `begin_frame` and `end_frame` (the frame also ends on raise).

- `body`: Builds the UI.
- `dt`: Seconds since the previous frame (default 1/60).

### `Context:render_rgba`

```titan
function Context:render_rgba(): string
```

Software-render the last ended frame to straight (not premultiplied) RGBA bytes (repeatable until the next frame).

Returns: `width_px * height_px * 4` bytes, rows top to bottom.

### `Context:render_size`

```titan
function Context:render_size(): (integer, integer)
```

Pixel size of the last ended offscreen frame.

Returns: Width and height in pixels (0, 0 before the first frame).

### `Context:input_mouse_move`

```titan
function Context:input_mouse_move(x: float, y: float)
```

Feed a pointer move (window points).

### `Context:input_mouse_button`

```titan
function Context:input_mouse_button(button: MouseButton, down: boolean)
```

Feed a mouse button change.

- `button`: `cui.MOUSE_LEFT`, `cui.MOUSE_RIGHT`, or `cui.MOUSE_MIDDLE`.
- `down`: Pressed.

### `Context:input_mouse_leave`

```titan
function Context:input_mouse_leave()
```

The pointer left the window.

### `Context:input_scroll`

```titan
function Context:input_scroll(dx: float, dy: float)
```

Feed a wheel scroll in lines (+dy scrolls up).

### `Context:input_key`

```titan
function Context:input_key(key: Key, down: boolean, mods: integer?)
```

Feed a key change.

- `key`: `cui.KEY_*`.
- `down`: Pressed.
- `mods`: `cui.MOD_*` bits (default 0).

### `Context:input_text`

```titan
function Context:input_text(utf8: string)
```

Feed committed UTF-8 text.

### `Context:input_focus`

```titan
function Context:input_focus(focused: boolean)
```

Feed window focus.

### `Context:input_touch`

```titan
function Context:input_touch(finger: integer, down: boolean, x: float, y: float)
```

Feed a touch landing or lifting.

### `Context:input_touch_move`

```titan
function Context:input_touch_move(finger: integer, x: float, y: float)
```

Feed a touch move.

### `Context:input_touch_cancel`

```titan
function Context:input_touch_cancel(finger: integer)
```

A system gesture stole the finger.

All `input_*` methods raise `input.reentry` inside a callback. With an input hook installed, the hook runs inside them and its error is raised from them after the input was delivered.

### `Context:set_input_hook`

```titan
function Context:set_input_hook(hook: (function(InputEvent): boolean)?)
```

Install (or with nil remove) a hook that sees every input before CUI does. It runs synchronously while input is delivered (`input_*`, and `app:frame()` for window input) and returns true to consume the event. It may change application state and call `request_redraw`; widgets, frame transitions and input delivery raise inside it. Inside a hook or route, changing the hook raises `input.hook`. See [callbacks](../explanation/callbacks.md).

- `hook`: Receives a copy of each event (one `InputEvent` allocation per event; none without a hook).

### `Context:dispatch_input`

```titan
function Context:dispatch_input(ev: InputEvent, route: function(InputEvent): boolean)
```

Deliver one captured `KEY`, `TEXT` or `FOCUS` event through `route` (CUI's component input), after a frame began and before widgets are built (otherwise `frame.closed`). The input hook is suspended meanwhile. The route's error is raised from here.

- `ev`: The event (`cui.InputEvent { kind = ..., ... }`).
- `route`: Returns true when it handled the event (stops CUI's default actions).

### `InputEvent`

```titan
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

One input event, as an input hook or route sees it. Fields that do not apply to `kind` are zero. `text` (for `INPUT_TEXT`) is a copy that stays valid. `InputEvent.new` takes the fields as named parameters, all optional except `kind`, `down` and `focused` (booleans default to false).

### `FileEntry`

```titan
record FileEntry
  const name: string
  const dir: boolean
  const size: integer
  const modified: integer
end
```

One entry a file-list function returns for a folder: name (no path), whether it is a folder, size in bytes, and modification time in seconds since the epoch.

### `Context:viewport_size`

```titan
function Context:viewport_size(): Vec2
```

Drawable area in logical points.

### `Context:dpi_scale`

```titan
function Context:dpi_scale(): float
```

Pixels per point.

### `Context:time`

```titan
function Context:time(): float
```

Seconds since the context started.

### `Context:delta_time`

```titan
function Context:delta_time(): float
```

Seconds since the previous frame.

### `Context:frame_count`

```titan
function Context:frame_count(): integer
```

Frames begun so far.

### `Context:needs_redraw`

```titan
function Context:needs_redraw(): boolean
```

True while something animates or input is settling.

### `Context:next_wakeup`

```titan
function Context:next_wakeup(): float
```

Seconds until CUI wants a frame; negative means only on input.

### `Context:request_redraw`

```titan
function Context:request_redraw()
```

Ask for another frame as soon as possible. On a window's context (`app:ui()`) it may be called from any Task on the UI thread: a `frame()` waiting for input wakes up and begins the frame.

### `Context:request_wakeup`

```titan
function Context:request_wakeup(seconds: float)
```

Ask for a frame within `seconds` even without input. On a window's context it may be called from any Task on the UI thread: a waiting `frame()` re-plans, and the earliest deadline wins.

### `Context:key_pressed`

```titan
function Context:key_pressed(key: Key): boolean
```

Key pressed this frame (with repeat).

### `Context:key_down`

```titan
function Context:key_down(key: Key): boolean
```

Key held down.

### `Context:shortcut`

```titan
function Context:shortcut(mods: integer, key: Key): boolean
```

Shortcut pressed this frame, e.g. `ui:shortcut(cui.MOD_PRIMARY, cui.KEY_K)`.

### `Context:key_mods`

```titan
function Context:key_mods(): integer
```

Modifier bits held now (`cui.MOD_*`).

### `Context:mouse_pos`

```titan
function Context:mouse_pos(): Vec2
```

Pointer position in window points.

### `Context:mouse_down`

```titan
function Context:mouse_down(button: MouseButton): boolean
```

Mouse button held.

### `Context:mouse_clicked`

```titan
function Context:mouse_clicked(button: MouseButton): boolean
```

Mouse button clicked this frame.

### `Context:wants_keyboard`

```titan
function Context:wants_keyboard(): boolean
```

A text field has keyboard focus (do not treat typing as shortcuts).

### `Context:wants_mouse`

```titan
function Context:wants_mouse(): boolean
```

The pointer is over UI that takes it.

### `Context:set_cursor`

```titan
function Context:set_cursor(cursor: Cursor)
```

Request a cursor for this frame (`cui.CURSOR_*`).

### `Context:cursor`

```titan
function Context:cursor(): Cursor
```

The cursor requested for this frame.

### `Context:set_clipboard_text`

```titan
function Context:set_clipboard_text(text: string)
```

Put text on the system clipboard (through the platform hook).

### `Context:clipboard_text`

```titan
function Context:clipboard_text(): string
```

Text on the system clipboard ("" without a platform hook).

### `Context:window_focused`

```titan
function Context:window_focused(): boolean
```

The window has focus.

### `Context:focused_id`

```titan
function Context:focused_id(): integer
```

Id of the component with keyboard focus (0 for none).

### `Context:focus_id`

```titan
function Context:focus_id(id: integer)
```

Give keyboard focus to a component id when it is next built (0 clears).

### `Context:make_id`

```titan
function Context:make_id(str: string): integer
```

Id CUI would derive from `str` in the current id scope.

### `Context:push_id`

```titan
function Context:push_id(str: string)
```

Push a string onto the id stack.

### `Context:push_id_int`

```titan
function Context:push_id_int(value: integer)
```

Push an integer onto the id stack (list rows).

### `Context:pop_id`

```titan
function Context:pop_id()
```

Pop the id stack.

### `Context:id_scope`

```titan
function Context:id_scope(id: string, body: function())
```

Run `body` inside a string id scope.

### `Context:id_scope_int`

```titan
function Context:id_scope_int(value: integer, body: function())
```

Run `body` inside an integer id scope.

### `Context:last_id`

```titan
function Context:last_id(): integer
```

Id of the most recent component.

### `Context:last_rect`

```titan
function Context:last_rect(): Rect
```

Rectangle of the most recent component (latest layout).

### `Context:rect_of`

```titan
function Context:rect_of(id: integer): Rect
```

Rectangle of any component or box id from the latest layout.

### `Context:last_hovered`

```titan
function Context:last_hovered(): boolean
```

The most recent component is hovered.

### `Context:is_disabled`

```titan
function Context:is_disabled(): boolean
```

Inside a disabled scope.

### `Context:push_disabled`

```titan
function Context:push_disabled(disabled: boolean)
```

Disable (or not) the following components until `pop_disabled`.

### `Context:pop_disabled`

```titan
function Context:pop_disabled()
```

End the latest `push_disabled`.

### `Context:disabled_scope`

```titan
function Context:disabled_scope(disabled: boolean, body: function())
```

Run `body` with components disabled (or not).

### `Context:push_focus_scope`

```titan
function Context:push_focus_scope(id: integer, active: boolean)
```

Restrict Tab navigation to components built inside an active scope.

### `Context:pop_focus_scope`

```titan
function Context:pop_focus_scope()
```

End the latest `push_focus_scope`.

### `Context:focus_scope`

```titan
function Context:focus_scope(id: integer, active: boolean, body: function())
```

Run `body` inside a focus scope.

### `Context:set_click_on_press`

```titan
function Context:set_click_on_press(enabled: boolean)
```

Trigger clicks on press instead of release (persists across frames).

### `Context:push_click_on_press`

```titan
function Context:push_click_on_press(enabled: boolean)
```

Override click-on-press for the following components.

### `Context:pop_click_on_press`

```titan
function Context:pop_click_on_press()
```

End the latest `push_click_on_press`.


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
