# `cui.web` reference

Browser only (rock `titan-cui-browser`). A CUI overlay drawn into a WebGL2 context the page owns: a HUD over a game, a map or a 3D scene. Everything else in the browser goes through the target-neutral [`cui.app`](cui-app.md); see [build and host a browser app](../how-to/browser.md) and [the browser presenter](../explanation/browser-presenter.md).

```titan signature
local web = import "cui.web"
```

The page drives the HUD: it owns the canvas, its events, and the frame timing. The `Hud` registers no listeners and requests no animation frames. Forward input with the `input_*` methods of `hud:ui()` between frames.

```titan module target=browser
local browser = import "browser"
local controls = import "cui.controls"
local web = import "cui.web"

-- `hudgl`: the page's WebGL2RenderingContext, lent as a custom binding.
function start(): web.Hud?
  const gl? = browser.binding("hudgl")
  if gl == nil then return nil end
  return web.attach_hud(gl)   -- close it with hud:close() when the HUD goes away
end

-- Every page frame (sizes in CSS pixels, dt in seconds):
function frame(hud: web.Hud, css_width: float, css_height: float, dpr: float, dt: float)
  hud:begin_frame(css_width, css_height, dpr, dt)
  controls.button(hud:ui(), "Pause")
  hud:end_frame()
end

-- After every scene redraw, until the next begin_frame (device pixels):
function draw(hud: web.Hud, width_px: integer, height_px: integer)
  hud:render(0, 0, width_px, height_px)
end
```

The page grants the context's methods by composing `cui-webgl.bindings.mjs` (its `WebGL2RenderingContext` members) with the base `cui.bindings.mjs`, and passes the context itself as a custom binding, for example `bindings.hudgl = gl`, read with `browser.binding("hudgl")`. Sharing a host WebGL2 context is a **same-trust boundary** for that GL context: `cui-webgl.bindings.mjs` grants `WebGL2RenderingContext.getParameter` (polymorphic across WebGL query parameters, used by the presenter to read `MAX_TEXTURE_SIZE`) along with the drawing calls on that handle, so an app holding the host context can issue any granted WebGL2 call or `getParameter` query on it.

## Declarations

### `Hud`

```titan signature
record Hud
end
```

A CUI context drawing into a host WebGL2 context.

### `attach_hud`

```titan signature
function attach_hud(gl: browser.BrowserHandle, theme: cui.ThemeMode?, accent: cui.Accent?): Hud
```

Attach a CUI overlay to the host's WebGL2 context `gl`. The Hud borrows `gl`: it never closes the handle, and the page must keep the context alive until `close`. Builds the Hud's program, vertex array and buffers in `gl`.

Parameters: `gl`, a WebGL2RenderingContext handle; `theme`, `cui.THEME_LIGHT` (default) or `cui.THEME_DARK`; `accent`, `cui.ACCENT_*`.

Returns: the Hud; close it with `defer hud:close()`.

Raises: `cui.Error` `hud.create` when the WebGL2 setup or the CUI context fails; whatever the setup made in `gl` is deleted first.

### `Hud:ui`

```titan signature
function Hud:ui(): cui.Context
```

The Hud's UI context: widgets between `begin_frame` and `end_frame`, input between frames.

### `Hud:begin_frame`

```titan signature
function Hud:begin_frame(css_width: float, css_height: float, dpr: float, dt: float)
```

Begin a frame of `css_width` x `css_height` points at `dpr` device pixels per point. `dt` is the time since the previous frame in seconds (values outside (0, 3600) count as 1/60).

Raises: `hud.begin_frame` when a side is outside 1..16384 points or its physical size outside 1..16384 pixels; `frame.open` when a frame is already open; `callback.reentry` inside a CUI callback; `hud.closed` after `close`.

### `Hud:end_frame`

```titan signature
function Hud:end_frame()
```

End the frame: layout, paint callbacks and texture uploads run here.

Raises: `frame.closed` without an open frame; `frame.scope` inside a closure scope body; `callback.reentry` inside a CUI callback; the first failure of a callback that ran during the frame, with its original trace.

### `Hud:render`

```titan signature
function Hud:render(x: integer, y: integer, w: integer, h: integer)
```

Draw the last ended frame into the default framebuffer at the viewport (`x`, `y`, `w`, `h`), in pixels with a lower-left origin. `w` and `h` must equal the frame's pixel size (`floor(css_width * dpr + 0.5)` and the same for the height); `x` and `y` must be within ±16777216. One pass, no clear. Repeat it after every scene redraw until the next `begin_frame`.

Raises: `frame.none` before the first `end_frame` or while a frame is open; `hud.render` when `w` x `h` is not the frame's pixel size or the origin is out of range.

### `Hud:object_count`

```titan signature
function Hud:object_count(): integer
```

Before `close`, counts the presenter's tracked GL objects: its program, vertex array, two buffers, and one texture per live CUI texture. After `close`, returns 0 regardless of browser delete failures.

### `Hud:close`

```titan signature
function Hud:close()
```

Close the Hud (idempotent). Destroys the queued textures, then the CUI context, then attempts to delete each GL object the Hud created, once, continuing past delete failures. Host objects are never touched.

Raises: `frame.scope` inside a closure scope body; `callback.reentry` inside a CUI callback.

### `Hud:is_closed`

```titan signature
function Hud:is_closed(): boolean
```

Whether `close` ran.

### `hud_target`

```titan signature
function hud_target(): browser.BrowserHandle?
```

The HUD's own DOM hit target, when the page composed `cui-hud.bindings.mjs` and passed the element as its root `roots.hudtarget`: the element the page placed exactly over the region a Hud renders into. That manifest observes events delivered to this element alone (including captured pointer events that can continue outside its rectangle), nothing else of the page. Forward its events with `browser.listen_dom_events` to `hud:ui():input_*`; uncaptured events outside it stay on the page and keep the page's own default actions.

Returns: The hit-target handle, or `nil` if the page did not supply the hit-target binding. Other lookup failures propagate.

## GL state contract

`render` reads no host state. On entry it establishes its documented bindings and state:

- the default draw framebuffer (`bindFramebuffer(DRAW_FRAMEBUFFER, null)`);
- viewport and scissor box on the given rectangle;
- `BLEND` on with `blendEquation(FUNC_ADD)` and `blendFuncSeparate(ONE, ONE_MINUS_SRC_ALPHA, ONE, ONE_MINUS_SRC_ALPHA)` (premultiplied alpha);
- `DEPTH_TEST`, `CULL_FACE`, `STENCIL_TEST`, `RASTERIZER_DISCARD`, `SAMPLE_COVERAGE` and `SAMPLE_ALPHA_TO_COVERAGE` off, color mask all true;
- its program and vertex array, texture unit 0 with no sampler object bound (`bindSampler(0, null)`: CUI's textures sample with their own parameters);
- `UNPACK_ALIGNMENT` 1, `UNPACK_ROW_LENGTH` and the `UNPACK_SKIP_*` values 0, no Y flip or premultiplication, no `PIXEL_UNPACK_BUFFER`.

Two things only the host can set: the default framebuffer's draw buffer must be `BACK` (its default) and no transform feedback may be active during Hud calls.

On exit, including an exit by raise, it leaves:

- no program, vertex array, `ARRAY_BUFFER`, 2D texture or unit-0 sampler bound;
- `BLEND`, `SCISSOR_TEST`, `SAMPLE_COVERAGE` and `SAMPLE_ALPHA_TO_COVERAGE` off;
- texture unit 0, no unpack buffer, and the unpack pixel-store values above.

Texture uploads CUI makes at other times (`begin_frame`, `end_frame`, image calls) change only the active texture unit (to 0), the 2D texture binding (to none), the unpack buffer (to none) and the unpack pixel-store values above, whether they succeed or raise. Re-establish the scene's own state after any Hud call. The Hud never clears and never reads pixels back; it has no screenshot.

The Hud never reads or clears the host's GL error state (`getError` returns the host's own errors). It checks each texture against the context's `MAX_TEXTURE_SIZE` (`texture.create` above it); an allocation the browser refuses otherwise shows up only in the host's error state.

## Lifetime

A Hud dropped without `close` is retired by its finalizer: the CUI context is destroyed, but no GL call runs from a finalizer, so the Hud's GL objects stay in the context until the page discards it. `close` is the supported path.

After the host's context is lost and restored, the Hud's objects are gone: close it (its deletes do nothing on the lost objects) and attach a new Hud.
