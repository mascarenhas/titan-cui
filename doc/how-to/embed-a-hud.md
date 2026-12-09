# Embed a HUD in a web page

`cui.web` draws a CUI interface into a WebGL2 context that the host page owns, directly on top of the page's own scene. Unlike `cui.app`, a `cui.web.Hud` creates no canvas, registers no DOM listeners, and owns no animation loop. This guide walks through the host page and the Titan program, following `examples/orbital-hud/hud_main.browser.titan` and `examples/web/orbital-hud/hud.html`.

## Prepare the host page

Place a `<canvas>` for your WebGL2 scene and a transparent, focusable hit-target element (`#hud-target`) positioned directly over the rectangle where the HUD will draw:

```html
<div id="stage" style="position: fixed; inset: 0;">
  <canvas id="scene" style="display: block; width: 100%; height: 100%;"></canvas>
  <div id="hud-target" tabindex="0" aria-label="HUD controls"
       style="position: absolute; left: 0; top: 0; width: 360px; height: 380px; touch-action: none;"></div>
  <button id="detach" type="button" style="position: absolute; right: 12px; top: 12px;">Detach HUD</button>
</div>
```

Create the WebGL2 context on `#scene` (`preserveDrawingBuffer: false` works as long as the scene and HUD draw together in each frame). Then compose three generated bindings modules from `titan-cui-browser`:

- `cui.bindings.mjs` for base plumbing,
- `cui-webgl.bindings.mjs` for the WebGL2 calls `Hud` makes on your context, and
- `cui-hud.bindings.mjs` with `roots = { hudtarget: target }`, which grants event observation and synchronous `preventDefault` on `#hud-target` alone.

Pass the WebGL2 context (`hudgl`), your scene paint callback (`drawScene`, which returns the drawing buffer's height), and a startup hook (`hudReady`) as custom bindings:

```js
import create from "./orbital-hud-hud.mjs";
import * as cui from "./cui/cui.bindings.mjs";
import * as webgl from "./cui/cui-webgl.bindings.mjs";
import * as hudBindings from "./cui/cui-hud.bindings.mjs";

const canvas = document.getElementById("scene");
const target = document.getElementById("hud-target");
const gl = canvas.getContext("webgl2", { alpha: false, antialias: true, preserveDrawingBuffer: false });

let callables = null, ready;
const handedOver = new Promise(resolve => { ready = resolve; });
const generated = [
  cui.createGenerated({}, { allowAmbient: cui.requestedGlobalAnchors }),
  webgl.createGenerated({}, { allowAmbient: webgl.requestedGlobalAnchors }),
  hudBindings.createGenerated({ hudtarget: target }, { allowAmbient: hudBindings.requestedGlobalAnchors }),
];
const { bindings, reflection } = cui.composeBindings(generated, {
  hudgl: gl,
  drawScene,
  hudReady(requestFrame, close) {
    callables = { requestFrame, close };
    ready();
  },
});

const instance = create({ bindings, reflection });
// Settles when main returns or fails; a program that ends on its own is torn down too.
const running = instance.run([]).then(
  result => { if (result.kind === "failed") console.error(new TextDecoder().decode(result.bytes)); },
  error => console.error(error),
).finally(() => { void detach(); });   // never return the teardown promise: it awaits `running`
```

Sharing a host WebGL2 context is a same-trust boundary for that GL context: `cui-webgl.bindings.mjs` grants `WebGL2RenderingContext.getParameter` (used to read `MAX_TEXTURE_SIZE`) along with the drawing calls on `hudgl`.

## Build and attach the HUD

Compile your browser-only HUD module against `titan-cui-browser`, copy the bindings directory and the host page into `out/`, and serve `out/` over HTTP(S):

```sh
titanc -T browser --tree examples/orbital-hud -o out --exe out/orbital-hud-hud.mjs hud_main
cp -r "$(titanc --print-root)/lib/titan-browser/0.6/cui" out/
cp examples/web/orbital-hud/hud.html out/
```

In Titan, look up the hit target with `cui.web.hud_target()` (it returns `nil` if the page did not supply the hit-target binding), fetch the host's WebGL2 handle with `browser.binding("hudgl")`, and call `cui.web.attach_hud(gl, theme, accent)`. Close whichever `Hud` the panel holds at the end with `defer`, so explicit teardown attempts to delete the HUD's own GL objects on every exit path.

Each frame follows four steps: `begin_frame` (CSS width, CSS height, DPR, `dt`), build widgets on `hud:ui()`, `end_frame` (layout, paint callbacks, and texture uploads), and `render(x, y, w, h)` in device pixels with a lower-left origin. A frame draws nothing while the context is lost, attaches a new `Hud` first after a restore, and draws only the scene while the hit target has no area:

```titan module target=browser name=hud-recipe
local async = import "async"
local browser = import "browser"
local cui = import "cui"
local controls = import "cui.controls"
local layout = import "cui.layout"
local web = import "cui.web"
local math = import "math"
local timer = import "timer"

local type BV = browser.BrowserValue

local const THEME: cui.ThemeMode = cui.THEME_DARK
local const ACCENT: cui.Accent = cui.ACCENT_VIOLET
local const NO_POINTER: integer = -1

local function num(v: BV): float
  case v
  when is_float(f) then return f
  when is_integer(i) then return i
  else
  end
  return 0.0
end

local function str(v: BV): string
  case v
  when is_string(s) then return s
  else
  end
  return ""
end

local function flag(v: BV): boolean
  case v
  when is_boolean(b) then return b
  else
  end
  return false
end

local function physical(css: float, dpr: float): integer
  return math.tointeger(math.floor(css * dpr + 0.5)) or 0
end

local record Panel
  const gl: browser.BrowserHandle
  const scene: browser.BrowserHandle
  const target: browser.BrowserHandle
  hud: web.Hud
  const owner: async.Task<|value, value|>
  const token: async.ResumeToken
  local const listeners: {browser.BrowserRequest}
  raf: browser.BrowserRequest?
  waiting: boolean
  tick: boolean
  wanted: boolean
  playing: boolean
  animating: boolean
  closing: boolean
  sized: boolean
  lost: boolean      -- the context is lost: no frames until a request after the restore
  stale: boolean     -- the Hud's GL objects went with a lost context
  focused: boolean   -- the hit target has keyboard focus
  pointer: integer   -- the pointer holding a button, and that button
  button: cui.MouseButton?
  css_w: float
  css_h: float
  dpr: float
  last_ns: integer
end

local function Panel:wake()
  if self.waiting then
    self.waiting = false
    self.owner:resume(self.token)
  end
end

local function Panel:want()
  self.wanted = true
  self:wake()
end

local function Panel:sleep()
  self.waiting = true
  const p = self
  async.suspend(self.token, function () p.waiting = false end)
  self.waiting = false
end

local function Panel:open_raf()
  if self.raf ~= nil then return end
  const p = self
  self.raf = browser.listen_raf(function (_ts: float, _skipped: integer)
    p.tick = true
    p:wake()
  end)
end

local function Panel:close_raf()
  const r? = self.raf
  self.raf = nil
  if r ~= nil then r:close() end
end

-- Pending requests coalesce into one tick; playing and animating need a drawable area and a live context.
local function Panel:needs_frames(): boolean
  if self.closing then return false end
  if self.wanted then return true end
  return not self.lost and self.sized and (self.playing or self.animating)
end

local function Panel:context_lost(): boolean
  return flag(self.gl:invoke("isContextLost"))
end

-- Ends a held press without a click: the pointer leaves before the button comes up.
local function Panel:cancel_press()
  const b? = self.button
  if b == nil then return end
  self.button, self.pointer = nil, NO_POINTER
  const ui = self.hud:ui()
  ui:input_mouse_leave()
  ui:input_mouse_button(b, false)
end

local function Panel:reattach()
  self.lost, self.stale = false, false
  self:cancel_press()
  self.hud:close()
  self.hud = web.attach_hud(self.gl, THEME, ACCENT)
end

local function Panel:frame()
  self.wanted = false
  if self:context_lost() then
    self.lost = true
    return
  end
  if self.lost or self.stale then self:reattach() end
  const now = timer.monotonic_ns()
  const dt = (now - self.last_ns) / 1e9
  self.last_ns = now
  -- Draw the host's scene first; it returns the canvas drawing-buffer height in pixels.
  const height = math.tointeger(math.floor(num(self.scene:call()))) or 0
  if not self.sized then
    self.animating = false
    return
  end
  const hud = self.hud
  hud:begin_frame(self.css_w, self.css_h, self.dpr, dt)
  const ui = hud:ui()
  layout.card { ui = ui, id = "hud-card", width = cui.FILL, pad = 16.0, gap = 8.0, body = function ()
    controls.heading(ui, "HUD", 3)
    -- "###play" keeps one identity (and keyboard focus) across the label change.
    if controls.button(ui, self.playing and "Pause###play" or "Play###play") then
      self.playing = not self.playing
    end
  end }
  hud:end_frame()
  self.animating = ui:needs_redraw()
  const w, h = physical(self.css_w, self.dpr), physical(self.css_h, self.dpr)
  -- WebGL viewports count y upward from the bottom; place the HUD at the top-left corner.
  hud:render(0, height - h, w, h)
end
```

`w` and `h` passed to `hud:render` must equal `floor(css_w * dpr + 0.5)` and `floor(css_h * dpr + 0.5)` (otherwise `render` raises `hud.render`).

## Drive frames without flicker or idle burn

When `preserveDrawingBuffer` is `false`, the browser clears the drawing buffer after presentation. If the host page painted on its own animation frame and the HUD painted on another, one would overwrite or flicker against the other.

Keep one coordinator for composite frames:

1. While the HUD is attached, the host page does not run its own `requestAnimationFrame` loop. Whenever the host's scene changes or the canvas resizes, the host calls the `requestFrame()` callable exported through `hudReady`.
2. The RAF listener only flags a tick and wakes the owner Task. In that Task, call `drawScene`, build and end the HUD frame, then call `hud:render`, without suspending between drawing the scene and compositing the HUD.
3. `hud:render` establishes its documented bindings and state and never clears the framebuffer; the host must keep the default framebuffer's draw buffer set to `BACK` and end any active transform feedback before HUD calls. Your `drawScene` function must re-establish its own GL state (framebuffer, viewport, blend, scissor, program, VAO) before drawing, because `hud:render` and texture uploads leave CUI's exit state behind (see [GL state contract](../reference/cui-web.md#gl-state-contract)).
4. Keep `browser.listen_raf` open only while `needs_frames()` holds. Pending requests coalesce into a single tick, which can find the context still lost or draw only the host scene at zero HUD area. Continuous scheduling requires a drawable area, a live context, and playing or an animating control (`ui:needs_redraw()`). A paused, still HUD without a pending request requests no animation frames.

After a lost context is restored, the host rebuilds its own GL objects and calls `requestFrame("restored")`; the program closes the old `Hud` and attaches a new one before its next frame. The browser restores a lost context only if the host prevents the loss's default:

```js
canvas.addEventListener("webglcontextlost", event => event.preventDefault());
canvas.addEventListener("webglcontextrestored", () => {
  buildScene();                                  // the page's own program, VAO and buffers
  callables?.requestFrame.call("restored");
});
```

If the host's scene changes while the HUD's widgets have not changed, you can skip `begin_frame`/`end_frame` and call `hud:render(x, y, w, h)` again directly after `drawScene` to redraw the last ended frame.

## Route input between the HUD and the page

The `cui-hud.bindings.mjs` manifest observes events delivered to `roots.hudtarget` only (including captured pointer events that continue outside its rectangle while a drag holds pointer capture). Uncaptured events outside `#hud-target` stay on the host canvas's own handlers. Inside `#hud-target`, listen with `browser.listen_dom_events`, translate client coordinates into target-local CSS points, and forward events to `hud:ui()`:

- A press belongs to the pointer that made it, which also takes pointer capture and keyboard focus. Other pointers are ignored until it is released. `pointercancel` or `lostpointercapture` ends it without a click.
- Keys reach CUI only between the target's `focus` and `blur`. `prevent_codes` stops the defaults of the navigation keys the panel's controls use (Tab, Enter, Space, arrows, Home, End, Page Up and Down) while the target has focus. Other key defaults remain available to the page; unmapped keys still update CUI's modifier state. On `blur`, held keys and modifiers come up and no control keeps focus.

```titan module target=browser name=hud-recipe
local const NAVIGATION_KEYS: string = "Tab,Enter,NumpadEnter,Space,ArrowLeft,ArrowRight,ArrowUp,ArrowDown,Home,End,PageUp,PageDown"

local const KEYS: {string: cui.Key} = {
  ["Tab"] = cui.KEY_TAB, ["Enter"] = cui.KEY_ENTER, ["NumpadEnter"] = cui.KEY_ENTER, ["Space"] = cui.KEY_SPACE,
  ["Escape"] = cui.KEY_ESCAPE, ["ArrowLeft"] = cui.KEY_LEFT, ["ArrowRight"] = cui.KEY_RIGHT,
  ["ArrowUp"] = cui.KEY_UP, ["ArrowDown"] = cui.KEY_DOWN, ["Home"] = cui.KEY_HOME, ["End"] = cui.KEY_END,
  ["PageUp"] = cui.KEY_PAGE_UP, ["PageDown"] = cui.KEY_PAGE_DOWN,
}

local const SPECS: {browser.DomEventSpec} = {
  browser.DomEventSpec { type = "pointerdown", prevent_default = true },
  browser.DomEventSpec { type = "pointermove", coalesce = "replace" },
  browser.DomEventSpec { type = "pointerup" },
  browser.DomEventSpec { type = "pointercancel" },
  browser.DomEventSpec { type = "lostpointercapture" },
  browser.DomEventSpec { type = "pointerleave" },
  browser.DomEventSpec { type = "wheel", passive = false, prevent_default = true },
  browser.DomEventSpec { type = "contextmenu", prevent_default = true },
  browser.DomEventSpec { type = "keydown", prevent_codes = NAVIGATION_KEYS },
  browser.DomEventSpec { type = "keyup" },
  browser.DomEventSpec { type = "focus" },
  browser.DomEventSpec { type = "blur" },
}

local function Panel:origin(): (float, float)
  const r = self.target:invoke("getBoundingClientRect")
  case r
  when is_handle(rect) then
    defer rect:close()
    return num(rect:get("left")), num(rect:get("top"))
  else
  end
  return 0.0, 0.0
end

local function button_of(b: integer): cui.MouseButton?
  if b == 0 then return cui.MOUSE_LEFT end
  if b == 1 then return cui.MOUSE_MIDDLE end
  if b == 2 then return cui.MOUSE_RIGHT end
  return nil
end

local function mods_of(shift: BV, ctrl: BV, alt: BV, meta: BV): integer
  local m = 0
  if flag(shift) then m = m | cui.MOD_SHIFT end
  if flag(ctrl) then m = m | cui.MOD_CTRL end
  if flag(alt) then m = m | cui.MOD_ALT end
  if flag(meta) then m = m | cui.MOD_SUPER end
  return m
end

-- Pointer tuples: (type, ts, prevented, clientX, clientY, button, buttons, pointerId, ...).
local function Panel:pointer_event(kind: string, ...: BV)
  if #... < 8 then return end
  const id = math.tointeger(num(...[8])) or NO_POINTER
  const held = self.button ~= nil
  if held and id ~= self.pointer then return end
  if kind == "pointercancel" or kind == "lostpointercapture" then
    self:cancel_press()
    return
  end
  const ui = self.hud:ui()
  const ox, oy = self:origin()
  ui:input_mouse_move(num(...[4]) - ox, num(...[5]) - oy)
  const b? = button_of(math.tointeger(num(...[6])) or -1)
  if kind == "pointerdown" and b ~= nil and not held then
    self.pointer, self.button = id, b
    do
      self.target:invoke("setPointerCapture", ...[8])
    catch
    end
    do
      self.target:invoke("focus")
    catch
    end
    ui:input_mouse_button(b, true)
  elseif kind == "pointerup" and held and b == self.button then
    self.button, self.pointer = nil, NO_POINTER
    ui:input_mouse_button(b, false)
  end
end

-- Keyboard tuples: (type, ts, prevented, code, key, repeat, shift, ctrl, alt, meta, composing).
local function Panel:key_event(down: boolean, ...: BV)
  if #... < 11 or not self.focused then return end
  const k? = KEYS[str(...[4])]
  self.hud:ui():input_key(k or cui.KEY_NONE, down, mods_of(...[7], ...[8], ...[9], ...[10]))
end

local function Panel:dom_event(...: BV)
  if self.closing or #... < 3 then return end
  const kind = str(...[1])
  const ui = self.hud:ui()
  if kind == "wheel" then
    if #... < 7 then return end
    local scale = 100.0
    const mode = num(...[7])
    if mode == 1.0 then scale = 3.0 elseif mode == 2.0 then scale = 0.1 end
    ui:input_scroll(-num(...[4]) / scale, -num(...[5]) / scale)
  elseif kind == "pointerleave" then
    if self.button == nil then ui:input_mouse_leave() end
  elseif kind == "keydown" or kind == "keyup" then
    self:key_event(kind == "keydown", ...)
  elseif kind == "focus" then
    self.focused = true
    ui:input_focus(true)
  elseif kind == "blur" then
    self.focused = false
    ui:input_focus(false)
    ui:focus_id(0)
  else
    self:pointer_event(kind, ...)
  end
  self:want()
end
```

Setting `prevent_default = true` on `pointerdown`, `wheel`, and `contextmenu` stops browser selection, page scrolling, and the context menu synchronously inside the hit target while leaving the rest of the canvas untouched. The page gives focus back with Escape from its own `keydown` listener:

```js
function onEscape(event) { if (event.key === "Escape") target.blur(); }
target.addEventListener("keydown", onEscape);
```

## Run the panel

`main` lends the panel its callables, then loops: draw on a tick, keep the RAF listener open only while `needs_frames()` holds, and sleep. `close()` ends the loop; the `defer`s close the listeners and the animation frame, give back a held pointer capture, and close the `Hud`:

```titan module target=browser name=hud-recipe
local function Panel:stop()
  self.closing = true
  self:close_raf()
  for i = 1, #self.listeners do self.listeners[i]:close() end
  if self.button ~= nil then
    do
      self.target:invoke("releasePointerCapture", BV.is_float(self.pointer + 0.0))
    catch
    end
    self:cancel_press()
  end
end

function main(_args: {string}): integer
  const target? = web.hud_target()
  if target == nil then raise "compose cui-hud.bindings.mjs with roots.hudtarget" end
  defer target:close()
  const gl = browser.binding("hudgl")
  defer gl:close()
  const scene = browser.binding("drawScene")
  defer scene:close()
  const ready = browser.binding("hudReady")
  defer ready:close()

  const p = Panel {
    gl = gl, scene = scene, target = target, hud = web.attach_hud(gl, THEME, ACCENT),
    owner = async.running(), token = async.ResumeToken { source = "hud" }, listeners = {}, raf = nil,
    waiting = false, tick = false, wanted = true, playing = true, animating = false, closing = false,
    sized = false, lost = false, stale = false, focused = false, pointer = NO_POINTER, button = nil,
    css_w = 0.0, css_h = 0.0, dpr = 1.0, last_ns = timer.monotonic_ns(),
  }
  defer p.hud:close()   -- the Hud the panel holds at the end (a restore replaces it)
  defer p:stop()

  p.listeners[1] = browser.listen_dom_events(target, SPECS, function (...: BV): BV
    p:dom_event(...)
    return BV.is_nil()
  end, function (...: BV): BV
    -- (message, thrown, terminal): a terminal failure (the page went away) ends the program.
    if #... >= 3 and flag(...[3]) then
      p.closing = true
      p:wake()
    else
      p:want()
    end
    return BV.is_nil()
  end)
  p.listeners[2] = browser.listen_resize(target, function (w: float, h: float, _bw: float, _bh: float, dpr: float)
    p.css_w, p.css_h, p.dpr = w, h, dpr
    p.sized = w >= 1.0 and h >= 1.0
    p:want()
  end)

  ready:call(BV.is_callable(function (...: BV): BV
    if #... >= 1 and str(...[1]) == "restored" then p.stale = true end
    p:want()
    return BV.is_nil()
  end), BV.is_callable(function (...: BV): BV
    p.closing = true
    p:wake()
    return BV.is_nil()
  end))

  while not p.closing do
    if p.tick then
      p.tick = false
      p:frame()
    end
    if p:needs_frames() then p:open_raf() else p:close_raf() end
    if not p.closing then p:sleep() end
  end
  return 0
end
```

## Tear down cleanly

Detaching (a button, `pagehide`, or the program ending on its own) is one teardown, however often and whenever it is asked for, including while the program is still starting. Each step runs even if an earlier one fails, and the hit target is retired at the end so the region's clicks, wheels, and keys are the page's again:

```js
let teardown = null;
function detach() { return (teardown ??= retire()); }

async function retire() {
  await Promise.race([handedOver, running]);   // a starting program hands over its callables or ends
  const c = callables;
  callables = null;
  let closed = false;
  if (c) {
    try { await c.close.call(); closed = true; } catch { /* already ended */ }
  }
  if (closed) await running;                   // main returned: listeners, animation frame, Hud gone
  for (const f of c ? [c.requestFrame, c.close] : []) {
    try { f.release(); } catch { /* released with the instance */ }
  }
  try { await instance.dispose(); } catch { /* already disposed */ }
  target.removeEventListener("keydown", onEscape);   // retire the hit target
  target.blur();
  target.removeAttribute("tabindex");
  target.hidden = true;
  drawScene();                                 // the page's WebGL2 context is intact and draws on its own again
}

document.getElementById("detach").addEventListener("click", detach);
addEventListener("pagehide", detach);
```

Explicit `hud:close()` attempts deletion of the HUD's own shader program, vertex array, buffers, and textures; it does not delete the host's objects. Before `close`, `hud:object_count()` counts the presenter's tracked objects; after `close`, it returns `0` regardless of browser delete failures. If the browser loses and restores the host's WebGL2 context, close the old `Hud` and call `web.attach_hud(gl, ...)` again on the restored context.
