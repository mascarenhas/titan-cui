# `cui.app` reference

Windows and the frame loop. The browser target (`titan-cui-browser`) implements the same signatures; parameters without meaning on a target are accepted and ignored. See [frame loop and async](../explanation/frame-loop-and-async.md) and [callbacks](../explanation/callbacks.md).

```titan
local app = import "cui.app"
```

## Declarations

### `Screenshot`

```titan
record Screenshot
  const width: integer
  const height: integer
  const rgba: string
end
```

Pixels captured from an App: straight RGBA, `width * height * 4` bytes, stride `width * 4`.

### `Screenshot:checksum`

```titan
function Screenshot:checksum(): integer
```

FNV-1a 64-bit hash of the pixels (for tests).

Returns: Hash.

### `App`

```titan
record App
end
```

A window and its UI context.

### `create`

```titan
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
- `backend`: Window backend by name: `"auto"` (default; `CUI_BACKEND` then chooses on Linux), `"wayland"`, `"x11"`, or `"headless"`. A backend the build or the system does not have makes `create` raise `app.create` naming the reason. Ignored in the browser.

Returns: App; close it with `defer a:close()`. Out-of-range sizes or `backdrop_opacity` raise `app.create` before a window is created; a window that cannot be created raises `app.create` with CUI's reason.

### `App:frame`

```titan
function App:frame(): boolean
```

Present the previous frame (paint functions run here), wait until the next frame is due, and begin it. Call it only from the Task that created the App (other Tasks raise `app.owner`). On X11, Wayland and headless the wait happens inside the async scheduler, so other Tasks run meanwhile; it ends on input, a deadline, or another Task's `request_redraw`, `request_wakeup` (on `app:ui()` too), `quit` or `close`. A paint function's error is raised right after the present, before any wait, with the frame ended; an input hook's error after the wait, before the next frame begins. A failure to watch the display raises `app.wait`. Inside a callback it raises `callback.reentry`.

Returns: False once the window was closed or `quit` was called.

### `App:run`

```titan
function App:run(body: function(cui.Context))
```

Call `body(ui)` for every frame until the window closes (does not close the App).

- `body`: Builds one frame.

### `App:ui`

```titan
function App:ui(): cui.Context
```

The window's UI context (valid until `close`).

### `App:request_redraw`

```titan
function App:request_redraw()
```

Ask for another frame soon. Callable from any Task on the UI thread and inside callbacks; a `frame()` waiting for input returns.

### `App:quit`

```titan
function App:quit()
```

End the loop after the current frame. From another Task, a `frame()` waiting for input returns false.

### `App:close`

```titan
function App:close()
```

Close the window (idempotent). From another Task while the owner waits in `frame()`, that `frame()` returns false. Inside a closure scope body (`layout.column { body = ... }` and the like) it raises `frame.scope`, and inside a callback `callback.reentry`; call `quit()` there instead.

### `App:is_closed`

```titan
function App:is_closed(): boolean
```

Whether `close` ran.

### `App:screenshot`

```titan
function App:screenshot(): Screenshot?
```

Capture the current frame as straight (not premultiplied) RGBA. Call it last in a frame body, outside closure scope bodies (inside one it raises `frame.scope`) and callbacks (`callback.reentry`): on success it ends the frame; paint functions run during the capture and their errors are raised from here.

Returns: Screenshot, or nil when unavailable, for example on the first frame after a resize, when the previous frame no longer fits (the frame then stays open).

### `App:size`

```titan
function App:size(): cui.Vec2
```

Window size in logical points.

### `App:set_size`

```titan
function App:set_size(width: integer, height: integer)
```

Resize the window (logical points, 1..16384 each; other values raise `app.set_size`).

### `App:set_title`

```titan
function App:set_title(title: string)
```

Change the window title.

### `App:is_software`

```titan
function App:is_software(): boolean
```

True when the software renderer draws.

### `App:backend`

```titan
function App:backend(): string
```

Active backend: "x11", "wayland", "cocoa", "win32", or "headless" (in the browser: "webgl2" or "canvas2d").

### `App:wake_mode`

```titan
function App:wake_mode(): string
```

How `frame()` waits when called from the owner Task: `"embedded"` (inside the async scheduler: X11, Wayland, headless), `"n1"` (bounded platform waits: Windows, macOS, or any platform with `CUI_TEST_FORCE_N1=1`), `"blocking"` (an App created outside any Task), or `"browser"`.

### `App:maximize`

```titan
function App:maximize()
```

Maximize the window.

### `App:minimize`

```titan
function App:minimize()
```

Minimize the window.

### `App:restore`

```titan
function App:restore()
```

Undo a maximize or minimize.

### `App:window_state`

```titan
function App:window_state(): WindowState
```

`app.WINDOW_NORMAL`, `app.WINDOW_MAXIMIZED`, or `app.WINDOW_MINIMIZED`.

### `App:follow_system_theme`

```titan
function App:follow_system_theme(follow: boolean)
```

Start or stop following the OS light/dark setting.

### `App:set_backdrop`

```titan
function App:set_backdrop(backdrop: WindowBackdrop): boolean
```

Switch the window material.

Returns: True when the requested material is in use.

### `App:file_dialog`

```titan
function App:file_dialog(kind: FileDialogKind?, title: string?, filter_name: string?, filter: string?,
                         default_name: string?): string?
```

Native file dialog (blocks until the user answers).

- `kind`: `app.FILE_OPEN` (default), `app.FILE_SAVE`, or `app.FILE_FOLDER`.
- `title`: Dialog title.
- `filter_name`: Filter label, e.g. "Images".
- `filter`: Extensions separated by ';', e.g. "png;jpg".
- `default_name`: Suggested name for save dialogs.

Returns: The chosen UTF-8 path, or nil when cancelled.

### `open_url`

```titan
function open_url(url: string): boolean
```

Open a URL or file with the system's default handler.

Returns: True when handed to the system.


## Generated constants

Generated from the vendored headers by `tools/gen_cui_bindings.lua`; values come from the C enums, so platform-dependent ones such as `MOD_PRIMARY` are correct per target. Each named enum also has a transparent `type` alias used in signatures.

| Type | Constants |
| --- | --- |
| `app.FileDialogKind` | `app.FILE_OPEN`, `app.FILE_SAVE`, `app.FILE_FOLDER` |
| `app.RendererKind` | `app.RENDERER_AUTO`, `app.RENDERER_OPENGL`, `app.RENDERER_SOFTWARE`, `app.RENDERER_GPU` |
| `app.WindowBackdrop` | `app.BACKDROP_NONE`, `app.BACKDROP_TRANSLUCENT`, `app.BACKDROP_BLUR`, `app.BACKDROP_BLUR_ALWAYS`, `app.BACKDROP_WINDOW`, `app.BACKDROP_SIDEBAR`, `app.BACKDROP_POPOVER` |
| `app.WindowState` | `app.WINDOW_NORMAL`, `app.WINDOW_MAXIMIZED`, `app.WINDOW_MINIMIZED` |

Other constants (unnamed enums, color tokens, macros): .
