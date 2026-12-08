# `cui.draw` reference

Custom painting with `draw.canvas` and textures with `Image`. The paint function runs while the frame ends (`Context:end_frame`, `app:frame()`, `app:screenshot()`), after layout, with the canvas's final rectangle; it must only draw: widgets, frame operations, closing and image creation raise `callback.reentry` inside it (see [callbacks](../explanation/callbacks.md)). Its error is raised from the call that ended the frame.

```titan
local draw = import "cui.draw"
```

## Declarations

### `Image`

```titan
record Image
  const width: integer
  const height: integer
end
```

A texture owned by one Context's renderer.

### `create_image`

```titan
function create_image(ui: cui.Context, width: integer, height: integer, rgba: string): Image
```

Create an image from straight RGBA pixels.

- `width`: Width in pixels.
- `height`: Height in pixels.
- `rgba`: Exactly `width * height * 4` bytes, rows top to bottom.

Returns: Image; release it with `close()`.

### `Image:update`

```titan
function Image:update(x: integer, y: integer, width: integer, height: integer, rgba: string)
```

Replace a rectangle of pixels.

- `x`: Left pixel.
- `y`: Top pixel.
- `width`: Width of the rectangle.
- `height`: Height of the rectangle.
- `rgba`: Exactly `width * height * 4` bytes.

### `Image:is_closed`

```titan
function Image:is_closed(): boolean
```

Whether the image was closed (or its context was).

### `Image:is_lost`

```titan
function Image:is_lost(): boolean
```

True once the browser's WebGL context has been lost, including while it is still lost and
after it is restored: the image's pixels are gone, and `update` and `close` no longer reach
the GPU. An image created while the context is lost is lost as well. Create a new image after
the restore (texture ids are never reused). Always false natively and after `close`.

### `Image:close`

```titan
function Image:close()
```

Release the texture (idempotent). It is destroyed once no frame can draw it any more: an image closed during a frame is still drawn by that frame's paint functions, and destroyed when the next frame begins (or the context closes).

### `CanvasResult`

```titan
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

```titan
record DrawList
end
```

Per-call drawing handle, valid only during the paint call that received it.
Coordinates are canvas-local points (0, 0 = top-left).

### `canvas`

```titan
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

### `DrawList:rect`

```titan
function DrawList:rect(x: float, y: float, w: float, h: float, fill: cui.Color, radius: float?, radius_tl: float?,
                       radius_tr: float?, radius_br: float?, radius_bl: float?)
```

Filled rounded rectangle.

- `radius`: Uniform corner radius; `radius_tl`..`radius_bl` override single corners.

### `DrawList:rect_border`

```titan
function DrawList:rect_border(x: float, y: float, w: float, h: float, fill: cui.Color, border: cui.Color,
                              border_width: float, radius: float?)
```

Rounded rectangle with a border.

### `DrawList:rect_gradient`

```titan
function DrawList:rect_gradient(x: float, y: float, w: float, h: float, top: cui.Color, bottom: cui.Color,
                                radius: float?)
```

Rounded rectangle with a vertical gradient.

### `DrawList:shadow`

```titan
function DrawList:shadow(x: float, y: float, w: float, h: float, blur: float, spread: float, offset_x: float,
                         offset_y: float, color: cui.Color, radius: float?)
```

Soft shadow of a rounded rectangle.

### `DrawList:line`

```titan
function DrawList:line(x1: float, y1: float, x2: float, y2: float, thickness: float, color: cui.Color)
```

Line segment.

### `DrawList:polyline`

```titan
function DrawList:polyline(points: {float}, thickness: float, color: cui.Color, closed: boolean)
```

Polyline through `{x1, y1, x2, y2, ...}` (at least 2 points).

### `DrawList:polygon`

```titan
function DrawList:polygon(points: {float}, color: cui.Color)
```

Filled convex polygon through `{x1, y1, ...}` (at least 3 points).

### `DrawList:circle`

```titan
function DrawList:circle(cx: float, cy: float, radius: float, color: cui.Color)
```

Filled circle.

### `DrawList:arc`

```titan
function DrawList:arc(cx: float, cy: float, radius: float, a0: float, a1: float, thickness: float, color: cui.Color)
```

Arc from angle `a0` to `a1` (radians).

### `DrawList:text`

```titan
function DrawList:text(x: float, y: float, text: string, color: cui.Color, size: float?, font: integer?)
```

Text with its top-left at (x, y).

- `size`: Points (default the theme body size).
- `font`: Font role (default `cui.FONT_BODY`).

### `DrawList:icon`

```titan
function DrawList:icon(icon: string, x: float, y: float, w: float, h: float, size: float, color: cui.Color)
```

Icon glyph centered in a rectangle.

### `DrawList:emoji`

```titan
function DrawList:emoji(text: string, x: float, y: float, w: float, h: float)
```

Emoji drawn into a rectangle.

### `DrawList:image`

```titan
function DrawList:image(image: Image, x: float, y: float, w: float, h: float, u0: float?, v0: float?, u1: float?,
                        v1: float?, tint: cui.Color?, radius: float?)
```

Image (or a part of it, in UV coordinates 0..1) into a rectangle. An image closed in an earlier frame raises `image.closed`; one of another context raises `image.context`.

- `tint`: Multiplied color (default opaque white).
- `radius`: Corner radius.

### `DrawList:push_clip`

```titan
function DrawList:push_clip(x: float, y: float, w: float, h: float)
```

Clip the following drawing to a rectangle (pair with `pop_clip`). Clips still pushed when the paint function returns or raises are popped.

### `DrawList:pop_clip`

```titan
function DrawList:pop_clip()
```

End the latest `push_clip` of this paint call; without one it raises `draw.clip`.

