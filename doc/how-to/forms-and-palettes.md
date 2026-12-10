# Build validated forms, typed choices, and command palettes

Use [`cui.forms`](../reference/cui-forms.md) to bind single-selection controls directly to Titan values and to validate multi-field forms without duplicating field state. Use [`cui.commands`](../reference/cui-commands.md) to drive a searchable command palette whose entries execute Titan closures directly.

## Bind typed options with `Choice`

`forms.Choice<|T|>` maps any distinct Titan values—strings, records, unions, booleans, or even filter functions—to display labels. Render the choice as a segmented control, radio group, or select dropdown, then read the active value with `get()`:

```titan module
local cui = import "cui"
local forms = import "cui.forms"
local inputs = import "cui.inputs"
local navigation = import "cui.navigation"

record Item
  const title: string
  const done: boolean
end

type Filter = function (Item): boolean

local const SHOW_ALL: Filter = function (_: Item): boolean return true end
local const SHOW_ACTIVE: Filter = function (it: Item): boolean return not it.done end
local const SHOW_DONE: Filter = function (it: Item): boolean return it.done end

record FilterBar
  const filter: forms.Choice<|Filter|>
  const tab: forms.Choice<|string|>
  const tab_labels: {string}
  const draft: cui.TextBuffer
end

--- Create typed choices for a segmented filter and a tab bar.
function make_filter_bar(): FilterBar
  const tab = forms.Choice<|string|>({ "tasks", "archive" }, { "Tasks", "Archive" })
  return FilterBar {
    filter = forms.Choice<|Filter|>({ SHOW_ALL, SHOW_ACTIVE, SHOW_DONE }, { "All", "Active", "Done" }),
    tab = tab,
    tab_labels = tab:labels(),
    draft = cui.TextBuffer(""),
  }
end

--- Draw the filter controls and check whether Enter submitted the text field.
function draw_filter_bar(ui: cui.Context, bar: FilterBar): (boolean, Filter, string)
  const enter = forms.submitted(inputs.input { ui = ui, id = "new-item", buffer = bar.draft, width = cui.FILL })
  bar.filter:segmented(ui, "filter")
  const changed, idx = navigation.tabs { ui = ui, id = "tabs", items = bar.tab_labels, index = bar.tab:index() }
  bar.tab:pick(changed, idx)
  return enter, bar.filter:get(), bar.tab:get()
end
```

For low-level index widgets such as `navigation.tabs` that take `{string}`, call `choice:labels()` once during initialization, keep the detached Array, and pass the widget's `(changed, index)` result back to `choice:pick`.

## Build a validated form

Register fields on a `forms.Form` once when creating your screen state. Each registration method returns the live `cui` state object (`cui.TextBuffer`, `cui.Bool`, `cui.Double`, or `Choice<|T|>`) that holds the value directly—read it when `Form:show` returns `true`. Error messages stay hidden until the first submit attempt (clicking the submit button, pressing Enter in a text field, or calling `Form:submit`), then update live until `Form:reset`:

```titan module
local cui = import "cui"
local controls = import "cui.controls"
local forms = import "cui.forms"
local layout = import "cui.layout"

record ProfileForm
  const form: forms.Form
  const name: cui.TextBuffer
  const port: cui.Double
  const tls: cui.Bool
  const role: forms.Choice<|string|>
  const agreed: cui.Bool
end

--- Build a validated settings form including a custom checkbox row.
function make_profile_form(): ProfileForm
  const form = forms.Form()
  const name = form:text {
    label = "Service name",
    placeholder = "telemetry",
    required = true,
    validate = function (s: string): string?
      if #s < 3 then return "Name must be at least 3 characters" end
      return nil
    end,
  }
  const port = form:number { label = "Port", min = 1024.0, max = 65535.0, value = 8080.0, step = 1.0, decimals = 0 }
  const tls = form:toggle("Enable TLS", true, "Require HTTPS on incoming connections")
  const role = form:choice("Role", forms.Choice<|string|>({ "reader", "writer" }, { "Reader", "Writer" }))
  const agreed = cui.Bool(false)

  form:row {
    build = function (u: cui.Context)
      controls.checkbox { ui = u, label = "Accept deployment terms", value_cell = agreed }
    end,
    check = function (): string?
      if not agreed:get() then return "Accept the terms before saving" end
      return nil
    end,
    reset = function ()
      agreed:set(false)
    end,
  }

  return ProfileForm { form = form, name = name, port = port, tls = tls, role = role, agreed = agreed }
end

--- Draw the form with Save and Reset actions.
function draw_profile_form(ui: cui.Context, pf: ProfileForm): string?
  local saved: string? = nil
  if pf.form:show { ui = ui, id = "profile", submit = "Save" } then
    saved = pf.name:text() .. ":" .. pf.port:get() .. " (" .. pf.role:get() .. ")"
  end
  layout.row { ui = ui, gap = 8.0, body = function ()
    if controls.button(ui, "Reset") then pf.form:reset() end
  end }
  return saved
end
```

A custom row's `build` callback may trigger submission through `form:submit()`. A custom row's `reset` hook must not call `form:reset()`, `form:is_valid()`, `form:submit()`, or add fields—doing so raises `cui.Error`.

## Wire a searchable command palette

Register commands on a `commands.Palette` with their action closures, then call `Palette:show` once per frame with the opening shortcut. Give distinct palettes distinct `id` strings:

```titan module
local commands = import "cui.commands"
local cui = import "cui"
local icons = import "cui.icons"

record ViewState
  mode: string
  const palette: commands.Palette
end

--- Create a command palette that updates view state directly.
function make_view_state(): ViewState
  const pal = commands.Palette()
  const state = ViewState { mode = "overview", palette = pal }
  pal:add {
    title = "Switch to overview",
    icon = icons.LAYOUT_DASHBOARD,
    group = "Navigation",
    shortcut = "G O",
    run = function () state.mode = "overview" end,
  }
  pal:add {
    title = "Switch to logs",
    icon = icons.TERMINAL,
    group = "Navigation",
    shortcut = "G L",
    run = function () state.mode = "logs" end,
  }
  return state
end

--- Open the palette on Ctrl/Cmd+K and execute any chosen action.
function draw_palette(ui: cui.Context, state: ViewState): boolean
  return state.palette:show(ui, "main-palette", cui.MOD_PRIMARY, cui.KEY_K)
end
```

`Palette:show` closes the palette before invoking `run`, so an action may safely call `palette:clear()`, `palette:add(...)`, or `palette:open()` for the next frame; calling `palette:show` recursively from inside `run` raises `cui.Error`. See [`cui.forms` reference](../reference/cui-forms.md) and [`cui.commands` reference](../reference/cui-commands.md).
