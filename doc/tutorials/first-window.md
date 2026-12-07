# Your first window

This tutorial builds `examples/hello-cui/main.titan`: a window with a heading, a switch, and a button that counts clicks.

## 1. Import the modules you use

```titan
local cui = import "cui"
local app = import "cui.app"
local layout = import "cui.layout"
local controls = import "cui.controls"
local icons = import "cui.icons"
local strings = import "string"
```

Each `cui.*` module is separate, so the program links only what it imports. None of them requires `foreign import` or C headers.

## 2. Keep the state in a record

Immediate-mode UIs rebuild the interface every frame from your data. Put that data in an ordinary record:

```titan
record State
  clicks: integer
  notify: boolean
end
```

## 3. Describe one frame

```titan
function build(ui: cui.Context, s: State)
  layout.column { ui = ui, pad = 32.0, gap = 16.0, width = cui.FILL, body = function ()
    controls.heading(ui, "Hello, CUI", 2)
    controls.secondary(ui, "A native window, a few components and no dependencies.")
    const _, notify = controls.switch(ui, "Notifications", s.notify)
    s.notify = notify
    layout.row { ui = ui, gap = 8.0, body = function ()
      if controls.button { ui = ui, label = "Click me", variant = cui.BUTTON_PRIMARY, icon = icons.PLUS } then
        s.clicks = s.clicks + 1
      end
      controls.text(ui, strings.format("Clicked %d times", s.clicks))
    end }
  end }
end
```

- Options are named parameters: `controls.button { ui = ui, label = "Click me", variant = cui.BUTTON_PRIMARY }`. Without options the positional form works: `controls.button(ui, "Cancel")`.
- Controls that edit a value return it: `switch` returns `(changed, value)`, and you store the new value in your record.
- Containers take a `body` function. For hot loops, the `layout.begin_row`/`layout.end_row` pair with `defer` avoids the closure.

## 4. Open the window and run the loop

```titan
function main(_args: {string}): integer
  const window = app.create { title = "Hello, CUI", width = 480, height = 360 }
  defer window:close()
  const s: State = { clicks = 0, notify = false }
  window:run(function (ui: cui.Context) build(ui, s) end)
  return 0
end
```

`window:run(body)` is the same as `while window:frame() do body(window:ui()) end`; use the explicit loop when you need to do something between frames. `defer window:close()` releases the window on every exit path.

## 5. Build and run

With `titan-cui` installed:

```sh
titanc -o build --exe build/hello-cui main
./build/hello-cui
```

Set `CUI_SCREENSHOT=hello.png` to render a few frames, save a PNG, and exit, which is handy on machines without a display.
