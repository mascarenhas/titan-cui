# Test offscreen

Most UI behavior can be tested without a window: `cui.Context.offscreen` renders with CUI's software renderer into memory.

```titan module
local cui = import "cui"
local controls = import "cui.controls"
local test = import "test"

function test_button(_: test.Context)
  const ui = cui.Context.offscreen(320, 200)
  defer ui:close()
  local clicks = 0
  local rect = cui.Rect(0.0, 0.0, 0.0, 0.0)
  const body = function (u: cui.Context)
    if controls.button(u, "Go") then clicks = clicks + 1 end
    rect = u:last_rect()
  end
  for _ = 1, 3 do ui:frame(body) end          -- let layout settle
  ui:input_mouse_move(rect.x + rect.w / 2.0, rect.y + rect.h / 2.0)
  ui:frame(body)
  ui:input_mouse_button(cui.MOUSE_LEFT, true)
  ui:frame(body)
  ui:input_mouse_button(cui.MOUSE_LEFT, false)
  ui:frame(body)
  test.assert(clicks == 1, "one click")
end
```

## What you can drive

- Frames: `ui:frame(body)` or `ui:begin_frame()` / `ui:end_frame()`. Widgets raise `frame.closed` outside a frame.
- Input between frames: `input_mouse_move`, `input_mouse_button`, `input_scroll`, `input_key`, `input_text`, `input_focus`, `input_touch`, `input_touch_move`, `input_touch_cancel`, and `input_pointer_kind`. CUI's touch-gesture recognizer (touch-scroll, inertia, slop deferral, pinch-to-wheel) is enabled by default on offscreen contexts; call `ui:set_touch_gestures(false)` only in raw-touch-only tests that feed both touch and mouse events manually.
- Glyph coverage: `theme.has_glyph(ui, codepoint, font?)` verifies that every visible character in a label or catalog exists in the active font stack without rendering a `.notdef` fallback rectangle.
- Pixels: `ui:render_rgba()` returns straight RGBA bytes of the last ended frame (repeatable); `ui:render_size()` gives its size; `files.save_png` writes a PNG.
- Rectangles: `ui:last_rect()` after a component, or `ui:rect_of(id)` with the id a container returns (give the box an explicit `id`).

Offscreen contexts are deterministic (one rendering thread). For pixel assertions prefer semantic probes, for example comparing a swatch with `theme.resolve(ui, cui.COLOR_ACCENT)`, over exact checksums, which differ between compilers and build profiles.

## Window tests

`cui.app` tests need a backend. On the default `linux` multi-backend archive,
`make test` selects the display via `CUI_TEST_BACKEND`: `x11` runs in a private
Xvfb started with `-noreset`, `wayland` runs in a private headless `cage`, and
`CUI_TEST_BACKEND=headless` runs with no display at all. When running a
standalone test or application executable directly, pass `CUI_BACKEND=headless`
to select the headless backend at run time. `CUI_PLATFORM=headless` is the
build-time option that compiles a headless-only provider without X11 or Wayland
headers (see [Install and build](install-and-build.md)). Required CI cells set
`CUI_REQUIRE_APP=1`, so a failing `app.create` fails the test instead of
skipping it. Run test executables under an external `timeout`, so a stalled
platform wait fails instead of hanging.

## Visual proof

A native program run with `CUI_SCREENSHOT=<file>.png` tries to write that PNG after `CUI_SCREENSHOT_FRAMES` presented frames (default 90) and then leaves its frame loop; on Linux without a display add `CUI_BACKEND=headless`. `make screenshot` runs every example that way (20 frames, software renderer) and checks that each PNG was written. In the browser, use `App:screenshot()` instead.
