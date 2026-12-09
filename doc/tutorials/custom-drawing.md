# Custom drawing

In this tutorial, you will build `examples/orbital-hud`: a two-body Kepler orbit painted with `cui.draw`, animated while it plays (pausing stops its animation redraw requests), next to a resizable control panel. The same program opens a native window and runs in a web page as a full-viewport canvas, a fixed panel inside an article, or a transparent overlay over the page's own drawing.

The repository example splits this program into `orbit.titan`, `scene.titan`, `main.titan`, and a browser-only `hud_main.browser.titan`. Append the blocks below to one `main.titan` file, then build and run it after adding `main`.

## 1. Model the orbit

Start `main.titan` with the modules you need and the Kepler orbit model. `Orbit` stores the semi-major axis `a` (km), eccentricity `e`, elapsed time `t` since periapsis (s), whether the clock is playing, and the selected time-warp index into `WARPS`.

```titan module name=orbital
local cui = import "cui"
local app = import "cui.app"
local layout = import "cui.layout"
local controls = import "cui.controls"
local draw = import "cui.draw"
local icons = import "cui.icons"
local math = import "math"
local strings = import "string"

const MU: float = 398600.4418
const EARTH_RADIUS: float = 6378.137
const WARPS: {integer} = { 60, 600, 3600 }
local const WARP_LABELS: {string} = { "60\u{D7}", "600\u{D7}", "3600\u{D7}" }
local const MIN_A: float = 8000.0
local const MAX_A: float = 40000.0
local const MAX_E: float = 0.9

record Orbit
  a: float
  e: float
  t: float
  playing: boolean
  warp: integer
end

function Orbit.new(): Orbit
  return { a = 16000.0, e = 0.5, t = 0.0, playing = true, warp = 2 }
end

function solve_kepler(m: float, e: float): float
  local x = m
  if e > 0.8 then x = math.pi end
  for _ = 1, 50 do
    const step = (x - e * math.sin(x) - m) / (1.0 - e * math.cos(x))
    x = x - step
    if math.abs(step) < 1e-15 then break end
  end
  return x
end

function Orbit:period(): float
  return 2.0 * math.pi * math.sqrt(self.a * self.a * self.a / MU)
end

function Orbit:semi_minor(): float
  return self.a * math.sqrt(1.0 - self.e * self.e)
end

function Orbit:anomaly(t: float): float
  const n = math.sqrt(MU / (self.a * self.a * self.a))
  return solve_kepler(math.fmod(n * t, 2.0 * math.pi), self.e)
end

function Orbit:position(t: float): (float, float)
  const ea = self:anomaly(t)
  return self.a * (math.cos(ea) - self.e), self:semi_minor() * math.sin(ea)
end

function Orbit:velocity(t: float): (float, float)
  const ea = self:anomaly(t)
  const rate = math.sqrt(MU / (self.a * self.a * self.a)) / (1.0 - self.e * math.cos(ea))
  return -self.a * math.sin(ea) * rate, self:semi_minor() * math.cos(ea) * rate
end

function Orbit:radius(t: float): float
  return self.a * (1.0 - self.e * math.cos(self:anomaly(t)))
end

function Orbit:periapsis(): float
  return self.a * (1.0 - self.e)
end

function Orbit:apoapsis(): float
  return self.a * (1.0 + self.e)
end

function Orbit:sample(count: integer): {float}
  const points: {float} = {}
  const b = self:semi_minor()
  for k = 0, count - 1 do
    const ea = 2.0 * math.pi * k / count
    points[2 * k + 1] = self.a * (math.cos(ea) - self.e)
    points[2 * k + 2] = b * math.sin(ea)
  end
  return points
end

function Orbit:advance(dt: float)
  if not self.playing or not (dt > 0.0) then return end
  self.t = math.fmod(self.t + dt * WARPS[self.warp], self:period())
end

local function Orbit:reshape(a: float, e: float)
  const phase = self.t / self:period()
  self.a = a
  self.e = e
  self.t = phase * self:period()
end
```

`Orbit:reshape` keeps the satellite at the same fraction of its orbital period when you drag a slider, so changing the semi-major axis never makes the satellite jump across the ellipse.

## 2. Paint the orbit with `draw.canvas`

`draw.canvas` reserves a laid-out rectangle and runs your `paint(d, w, h)` closure when the frame ends, after layout has settled. Coordinates in `DrawList` are canvas-local points with `(0, 0)` at the top-left corner, so `View` maps orbital-plane kilometres (`+y` up, Earth at the origin) into canvas points (`+y` down):

```titan module name=orbital
const ORBIT_COLOR: cui.Color = cui.COLOR_ACCENT
const PERIAPSIS_COLOR: cui.Color = cui.rgb(0xf59e0b)
const SATELLITE_COLOR: cui.Color = cui.rgb(0xef4444)
local const EARTH_COLOR: cui.Color = cui.rgb(0x2563eb)
const SAMPLES: integer = 256
const MARKER_RADIUS: float = 5.0

record View
  const cx: float
  const cy: float
  const scale: float
end

function View.for_orbit(o: Orbit, w: float, h: float): View
  const margin = 24.0
  const width = 2.0 * o.a
  const height = 2.0 * math.max(o:semi_minor(), EARTH_RADIUS)
  const scale = math.min((w - 2.0 * margin) / width, (h - 2.0 * margin) / height)
  return { cx = w / 2.0 + o.a * o.e * scale, cy = h / 2.0, scale = math.max(scale, 1e-6) }
end

function View:point(x: float, y: float): (float, float)
  return self.cx + x * self.scale, self.cy - y * self.scale
end

function draw_orbit(d: draw.DrawList, o: Orbit, w: float, h: float)
  const v = View.for_orbit(o, w, h)
  const km = o:sample(SAMPLES)
  const pts: {float} = {}
  for k = 1, #km, 2 do
    const x, y = v:point(km[k], km[k + 1])
    pts[k] = x
    pts[k + 1] = y
  end
  d:circle(v.cx, v.cy, math.max(EARTH_RADIUS * v.scale, 3.0), EARTH_COLOR)
  d:polyline(pts, 2.0, ORBIT_COLOR, true)
  const px, py = v:point(o:periapsis(), 0.0)
  d:circle(px, py, MARKER_RADIUS, PERIAPSIS_COLOR)
  const sx, sy = o:position(o.t)
  const qx, qy = v:point(sx, sy)
  d:line(v.cx, v.cy, qx, qy, 1.0, cui.COLOR_TEXT_MUTED)
  d:circle(qx, qy, 6.0, SATELLITE_COLOR)
end
```

Notice two things inside `draw_orbit`:

- `ORBIT_COLOR` is `cui.COLOR_ACCENT` and the radius line uses `cui.COLOR_TEXT_MUTED`: semantic tokens work in `DrawList` just as they do in widgets, so the drawing follows theme and accent changes.
- A paint function runs inside CUI's end-of-frame pass. Only draw with `d` and read your own state there; never build widgets or call frame methods inside `paint` (see [Callbacks](../explanation/callbacks.md)).

## 3. Animate only while playing

To animate without spinning an idle window, advance the orbit by `ui:delta_time()` and call `ui:request_redraw()` only while `o.playing` is true:

```titan module name=orbital
function step(ui: cui.Context, o: Orbit)
  if not o.playing then return end
  o:advance(ui:delta_time())
  ui:request_redraw()
end
```

Requests keep the animation moving; the native presenter or timer and the browser's animation scheduler pace animated frames. Pausing stops requesting animation frames, but input, resizes, or other CUI deadlines can still redraw, and Cocoa and Win32 use bounded waits.

## 4. Lay out the controls beside the canvas

Build the control panel inside a `layout.card` (Play/Pause button, time-warp `controls.segmented`, eccentricity and semi-major-axis `controls.slider`s, and live altitude/speed/period text), then place it beside the canvas with `layout.split`:

```titan module name=orbital
const THEME: cui.ThemeMode = cui.THEME_DARK
const ACCENT: cui.Accent = cui.ACCENT_VIOLET

local function km(v: float): string
  return strings.format("%.0f km", v)
end

function Orbit:build_hud(ui: cui.Context)
  layout.card { ui = ui, id = "orbit-panel", width = cui.FILL, pad = 16.0, gap = 10.0, body = function ()
    controls.heading(ui, "Orbit", 3)
    layout.row { ui = ui, gap = 8.0, body = function ()
      const label = self.playing and "Pause" or "Play"
      const icon = self.playing and icons.PAUSE or icons.PLAY
      if controls.button { ui = ui, label = label, icon = icon, variant = cui.BUTTON_PRIMARY } then
        self.playing = not self.playing
      end
      const changed, index = controls.segmented(ui, "warp", WARP_LABELS, self.warp)
      if changed then self.warp = index end
    end }
    const e_changed, e = controls.slider { ui = ui, label = "Eccentricity", min = 0.0, max = MAX_E, value = self.e,
                                           show_value = true, format = "%.2f" }
    if e_changed then self:reshape(self.a, e) end
    const a_changed, a = controls.slider { ui = ui, label = "Semi-major axis", min = MIN_A, max = MAX_A, value = self.a,
                                           show_value = true, format = "%.0f km", step = 500.0 }
    if a_changed then self:reshape(a, self.e) end
    const vx, vy = self:velocity(self.t)
    controls.text(ui, "Altitude " .. km(self:radius(self.t) - EARTH_RADIUS))
    controls.text(ui, strings.format("Speed %.2f km/s", math.sqrt(vx * vx + vy * vy)))
    controls.text(ui, strings.format("Period %.2f h", self:period() / 3600.0))
    controls.secondary(ui, "Periapsis " .. km(self:periapsis() - EARTH_RADIUS) .. " \u{B7} apoapsis "
      .. km(self:apoapsis() - EARTH_RADIUS))
  end }
end

record Screen
  const orbit: Orbit
  ratio: float
end

function Screen.new(o: Orbit): Screen
  return { orbit = o, ratio = 0.36 }
end

function Screen:build(ui: cui.Context)
  const o = self.orbit
  self.ratio = layout.split { ui = ui, id = "orbital", ratio = self.ratio, min_first = 260.0, min_second = 200.0,
    body_first = function ()
      layout.column { ui = ui, pad = 16.0, width = cui.FILL, body = function () o:build_hud(ui) end }
    end,
    body_second = function ()
      const _ = draw.canvas { ui = ui, id = "view", width = cui.FILL, height = cui.FILL,
                              paint = function (d: draw.DrawList, w: float, h: float) draw_orbit(d, o, w, h) end }
    end }
end
```

Add `main` to parse `--snapshot`, `--overlay`, and `--mount=NAME`, open the window, and run `step` and `Screen:build` each frame. `overlay` and `mount` are accepted on every target and take effect in the browser:

```titan module name=orbital
local function snapshot_orbit(): Orbit
  const o = Orbit()
  o.t = o:period() / 3.0
  o.playing = false
  return o
end

local function has(args: {string}, flag: string): boolean
  for i = 1, #args do
    if args[i] == flag then return true end
  end
  return false
end

local function value_of(args: {string}, prefix: string): string?
  for i = 1, #args do
    const a = args[i]
    if strings.sub(a, 1, #prefix) == prefix then return strings.sub(a, #prefix + 1) end
  end
  return nil
end

function main(args: {string}): integer
  const o = has(args, "--snapshot") and snapshot_orbit() or Orbit()
  const s = Screen(o)
  const window = app.create { title = "Orbital HUD", width = 960, height = 600, theme = THEME, accent = ACCENT,
                              overlay = has(args, "--overlay"), mount = value_of(args, "--mount=") }
  defer window:close()
  window:run(function (ui: cui.Context)
    step(ui, o)
    s:build(ui)
  end)
  return 0
end
```

Build and run natively:

```sh
titanc -o build --exe build/orbital-hud main
./build/orbital-hud
```

Drag the divider between the control panel and the canvas, stretch the eccentricity slider while the satellite moves, and click **Pause** to freeze it.

## 5. Mount it in a web page

Compile the same `main.titan` for the browser (see [Build and host a browser app](../how-to/browser.md)):

```sh
titanc -T browser -o out --exe out/orbital-hud.mjs main
cp -r "$(titanc --print-root)/lib/titan-browser/0.6/cui" out/
cp examples/web/orbital-hud/index.html examples/web/orbital-hud/panel.html examples/web/orbital-hud/overlay.html out/
```

Serve `out/` over HTTP(S). The same compiled `.mjs`/`.wasm` image works in all three staged pages from `examples/web/orbital-hud/`:

- **Full viewport** (`index.html`): composes `cui.bindings.mjs`, `cui-page.bindings.mjs`, and `cui-webgl.bindings.mjs` on a full-screen `#app` container.
- **Fixed panel inside an article** (`panel.html`): uses the confined `cui-panel.bindings.mjs` profile with a page-owned `480 x 360` `<canvas>` and hidden `<textarea>`. The app has no document access, and scrolling outside the panel scrolls the article.
- **Transparent overlay over a host canvas** (`overlay.html`): stacks `#app` above a `<canvas id="sky">` painted by the page and passes `["--overlay"]` to `instance.run(args)`. Because `app.create` receives `overlay = true`, the canvas clears to transparent wherever CUI draws nothing, so the page's star field shows through around the orbit and card.

When the host page owns its own WebGL2 context and wants CUI drawn directly into the same framebuffer without a second canvas, use a browser-only entry point with `cui.web.attach_hud` (as `examples/orbital-hud/hud_main.browser.titan` does, reusing the same `Orbit:build_hud` control panel). See [Embed a HUD in a web page](../how-to/embed-a-hud.md) for the complete host and Titan recipe.

## 6. Test the drawing and idle behavior

`examples/orbital-hud/tests/` verifies three layers:

- `orbit_test.titan` checks Kepler equation residuals, orbital period, specific orbital energy conservation, ellipse sampling, and clock wrapping and pausing.
- `view_test.titan` renders the paused snapshot offscreen, resolves `cui.COLOR_ACCENT` with `theme.resolve(ui, ...)`, checks that the periapsis marker lights the pixel at `View.for_orbit`'s projected coordinate and not 20 pixels away, counts the accent-colored ellipse pixels inside the canvas rectangle, and clicks the **Play** button to verify `ui:needs_redraw()` turns true.
- `idle_test.titan` opens a hidden `app.App` and verifies that a paused orbit produces zero frames in one second in `"embedded"` wake mode, while a playing orbit is paced rather than spinning.

Here is how to verify painted pixels on an offscreen `Context` with `theme.resolve`:

```titan module
local cui = import "cui"
local draw = import "cui.draw"
local theme = import "cui.theme"
local math = import "math"
local strings = import "string"
local test = import "test"

local function near(px: string, w: integer, x: integer, y: integer, c: cui.Color, tol: integer): boolean
  const i = (y * w + x) * 4 + 1
  const r, g, b = strings.byte(px, i), strings.byte(px, i + 1), strings.byte(px, i + 2)
  return math.abs(r - ((c >> 24) & 0xff)) <= tol
    and math.abs(g - ((c >> 16) & 0xff)) <= tol
    and math.abs(b - ((c >> 8) & 0xff)) <= tol
end

function test_painted_circle_uses_resolved_accent(_: test.Context)
  const w, h = 200, 200
  const ui = cui.Context.offscreen(w, h, 1.0, cui.THEME_DARK, cui.ACCENT_VIOLET)
  defer ui:close()
  const paint = function (d: draw.DrawList, cw: float, ch: float)
    d:circle(cw / 2.0, ch / 2.0, 24.0, cui.COLOR_ACCENT)
  end
  for _ = 1, 2 do
    ui:frame(function (u: cui.Context)
      const _ = draw.canvas { ui = u, id = "dot", width = cui.FILL, height = cui.FILL, paint = paint }
    end)
  end
  const px = ui:render_rgba()
  const accent = theme.resolve(ui, cui.COLOR_ACCENT)
  test.assert(near(px, w, 100, 100, accent, 8), "center pixel is lit in the theme accent")
  test.assert(not near(px, w, 10, 10, accent, 40), "corner pixel is background")
end
```

Comparing resolved colors with a tolerance keeps pixel tests portable across compilers and build profiles. See [Test offscreen](../how-to/test-offscreen.md) for running tests natively and in the browser.
