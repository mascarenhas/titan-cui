# titan-cui

`titan-cui` binds [CUI](https://github.com/yappologistic/CUI), an immediate-mode GUI library written in C99, to Titan across 24 header-free `cui.*` modules across targets (23 native, 22 browser): 20 low-level binding modules (`cui.files` and `cui.hud` are native-only and `cui.web` is browser-only) plus 4 pure-Titan high-level model modules (`cui.views`, `cui.kanban`, `cui.forms`, `cui.commands`) shared on both targets. Applications never write `foreign import`, never pass `-I`, and use only Titan types. Use the shared APIs to compile the same application for native windows (Wayland, X11, macOS, or Windows) and the browser.

```titan module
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

Follow **Part I** to build working applications step by step, consult **Part II** for task recipes, look up exact signatures in **Part III**, and read **Part IV** for how the bindings and runtimes work. If you use a coding agent with `titan-cui`, load the operational skill shipped with this manual at [skills/titan-cui/SKILL.md](../skills/titan-cui/SKILL.md).

## Part I — Tutorials

| Tutorial | Summary |
| --- | --- |
| [Your first window](tutorials/first-window.md) | Build `examples/hello-cui`: a window with a heading, a switch, and a button that counts clicks. |
| [Build a dashboard](tutorials/build-a-dashboard.md) | Build `examples/async-dashboard`: charts and metrics fed by Tasks and timers; the feed wakes the window when samples arrive. |
| [Custom drawing](tutorials/custom-drawing.md) | Build `examples/orbital-hud`: paint with `cui.draw`, animate, and lay a HUD over a host page. |

## Part II — How-to Guides

| Guide | Summary |
| --- | --- |
| [Install and build](how-to/install-and-build.md) | Install the rock, the Linux build headers, linking, and building from a checkout. |
| [Use the generated components](how-to/use-generated-components.md) | Call the generated modules: options, records, results, in/out arrays, state types, and indexes. |
| [Build a managed tree](how-to/managed-tree.md) | Drive `views.Tree` over your own values with drag-and-drop, context menus, and lazy loading. |
| [Build a sortable table, data grid, and list](how-to/tables-and-grids.md) | Use `views.Table`, virtualized `Table:grid`, and stable-identity or reorderable `views.List`. |
| [Build a kanban board](how-to/kanban-board.md) | Own lanes and draggable cards with `kanban.Board` and `kanban.Lane`. |
| [Build validated forms, typed choices, and command palettes](how-to/forms-and-palettes.md) | Bind options with `forms.Choice`, validate fields with `forms.Form`, and run closures from `commands.Palette`. |
| [Build and host a browser app](how-to/browser.md) | Build the same program for a web page with `titan-cui-browser`, compose the bindings, and serve it. |
| [Embed a HUD in a web page](how-to/embed-a-hud.md) | Draw a CUI overlay into a host page's own WebGL2 context with `cui.web`. |
| [Ship a static binary](how-to/ship-a-static-binary.md) | Link one Unix `--static` executable that opens on each compiled Linux/BSD backend without linking window-system libraries. |
| [Persist with SQLite](how-to/persist-with-sqlite.md) | Keep application state in a SQLite file with `titan.sqlite3` without blocking the interface. |
| [Test offscreen](how-to/test-offscreen.md) | Test interfaces without a window: offscreen contexts, simulated input, and pixel checks. |

## Part III — Reference

### High-level models

Pure-Titan modules over the bindings, shared on both native and browser targets, with no cross-imports between them.

| Module | Contents |
| --- | --- |
| [`cui.views`](reference/cui-views.md) | Typed `Column`, managed `Tree` (drag-and-drop, sorting, lazy `Load`), `Table` (plain and virtualized `grid`), and stable-identity / reorderable `List` |
| [`cui.kanban`](reference/cui-kanban.md) | Single-owner `Board`, `Lane`, `Move`, and `BoardEvents` over your own card values |
| [`cui.forms`](reference/cui-forms.md) | `submitted`/`changed` predicates, typed `Choice` controls, and validated `Form` over live `cui` cells and buffers |
| [`cui.commands`](reference/cui-commands.md) | Searchable `Palette` whose commands carry Titan action closures directly |

### Bindings

| Module | Contents |
| --- | --- |
| [`cui`](reference/cui.md) | `Color` and semantic tokens, `Size`, `Vec2`/`Rect`, state cells, `TextBuffer`, `Context`, `Error`, enum constants, shared records |
| [`cui.app`](reference/cui-app.md) | Windows and the frame loop: `create`, `frame`, `run`, `screenshot`, viewport touch and safe-area metadata, close interception, `close` |
| [`cui.layout`](reference/cui-layout.md) | `box`, `row`, `column`, `card`, `scroll` (with touch-scroll and inertia), `split`, `virtual_list`, spacing |
| [`cui.theme`](reference/cui-theme.md) | Light and dark, accents, touch density, token resolution, color math, fonts, glyph coverage (`has_glyph`), strings, the `Theme` view |
| [`cui.draw`](reference/cui-draw.md) | Custom painting with `canvas` and `DrawList` (including `wheel_region` and `touch_region`), textures with `Image`, render targets shared with another GPU renderer, animation, custom components |
| [`cui.files`](reference/cui-files.md) | Path-based helpers: PNG files, images and fonts from disk (native only) |
| [`cui.icons`](reference/cui-icons.md) | 200 Lucide icon strings |
| [`cui.web`](reference/cui-web.md) | A CUI overlay drawn into a host page's own WebGL2 context (browser only) |
| [`cui.hud`](reference/cui-hud.md) | A CUI overlay drawn into a host application's own OpenGL 3.3 core / ES 3 context (native only) |
| [`cui.controls`](reference/cui-controls.md) | Basics, actions, selection and feedback: text, buttons, checkboxes, sliders, badges, alerts, spinners |
| [`cui.inputs`](reference/cui-inputs.md) | Inputs and pickers: text fields, search, numbers, tags, dates, colors, select, knobs |
| [`cui.navigation`](reference/cui-navigation.md) | Tabs, breadcrumbs, pagination, steppers, menu bars, toolbars, status bars, docking |
| [`cui.overlay`](reference/cui-overlay.md) | Dialogs, sheets, popovers, menus, tooltips, toasts, the command palette |
| [`cui.data`](reference/cui-data.md) | Tables, data grids, trees, code and diff views, logs, terminals, markdown, inspectors |
| [`cui.charts`](reference/cui-charts.md) | Line, bar, donut, scatter, heatmap, sankey, treemap and other charts |
| [`cui.planning`](reference/cui-planning.md) | Kanban boards, node editors, Gantt charts, calendars |
| [`cui.devtools`](reference/cui-devtools.md) | Request bars, traces, stack traces, regex and query tools, test explorers |
| [`cui.ai`](reference/cui-ai.md) | Chat composers, reasoning and tool-call views, agent plans, model pickers, voice |
| [`cui.instruments`](reference/cui-instruments.md) | Dot charts, event tracks, readouts, and the canvas toolbars and selection bars |
| [`cui.social`](reference/cui-social.md) | Conversation, media and motion: chat messages, carousels, image viewers, animated text |

## Part IV — Explanation

| Topic | Summary |
| --- | --- |
| [Binding conventions](explanation/binding-conventions.md) | How a CUI C call maps to Titan: names, options, values and cells, scopes, errors. |
| [Model views](explanation/model-views.md) | How the high-level model layer works: return events, locks and note-then-apply, callbacks, identity, snapshots, and lazy loading. |
| [How the catalog is generated](explanation/how-the-catalog-is-generated.md) | From CUI's API catalog and C declarations to classified, generated Titan modules. |
| [Frame loop and async](explanation/frame-loop-and-async.md) | How a window waits inside the async scheduler so Tasks, timers and I/O run beside it. |
| [Callbacks](explanation/callbacks.md) | How CUI calls back into Titan closures while a C function runs. |
| [Ownership and lifetimes](explanation/ownership-and-lifetimes.md) | What you close, what CUI keeps between frames, and how frame memory works. |
| [Linux window backends](explanation/linux-backends.md) | Headless plus optional Wayland and X11 in one provider, chosen when the window opens. |
| [The browser presenter](explanation/browser-presenter.md) | How `cui.app` presents frames in a web page with WebGL2 or a Canvas 2D. |

## Platforms

| Platform | Window backend | Notes |
| --- | --- | --- |
| Linux, BSD | Headless plus optional Wayland and X11 in one provider when their headers are available at build time (`backend` option, `CUI_BACKEND`, else automatic selection) | Building Wayland/X11 needs their development headers; the default provider loads window-system libraries on demand |
| macOS | Cocoa | |
| Windows | Win32 (MSYS2 CLANG64) | `cui.dll` |
| Browser | WebGL2, or CUI's software renderer on a Canvas 2D | companion rock `titan-cui-browser` |

Modules ship in one compiled provider per target (`cui.so` + `cui.a` on Unix, `cui.dll` on Windows; the browser's `cui.a` comes with the companion rock `titan-cui-browser`). The default Linux provider loads OpenGL at run time when available (otherwise CUI draws with its software renderer); macOS and Windows link their platform OpenGL libraries.
