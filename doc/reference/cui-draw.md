# `cui.draw` reference

Custom painting with `draw.canvas` and textures with `Image`. The paint function runs while the frame ends (`Context:end_frame`, `app:frame()`, `app:screenshot()`), after layout, with the canvas's final rectangle; it must only draw: widgets, frame operations, closing and image creation raise `callback.reentry` inside it (see [callbacks](../explanation/callbacks.md)). Its error is raised from the call that ended the frame.

```titan signature
local draw = import "cui.draw"
```

## Declarations

### `Image`

```titan signature
record Image
  const width: integer
  const height: integer
end
```

A texture owned by one Context's renderer.

### `create_image`

```titan signature
function create_image(ui: cui.Context, width: integer, height: integer, rgba: string): Image
```

Create an image from straight RGBA pixels.

- `width`: Width in pixels.
- `height`: Height in pixels.
- `rgba`: Exactly `width * height * 4` bytes, rows top to bottom.

Returns: Image; release it with `close()`.

### `Image:update`

```titan signature
function Image:update(x: integer, y: integer, width: integer, height: integer, rgba: string)
```

Replace a rectangle of pixels.

- `x`: Left pixel.
- `y`: Top pixel.
- `width`: Width of the rectangle.
- `height`: Height of the rectangle.
- `rgba`: Exactly `width * height * 4` bytes.

### `Image:is_closed`

```titan signature
function Image:is_closed(): boolean
```

Whether the image was closed (or its context was).

### `Image:is_lost`

```titan signature
function Image:is_lost(): boolean
```

True once the browser's WebGL context has been lost, including while it is still lost and
after it is restored: the image's pixels are gone, and `update` and `close` no longer reach
the GPU. An image created while the context is lost is lost as well. Create a new image after
the restore (texture ids are never reused). Always false natively and after `close`.

### `Image:close`

```titan signature
function Image:close()
```

Release the texture (idempotent). It is destroyed once no frame can draw it any more: an image closed during a frame is still drawn by that frame's paint functions, and destroyed when the next frame begins (or the context closes).

`close` itself only queues the texture and makes no GPU call, so it is also legal while another renderer holds the context (`ui:gl_acquire`): the texture is never deleted under the holder, because it is deleted when the next frame begins and a frame does not begin while the context is held (`gl.busy`).

### `create_target`

```titan signature
function create_target(ui: cui.Context, width: integer, height: integer): Image
```

An RGBA8 Image without pixels, for another renderer that shares the Context's GPU context to attach to a framebuffer of its own and draw into, with zero copies and no readback (see [sharing the GPU context](#sharing-the-gpu-context)). CUI shows it like any Image; a framebuffer's first row is the bottom of the picture, so draw it with `v0 = 1, v1 = 0`. Its pixels are undefined (natively) or zero (in the browser) until drawn. The Image stays CUI's: release it with `close()`, never delete its texture.

- `width`, `height`: Size in pixels, 1..16384 each.

Raises: `gl.unavailable` when the Context has no GPU context to share (`ui:gl_epoch()` is 0: the software renderer, the Canvas 2D presenter, an offscreen context, a lost context); `gl.busy` while another renderer holds the context; `callback.reentry` inside a callback; `image.create` when the texture cannot be made.

### `gl_loader`

```titan signature target=native
function gl_loader(ui: cui.Context): foreign function (const *char): *void
```

Native only. The loader `ui`'s OpenGL renderer resolved its functions with (`loader("glClear")`, NULL for an unknown name): what another renderer resolves its own OpenGL functions with. A raw, borrowed capability that knows nothing of epochs or tickets: call what it resolves only on the Task that builds `ui`'s frames, only while holding a ticket of `ui:gl_acquire`, and only while `ui:gl_epoch()` is the epoch you saw.

Raises: `context.closed` after the Context was closed; `gl.unavailable` under the software renderer or once the context has nothing to share (`ui:gl_epoch()` is 0, such as after `Hud:abandon`).

### `gl_texture_name`

```titan signature target=native
function gl_texture_name(image: Image): integer
```

Native only. The OpenGL name of `image`'s texture, borrowed: attach it to a framebuffer or sample it, never delete it or change its storage. Valid until the Image is closed.

Raises: `image.closed` after `close`; `gl.unavailable` when the Image has no OpenGL texture (the software renderer).

### `gl_texture`

```titan signature target=browser
function gl_texture(image: Image): value
```

Browser only. The `WebGLTexture` of `image`, a borrowed `browser.BrowserHandle` typed `value` (cast it with `as browser.BrowserHandle`): attach it or sample it, never delete it or close the handle. Valid until the Image is closed or `ui:gl_epoch()` changes. The handle is typed `value` so that `cui.draw` does not carry the browser module's interface in every browser program.

Raises: `image.closed` after `close`; `image.lost` when it went with a lost WebGL2 context; `gl.unavailable` under the Canvas 2D presenter.

### `gl_context`

```titan signature target=browser
function gl_context(ui: cui.Context): value
```

Browser only. The `WebGL2RenderingContext` `ui` draws with, a borrowed `browser.BrowserHandle` typed `value`: never close it. Like `gl_loader`, a raw capability that knows nothing of epochs or tickets. Its calls are whatever the page granted for the context: CUI's own grants (`cui-webgl.bindings.mjs`) cover only CUI's calls, so a renderer composes the grants for its own (titan-gpu ships them).

Raises: `context.closed` after the Context was closed; `gl.unavailable` under the Canvas 2D presenter.

### `CanvasResult`

```titan signature
record CanvasResult
  const x: float
  const y: float
  const w: float
  const h: float
  const hovered: boolean
  const pressed: boolean
  const clicked: boolean
  const mouse_x: float
  const mouse_y: float
end
```

Interaction with a canvas, measured on its previous-frame rectangle.

### `DrawList`

```titan signature
record DrawList
end
```

Per-call drawing handle, valid only during the paint call that received it.
Coordinates are canvas-local points (0, 0 = top-left).

### `canvas`

```titan signature
function canvas(ui: cui.Context, id: string, width: cui.Size, height: cui.Size,
                paint: (function(DrawList, float, float))?, focusable: boolean,
                component_input: boolean): CanvasResult
```

A canvas you paint yourself; `paint(d, w, h)` draws in canvas-local points when the frame ends, with the canvas's final size.

- `id`: Identity (keeps hover/press state).
- `width`: Canvas width.
- `height`: Canvas height.
- `paint`: Paint function, or nil for an empty interactive box.
- `focusable`: Tab stop; Enter or Space clicks it.
- `component_input`: With `focusable`: the host routes keys instead of button activation.

Returns: Interaction info.

### `animate`

```titan signature
function animate(ui: cui.Context, id: integer, target: float): float
```

A value that moves toward `target`, smoothly and without overshoot, requesting frames while it moves; reduced motion snaps. State is kept per `id` (from `ui:make_id`); the first call starts at `target`.

Returns: The current value.

### `animate_spring`

```titan signature
function animate_spring(ui: cui.Context, id: integer, target: float, duration: float, bounce: float): float
```

A spring toward `target`: `duration` in seconds, `bounce` from 0 (none) to 1.

Returns: The current value.

### `component_has_input`

```titan signature
function component_has_input(ui: cui.Context, id: integer): boolean
```

Whether the canvas `id` (built with `focusable` and `component_input`) can take keyboard input: it has focus, the window is focused, and no modal layer covers it. Answers from the latest completed frame, so call it after `end_frame` or before building components in the next frame.

### `request_component_focus`

```titan signature
function request_component_focus(ui: cui.Context, id: integer)
```

Request keyboard focus for a canvas with `component_input`; the last request of a frame wins at its end.

### `focus_visible`

```titan signature
function focus_visible(ui: cui.Context, id: integer): boolean
```

Whether `id` has keyboard focus with its focus ring showing (for a paint function drawing its own ring).

### `wheel_take`

```titan signature
function wheel_take(ui: cui.Context, id: integer): cui.Vec2?
```

Take the wheel aimed at a `DrawList:wheel_region` with this `id` this frame, in lines (+y up). Call it once per frame, in the scope the canvas was built in.

Returns: The scroll delta, or nil when no wheel came.

### `DrawList:rect`

```titan signature
function DrawList:rect(x: float, y: float, w: float, h: float, fill: cui.Color, radius: float?, radius_tl: float?,
                       radius_tr: float?, radius_br: float?, radius_bl: float?)
```

Filled rounded rectangle.

- `radius`: Uniform corner radius; `radius_tl`..`radius_bl` override single corners.

### `DrawList:rect_border`

```titan signature
function DrawList:rect_border(x: float, y: float, w: float, h: float, fill: cui.Color, border: cui.Color,
                              border_width: float, radius: float?)
```

Rounded rectangle with a border.

### `DrawList:rect_gradient`

```titan signature
function DrawList:rect_gradient(x: float, y: float, w: float, h: float, top: cui.Color, bottom: cui.Color,
                                radius: float?)
```

Rounded rectangle with a vertical gradient.

### `DrawList:shadow`

```titan signature
function DrawList:shadow(x: float, y: float, w: float, h: float, blur: float, spread: float, offset_x: float,
                         offset_y: float, color: cui.Color, radius: float?)
```

Soft shadow of a rounded rectangle.

### `DrawList:line`

```titan signature
function DrawList:line(x1: float, y1: float, x2: float, y2: float, thickness: float, color: cui.Color)
```

Line segment.

### `DrawList:polyline`

```titan signature
function DrawList:polyline(points: {float}, thickness: float, color: cui.Color, closed: boolean)
```

Polyline through `{x1, y1, x2, y2, ...}` (at least 2 points).

### `DrawList:polygon`

```titan signature
function DrawList:polygon(points: {float}, color: cui.Color)
```

Filled convex polygon through `{x1, y1, ...}` (at least 3 points).

### `DrawList:circle`

```titan signature
function DrawList:circle(cx: float, cy: float, radius: float, color: cui.Color)
```

Filled circle.

### `DrawList:arc`

```titan signature
function DrawList:arc(cx: float, cy: float, radius: float, a0: float, a1: float, thickness: float, color: cui.Color)
```

Arc from angle `a0` to `a1` (radians).

### `DrawList:text`

```titan signature
function DrawList:text(x: float, y: float, text: string, color: cui.Color, size: float?, font: integer?)
```

Text with its top-left at (x, y).

- `size`: Points (default the theme body size).
- `font`: Font role (default `cui.FONT_BODY`).

### `DrawList:icon`

```titan signature
function DrawList:icon(icon: string, x: float, y: float, w: float, h: float, size: float, color: cui.Color)
```

Icon glyph centered in a rectangle.

### `DrawList:emoji`

```titan signature
function DrawList:emoji(text: string, x: float, y: float, w: float, h: float)
```

Emoji drawn into a rectangle.

### `DrawList:image`

```titan signature
function DrawList:image(image: Image, x: float, y: float, w: float, h: float, u0: float?, v0: float?, u1: float?,
                        v1: float?, tint: cui.Color?, radius: float?)
```

Image (or a part of it, in UV coordinates 0..1) into a rectangle. An image closed in an earlier frame raises `image.closed`; one of another context raises `image.context`.

- `tint`: Multiplied color (default opaque white).
- `radius`: Corner radius.

### `DrawList:push_clip`

```titan signature
function DrawList:push_clip(x: float, y: float, w: float, h: float)
```

Clip the following drawing to a rectangle (pair with `pop_clip`). Clips still pushed when the paint function returns or raises are popped.

### `DrawList:pop_clip`

```titan signature
function DrawList:pop_clip()
```

End the latest `push_clip` of this paint call; without one it raises `draw.clip`.

### `DrawList:wheel_region`

```titan signature
function DrawList:wheel_region(id: integer, x: float, y: float, w: float, h: float)
```

Make a rectangle of this canvas take the wheel (to zoom, pan or scroll what it draws) instead of an enclosing scroll area; read it with `draw.wheel_take(ui, id)`. Give the region an id of its own, not the canvas's. Like every hit area it uses the rectangle painted in the previous frame.

### `DrawList:touch_region`

```titan signature
function DrawList:touch_region(x: float, y: float, w: float, h: float, yield_scroll: boolean?)
```

Mark a canvas-local rectangle as a raw multi-touch region inside a `draw.canvas` paint callback. Touches starting in this region disable CUI's synthetic 2-finger pinch-to-wheel fallback so the application can read raw `ui:touch_count()`, `ui:touch_down()`, `ui:touch_pressed()`, `ui:touch_released()`, and `ui:touch_pos()` slots directly (for example, 2-finger pinch-zoom and 2-finger pan). Like `wheel_region`, it uses the rectangle painted in the previous frame.

- `yield_scroll`: Optional (default `false`). When `false`, 1-finger touches stay on the canvas even inside a scroll area. When `true`, 1-finger drags along an enclosing scroll area's axis yield to that scroll area unless the application calls `ui:claim_touch()`.

When not yielded to a scroll area, a 1-finger touch inside a `touch_region` still drives `CanvasResult` pointer fields; canvases reading both `CanvasResult` and raw `ui:touch_*` slots should check `ui:last_pointer_kind()` to avoid handling the same finger twice. Raw `ui:touch_released(finger)` still returns `true` when a system gesture cancels a finger (`input_touch_cancel`); CUI suppresses taps and scroll flings on cancel, and `0.4.0` does not expose a separate cancelled query for raw touch readers.

When sharing the GPU context with `titan-gpu 0.2.0`, `gpu.cui.Viewport:show` builds its own internal `draw.canvas` and keeps the legacy 1-finger and pinch-to-wheel path. To use `DrawList:touch_region` on a GPU viewport, build your own `draw.canvas` whose paint callback calls `vp:paint(...)` and `d:touch_region(...)` and renders via `vp:target_for(...)`.

## Sharing the GPU context

A window's OpenGL context (natively), the browser App's WebGL2 context and a [`cui.hud`](cui-hud.md) or [`cui.web`](cui-web.md) Hud's host context can be shared with another renderer: a 3D scene, a game, a 2D lightmap, drawn by [titan-gpu](https://github.com/mascarenhas/titan-gpu) or by your own OpenGL or WebGL2 code. The scene stays on the GPU: the renderer draws into a target CUI owns, and CUI shows it like any Image, behind the interface or docked in a pane.

- The Context owns the context. `ui:gl_epoch()` names the generation of its objects, and is 0 when there is nothing to share. A renderer keeps the epoch it saw and compares it before every use.
- A pass holds the context: `ui:gl_acquire(who)` returns the epoch and a ticket, and `ui:gl_release(ticket)` (in a `defer`) gives it back. In between, CUI keeps off the context (`gl.busy`) and the renderer may change any GL state. Before releasing it, the renderer leaves the default framebuffer bound and no pixel pack or unpack buffer bound. CUI resets the pixel store state itself before every transfer, and sets everything else it draws with.
- `create_target` lends a texture: the renderer attaches `gl_texture_name(image)` (natively) or `gl_texture(image)` (in the browser) to a framebuffer of its own. The Image stays CUI's, so closing it is enough. A lent texture never outlives its Context, so it never dangles.
- Show the target with `v0 = 1, v1 = 0`, because a framebuffer's first row is the bottom of the picture. CUI samples Images as straight (not premultiplied) RGBA. Draw an opaque scene (alpha 1) to composite it exactly.

```titan module
local cui = import "cui"
local draw = import "cui.draw"

-- One pass of the other renderer: hold the context, check the epoch, draw, give it back.
function pass(ui: cui.Context, seen: integer, draw_scene: function()): boolean
  const epoch, ticket = ui:gl_acquire("scene")
  defer ui:gl_release(ticket)
  if epoch ~= seen then return false end   -- what was made under `seen` is gone: make it again
  draw_scene()
  return true
end

-- The target, the right way up, filling a canvas.
function show(ui: cui.Context, target: draw.Image)
  draw.canvas(ui, "scene", cui.FILL, cui.FILL, function (d: draw.DrawList, w: float, h: float)
    d:image(target, 0.0, 0.0, w, h, 0.0, 1.0, 1.0, 0.0)
  end)
end
```

Natively, `app.create` picks the software renderer over a software OpenGL driver (Mesa's llvmpipe) unless asked for `renderer = app.RENDERER_OPENGL`. With the software renderer there is nothing to share, and `create_target` raises `gl.unavailable`.
