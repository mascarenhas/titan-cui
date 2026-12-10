# `cui.hud` reference

Native only (rock `titan-cui`). A CUI overlay drawn into an OpenGL context the host owns: the native counterpart of the browser's [`cui.web`](cui-web.md). It is for hosts that render with **OpenGL 3.3 core or OpenGL ES 3** and can lend that context, such as GLFW, SDL with `SDL_GL_*`, EGL, or an engine's OpenGL backend. A host that renders with Vulkan, Metal, Direct3D, SDL's GPU API or wgpu has no OpenGL context to lend, and `cui.hud` is not for it. Windows of your own come from [`cui.app`](cui-app.md).

```titan signature
local hud = import "cui.hud"
```

The host drives everything. It owns the window, the context, the swap and the events, and forwards input with the `input_*` methods of `h:ui()` between frames. The context must be current on the calling thread for `attach`, every frame call, image calls and `close`. When the context is gone, call `abandon` instead of `close`.

```titan module target=native
local controls = import "cui.controls"
local hud = import "cui.hud"

-- `loader`: the host's OpenGL resolver (SDL_GL_GetProcAddress, glfwGetProcAddress,
-- eglGetProcAddress), with the host's context current.
function start(loader: foreign function (const *char): *void): hud.Hud
  return hud.attach(loader)   -- close it with h:close() while the context is current
end

-- Every host frame (sizes in points, `scale` pixels per point, dt in seconds), after the
-- host drew its scene into the framebuffer it presents:
function frame(h: hud.Hud, width: float, height: float, scale: float, dt: float)
  h:begin_frame(width, height, scale, dt)
  controls.button(h:ui(), "Pause")
  h:end_frame()
  h:render()
end
```

`h:ui()` is also the owner of the host's context for every other renderer that draws in it through CUI's sharing calls ([`Context:gl_acquire`](cui.md#contextgl_acquire), titan-gpu). Give them `h:ui()`. A Hud's Context does not own the context's GL error flag (`gl_owns_errors()` is false). Never attach a second Hud, or another owner, to the same context.

## Declarations

### `Hud`

```titan signature
record Hud
end
```

A CUI context drawing into a host OpenGL context.

### `attach`

```titan signature
function attach(loader: foreign function (const *char): *void, theme: cui.ThemeMode?, accent: cui.Accent?): Hud
```

Attach a CUI overlay to the OpenGL context current on this thread. The Hud borrows the context and builds its program, vertex array, buffers and font atlas in it.

- `loader`: resolves OpenGL functions by name in the host's context.
- `theme`: `cui.THEME_LIGHT` (default) or `cui.THEME_DARK`.
- `accent`: `cui.ACCENT_*`.

Returns: the Hud; close it with `defer h:close()`.

Raises: `hud.create` without a loader, or when the current context is not OpenGL 3.3 core or OpenGL ES 3 (whatever was made is deleted first).

### `Hud:ui`

```titan signature
function Hud:ui(): cui.Context
```

The Hud's UI context: widgets between `begin_frame` and `end_frame`, input between frames, and the owner of the host's context for other renderers.

Raises: `hud.closed` after `close` or `abandon`.

### `Hud:begin_frame`

```titan signature
function Hud:begin_frame(width: float, height: float, scale: float, dt: float)
```

Begin a frame of `width` x `height` points at `scale` pixels per point. `dt` is the time since the previous frame in seconds (values outside (0, 3600) count as 1/60).

Raises: `hud.begin_frame` when a physical side is outside 1..16384 pixels; `frame.open` when a frame is already open; `gl.busy` while another renderer holds the context; `callback.reentry` inside a CUI callback; `hud.closed` after `close` or `abandon`.

### `Hud:end_frame`

```titan signature
function Hud:end_frame()
```

End the frame: layout, paint callbacks and texture uploads run here.

Raises: `frame.closed` without an open frame; `frame.scope` inside a closure scope body; `gl.busy`; `callback.reentry`; the first failure of a callback that ran during the frame, with its original trace.

### `Hud:render_size`

```titan signature
function Hud:render_size(): (integer, integer)
```

The pixel size of the last ended frame, which is the viewport `render` sets (`0, 0` before the first `end_frame`).

### `Hud:render`

```titan signature
function Hud:render()
```

Draw the last ended frame into the whole framebuffer bound for drawing: the viewport is (0, 0, `render_size()`), with its origin at the framebuffer's bottom-left corner. One pass, no clear. Repeat it after every host redraw until the next `begin_frame`. To put the overlay in a part of a window, give it a framebuffer of that size and composite it yourself.

If the host presents a framebuffer other than 0 and another renderer sharing the context (such as titan-gpu) has run a framebuffer-touching call (an offscreen pass, a target/clearing factory, or a readback) since the host bound it, bind the host's framebuffer again before `render`: those calls leave framebuffer 0 bound (titan-gpu's ownership and state guide lists what its calls leave behind).

Raises: `frame.none` before the first `end_frame` or while a frame is open; `gl.busy`; `callback.reentry`; `hud.closed`.

### `Hud:close`

```titan signature
function Hud:close()
```

Close the Hud (idempotent), with the host's context current. It destroys the queued textures and the CUI context, then deletes the OpenGL objects the Hud created. Host objects are never touched. After `abandon` it does nothing more.

Raises: `frame.scope` inside a closure scope body; `gl.busy`; `callback.reentry`.

### `Hud:abandon`

```titan signature
function Hud:abandon()
```

Close the Hud (idempotent) when its context is gone or will never be current again (the window was destroyed, the context was lost). It makes **no OpenGL call**, because the context's objects went or go with the context, and it frees all of the Hud's memory. It is legal in any state, with a frame open, inside the Hud's own callbacks, inside a scope body and while another renderer holds the context. In those cases it stops every OpenGL call at once (`h:ui():gl_epoch()` becomes 0) and frees the memory, closing `h:ui()`, as soon as the last of them is done: when the call that ran the callback returns, when the outermost scope ends (a box returns, or its body's error unwinds it), or at `gl_release`. A Hud dropped without `close` is freed the same way, also without an OpenGL call.

### `Hud:is_closed`

```titan signature
function Hud:is_closed(): boolean
```

Whether `close` or `abandon` ran.

## GL state contract

`render` sets the viewport, the scissor box and test, premultiplied blending (`ONE, ONE_MINUS_SRC_ALPHA`, `FUNC_ADD`), depth test and culling off, its program, vertex array, array and element buffers, texture unit 0 and its 2D texture. It leaves blending on, scissor off, and no program and no vertex array bound. Texture uploads (`begin_frame`, `end_frame`, image calls) unbind the pixel unpack buffer and set the unpack alignment, row length and skips themselves.

Before `end_frame` and `render` the host provides the rest:

- no sampler object on unit 0;
- color mask all true;
- stencil test, rasterizer discard, sample coverage, framebuffer sRGB, primitive restart and polygon offset off;
- polygon mode `FILL`;
- no transform feedback or query active.

Re-establish the scene's own state after any Hud call. The Hud never reads or clears the host's GL error flag.
