# `cui.app` reference

Windows and the frame loop. The browser target (`titan-cui-browser`) implements the same signatures; parameters without meaning on a target are accepted and ignored. See [frame loop and async](../explanation/frame-loop-and-async.md) and [callbacks](../explanation/callbacks.md).

```titan signature
local app = import "cui.app"
```

## Declarations

### `Screenshot`

```titan signature
record Screenshot
  const width: integer
  const height: integer
  const rgba: string
end
```

Pixels captured from an App: straight RGBA, `width * height * 4` bytes, stride `width * 4`.

### `Screenshot:checksum`

```titan signature
function Screenshot:checksum(): integer
```

FNV-1a 64-bit hash of the pixels (for tests).

Returns: Hash.

### `App`

```titan signature
record App
end
```

A window and its UI context.

### `create`

```titan signature
function create(title: string?, width: integer?, height: integer?, min_width: integer?, min_height: integer?,
                fixed_size: boolean, continuous: boolean, no_vsync: boolean, hidden: boolean,
                renderer: RendererKind?, theme: cui.ThemeMode?, accent: cui.Accent?, follow_system_theme: boolean,
                app_id: string?, custom_title_bar: boolean, backdrop: WindowBackdrop?, backdrop_opacity: integer?,
                mount: string?, overlay: boolean, async_poll_ms: integer?, async_idle_ms: integer?,
                backend: string?): App
```

Open a window. Only one App can be open at a time in a process: while one is open, `create` raises `cui.Error` with operation `app.active` (close the first App, then create the next). Offscreen contexts are not limited.

- `title`: Window title (default "CUI").
- `width`: Logical width, 1..16384 (default 1080).
- `height`: Logical height, 1..16384 (default 720).
- `min_width`: Minimum width, 0..16384 (default 360).
- `min_height`: Minimum height, 0..16384 (default 280).
- `fixed_size`: Not resizable.
- `continuous`: Render every frame even when idle (games, video).
- `no_vsync`: Do not wait for the display (OpenGL).
- `hidden`: Create the window hidden (tests).
- `renderer`: `app.RENDERER_*` (default automatic: OpenGL, else software).
- `theme`: `cui.THEME_LIGHT` or `cui.THEME_DARK`.
- `accent`: `cui.ACCENT_*`.
- `follow_system_theme`: Follow the OS light/dark setting.
- `app_id`: Linux desktop app id (WM_CLASS / Wayland app_id).
- `custom_title_bar`: The app draws its own title bar (Windows).
- `backdrop`: `app.BACKDROP_*` window material.
- `backdrop_opacity`: Opacity 0..255 of `app.BACKDROP_TRANSLUCENT`.
- `mount`: Browser mount point (ignored natively).
- `overlay`: Browser transparent HUD mode (ignored natively).
- `async_poll_ms`: Wake cap while Titan async work is pending (default 16, > 0); only where `wake_mode()` is `"n1"`.
- `async_idle_ms`: Wake cap otherwise (default 100, > 0); only where `wake_mode()` is `"n1"`.
- `backend`: Window backend selector on Linux-style multi-backend builds: `"auto"` (default; `CUI_BACKEND` then chooses), `"wayland"`, `"x11"`, or `"headless"`. A named backend the build or system does not have makes `create` raise `app.create` naming the reason. Ignored in the browser and on non-Linux native platforms.

Returns: App; close it with `defer a:close()`. Out-of-range sizes or `backdrop_opacity` raise `app.create` before a window is created; a window that cannot be created raises `app.create` with CUI's reason.

### `App:frame`

```titan signature
function App:frame(): boolean
```

Present the previous frame (paint functions run here), wait until the next frame is due, and begin it. For an App created in a Task, call it only from that Task (other callers raise `app.owner`). On X11, Wayland and headless the wait happens inside the async scheduler, so other Tasks run meanwhile; it ends on input, a deadline, or another Task's `request_redraw`, `request_wakeup` (on `app:ui()` too), `quit` or `close`. A paint function's error is raised right after the present, before any wait, with the frame ended; an input hook's error after the wait, before the next frame begins. A failure to watch the display raises `app.wait`. Inside a callback it raises `callback.reentry`.

Returns: False once the window was closed or `quit` was called.

### `App:run`

```titan signature
function App:run(body: function(cui.Context))
```

Call `body(ui)` for every frame until the window closes (does not close the App).

- `body`: Builds one frame.

### `App:ui`

```titan signature
function App:ui(): cui.Context
```

The window's UI context (valid until `close`).

### `App:request_redraw`

```titan signature
function App:request_redraw()
```

Ask for another frame soon. Callable from any Task on the UI thread and inside callbacks; a `frame()` waiting for input returns.

### `App:quit`

```titan signature
function App:quit()
```

End the loop after the current frame. From another Task, a `frame()` waiting for input returns false.

### `App:close`

```titan signature
function App:close()
```

Close the window (idempotent). From another Task while the owner waits in `frame()`, that `frame()` returns false. Inside a closure scope body (`layout.column { body = ... }` and the like) it raises `frame.scope`, and inside a callback `callback.reentry`; call `quit()` there instead.

### `App:is_closed`

```titan signature
function App:is_closed(): boolean
```

Whether `close` ran.

### `App:screenshot`

```titan signature
function App:screenshot(): Screenshot?
```

Capture the current frame as straight (not premultiplied) RGBA. Call it last in a frame body, outside closure scope bodies (inside one it raises `frame.scope`) and callbacks (`callback.reentry`): paint functions run during the capture and their errors are raised from here. On the browser target, `screenshot` ends the frame even if no image comes back (`nil`); on native targets, it ends the frame when capture reaches frame completion (including when a size mismatch returns `nil`) and leaves the frame open only when capture did not reach frame completion.

Returns: Screenshot, or nil when unavailable.

### `App:size`

```titan signature
function App:size(): cui.Vec2
```

Window size in logical points.

### `App:set_size`

```titan signature
function App:set_size(width: integer, height: integer)
```

Resize the window (logical points, 1..16384 each; other values raise `app.set_size`). In the browser, updates only the fallback CSS size when the page does not size the canvas.

### `App:set_title`

```titan signature
function App:set_title(title: string)
```

Change the window title (ignored in the browser).

### `App:is_software`

```titan signature
function App:is_software(): boolean
```

True when the software renderer draws.

### `App:backend`

```titan signature
function App:backend(): string
```

Active backend: "x11", "wayland", "cocoa", "win32", or "headless" (in the browser: "webgl2" or "canvas2d").

### `App:wake_mode`

```titan signature
function App:wake_mode(): string
```

How `frame()` waits when called from the owner Task: `"embedded"` (inside the async scheduler: X11, Wayland, headless), `"n1"` (bounded platform waits: Windows, macOS, or any native backend with `CUI_TEST_FORCE_N1=1`), `"blocking"` (an App created outside any Task), or `"browser"`.

### `App:maximize`

```titan signature
function App:maximize()
```

Maximize the window.

### `App:minimize`

```titan signature
function App:minimize()
```

Minimize the window.

### `App:restore`

```titan signature
function App:restore()
```

Undo a maximize or minimize.

### `App:window_state`

```titan signature
function App:window_state(): WindowState
```

`app.WINDOW_NORMAL`, `app.WINDOW_MAXIMIZED`, or `app.WINDOW_MINIMIZED`.

### `App:follow_system_theme`

```titan signature
function App:follow_system_theme(follow: boolean)
```

Start or stop following the OS light/dark setting.

### `App:set_backdrop`

```titan signature
function App:set_backdrop(backdrop: WindowBackdrop): boolean
```

Switch the window material.

Returns: True when the requested material is in use.

### `App:backdrop`

```titan signature
function App:backdrop(): WindowBackdrop
```

The window material in use after any platform fallback (`app.BACKDROP_*`). Always `app.BACKDROP_NONE` in the browser.

### `App:backdrop_opacity`

```titan signature
function App:backdrop_opacity(): integer
```

Opacity of the `app.BACKDROP_TRANSLUCENT` background, 0 (transparent) to 255 (opaque). Always 0 in the browser.

### `App:set_backdrop_opacity`

```titan signature
function App:set_backdrop_opacity(opacity: integer)
```

Set the opacity of the translucent background (not of the controls); it also applies to a later switch to `app.BACKDROP_TRANSLUCENT`. A value outside 0..255 raises `app.set_backdrop_opacity`. Validated, then ignored, in the browser.

### `App:custom_title_bar`

```titan signature
function App:custom_title_bar(): boolean
```

Whether the app draws its own title bar (`create{custom_title_bar = true}`). Always false in the browser.

### `App:set_custom_title_bar`

```titan signature
function App:set_custom_title_bar(custom: boolean): boolean
```

Switch between the system's and a custom title bar on the existing window.

Returns: True on success; false where unsupported (everywhere but Windows, and in the browser).

### `App:set_position`

```titan signature
function App:set_position(x: integer, y: integer)
```

Move the window so its content's top-left corner is at (x, y) in desktop coordinates. Nothing happens where windows cannot place themselves (Wayland) and in the browser. On native targets, coordinates that do not fit a signed C `int` raise `app.set_position`.

### `App:placement`

```titan signature
function App:placement(): Placement
```

The window's normal size and place, also while it is maximized or minimized: save it when the app closes and restore it with `create{width, height}` and `set_position`. In the browser: the canvas box, at 0, 0 with `has_position` false and its size rounded down.

### `Placement`

```titan signature
record Placement
  const x: integer
  const y: integer
  const width: integer
  const height: integer
  const state: WindowState
  const has_position: boolean
end
```

What `App:placement` returns. `x`, `y`: the content's top-left corner in desktop coordinates (0 when `has_position` is false). `width`, `height`: the normal size in logical points. `state`: `app.WINDOW_MAXIMIZED` when the window is, or comes back, maximized; otherwise `app.WINDOW_NORMAL` (or `app.WINDOW_MINIMIZED`). `has_position`: false where the system picks the place (Wayland, the browser).

### `SafeArea`

```titan signature
record SafeArea
  const top: float
  const right: float
  const bottom: float
  const left: float
end
```

Viewport safe-area insets in logical points (for display cutouts, rounded corners, and home indicators). Always zero on desktop windows and confined `cui-panel` browser mounts. In a browser page using `cui-page`, the host HTML must include `<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">` for the browser to report non-zero insets; values are relative to the browser viewport (matching CSS `env(safe-area-inset-*)`).

### `App:has_coarse_pointer`

```titan signature
function App:has_coarse_pointer(): boolean
```

Whether the primary pointer is coarse (such as a touchscreen). In the browser under `cui-page`, queries `window.matchMedia("(pointer: coarse)")` through a cached `MediaQueryList`. Returns `false` on desktop native backends and under confined `cui-panel` mounts.

### `App:safe_area`

```titan signature
function App:safe_area(): SafeArea
```

Current viewport safe-area insets in logical points. Under `cui-page` in the browser, tracked live via two hidden `position: fixed` ResizeObserver probe elements so insets update across resizes and 180° landscape flips. Returns `SafeArea(0.0, 0.0, 0.0, 0.0)` on desktop native backends and confined `cui-panel` mounts.

### `App:set_intercept_close`

```titan signature
function App:set_intercept_close(intercept: boolean)
```

Enable or disable window close interception so the application can confirm unsaved changes before closing. On native backends, closing the window while interception is enabled sets `close_requested()` instead of ending the frame loop; call `quit()` once the user confirms. In the browser under `cui-page`, enabling interception attaches a `beforeunload` listener that calls `preventDefault()` (disabling, `quit()`, or `close()` detaches it); under confined `cui-panel`, this is a no-op.

### `App:close_requested`

```titan signature
function App:close_requested(): boolean
```

Whether the user requested to close the window while close interception is enabled. On native backends this is a read-once latch: it returns `true` once per close request and `false` on subsequent calls until another request arrives. In the browser this always returns `false`, because the browser's own native `beforeunload` dialog serves as the confirmation prompt.

### `App:file_dialog`

```titan signature
function App:file_dialog(kind: FileDialogKind?, title: string?, filter_name: string?, filter: string?,
                         default_name: string?): string?
```

Native file dialog (blocks until the user answers). Always returns `nil` in the browser.

- `kind`: `app.FILE_OPEN` (default), `app.FILE_SAVE`, or `app.FILE_FOLDER`.
- `title`: Dialog title.
- `filter_name`: Filter label, e.g. "Images".
- `filter`: Extensions separated by ';', e.g. "png;jpg".
- `default_name`: Suggested name for save dialogs.

Returns: The chosen UTF-8 path, or nil when cancelled.

### `open_url`

```titan signature
function open_url(url: string): boolean
```

Open a URL or file with the system's default handler. Always returns `false` in the browser.

Returns: True when handed to the system.


## Generated constants

Generated from the vendored headers by `tools/gen_cui_bindings.lua`; values come from the C enums, so platform-dependent ones such as `MOD_PRIMARY` are correct per target. Each named enum also has a transparent `type` alias used in signatures.

| Type | Constants |
| --- | --- |
| `app.FileDialogKind` | `app.FILE_OPEN`, `app.FILE_SAVE`, `app.FILE_FOLDER` |
| `app.RendererKind` | `app.RENDERER_AUTO`, `app.RENDERER_OPENGL`, `app.RENDERER_SOFTWARE`, `app.RENDERER_GPU` |
| `app.WindowBackdrop` | `app.BACKDROP_NONE`, `app.BACKDROP_TRANSLUCENT`, `app.BACKDROP_BLUR`, `app.BACKDROP_BLUR_ALWAYS`, `app.BACKDROP_WINDOW`, `app.BACKDROP_SIDEBAR`, `app.BACKDROP_POPOVER` |
| `app.WindowState` | `app.WINDOW_NORMAL`, `app.WINDOW_MAXIMIZED`, `app.WINDOW_MINIMIZED` |
