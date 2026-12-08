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
| [`cui.web`](reference/cui-web.md) | A CUI overlay drawn into a host page's own WebGL2 context (browser only) |

All modules ship in one provider (`cui.so` + `cui.a`, `cui.dll` on Windows; the browser's `cui.a` comes with the companion rock `titan-cui-browser`). A program links only the modules it imports.

## Platforms

| Platform | Window backend | Notes |
| --- | --- | --- |
| Linux, BSD | Wayland, X11 and headless in one provider, chosen when the window opens (`backend` option, `CUI_BACKEND`, else the first that works) | Building needs the X11 and Wayland development headers; programs load the system libraries at run time |
| macOS | Cocoa | |
| Windows | Win32 (MSYS2 CLANG64) | `cui.dll` |
| Browser | WebGL2, or CUI's software renderer on a Canvas 2D | companion rock `titan-cui-browser` |

OpenGL is loaded at run time when available; otherwise CUI draws with its software renderer. The same program runs unchanged on every platform, the browser included.

## Guides

- Tutorial: [your first window](tutorials/first-window.md)
- How-to: [install and build](how-to/install-and-build.md), [build and host a browser app](how-to/browser.md), [persist with SQLite](how-to/persist-with-sqlite.md), [test offscreen](how-to/test-offscreen.md)
- Explanation: [binding conventions](explanation/binding-conventions.md), [frame loop and async](explanation/frame-loop-and-async.md), [callbacks](explanation/callbacks.md), [ownership and lifetimes](explanation/ownership-and-lifetimes.md), [Linux window backends](explanation/linux-backends.md), [the browser presenter](explanation/browser-presenter.md)
