# titan-cui

`titan-cui` brings [CUI](https://github.com/yappologistic/CUI), an immediate-mode GUI library written in C99, to Titan. Applications import header-free `cui.*` modules: they never write `foreign import`, never pass `-I`, and use only Titan types.

```titan
local cui = import "cui"
local app = import "cui.app"
local controls = import "cui.controls"

function main(_args: {string}): integer
  const window = app.create { title = "Hello", width = 360, height = 200 }
  defer window:close()
  local clicks = 0
  window:run(function (ui: cui.Context)
    if controls.button(ui, "Click me") then clicks = clicks + 1 end
    controls.text(ui, "Clicked " .. clicks .. " times")
  end)
  return 0
end
```

## Modules

| Module | Contents |
| --- | --- |
| [`cui`](reference/cui.md) | `Color` and semantic tokens, `Size`, `Vec2`/`Rect`, state cells, `TextBuffer`, `Context`, `Error`, enum constants |
| [`cui.app`](reference/cui-app.md) | Windows and the frame loop (`create`, `frame`, `run`, `screenshot`, `close`) |
| [`cui.layout`](reference/cui-layout.md) | `box`, `row`, `column`, `card`, `scroll`, `split`, `virtual_list`, spacing |
| [`cui.theme`](reference/cui-theme.md) | Light/dark, accents, token resolution, color math, fonts, the `Theme` view |
| [`cui.draw`](reference/cui-draw.md) | Custom painting with `canvas` and `DrawList`, textures with `Image` |
| [`cui.files`](reference/cui-files.md) | Path-based helpers: PNG files, images and fonts from disk (native) |
| [`cui.icons`](reference/cui-icons.md) | 168 Lucide icon strings |
| [`cui.controls`](reference/cui-controls.md) | Text, buttons, checkboxes, switches, sliders, segmented controls, feedback |
| [`cui.inputs`](reference/cui-inputs.md) | Text fields, text areas, search, numbers, select |
| [`cui.overlay`](reference/cui-overlay.md) | Dialogs, sheets, popovers, menus, tooltips, toasts |

All modules ship in one provider (`cui.so` + `cui.a`, `cui.dll` on Windows). A program links only the modules it imports.

## Platforms

| Platform | Window backend | Notes |
| --- | --- | --- |
| Linux, BSD | X11 (default), Wayland (`CUI_PLATFORM=wayland`), headless (`CUI_PLATFORM=headless`) | X11 needs the libX11 development package to build |
| macOS | Cocoa | |
| Windows | Win32 (MSYS2 CLANG64) | `cui.dll` |

OpenGL is loaded at run time when available; otherwise CUI draws with its software renderer. The browser target arrives with the companion rock `titan-cui-browser`.

## Guides

- Tutorial: [your first window](tutorials/first-window.md)
- How-to: [install and build](how-to/install-and-build.md), [persist with SQLite](how-to/persist-with-sqlite.md), [test offscreen](how-to/test-offscreen.md)
- Explanation: [binding conventions](explanation/binding-conventions.md), [frame loop and async](explanation/frame-loop-and-async.md), [ownership and lifetimes](explanation/ownership-and-lifetimes.md)
