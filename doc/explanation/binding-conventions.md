# Binding conventions

The `cui.*` modules follow one set of rules, so a CUI C call maps to Titan predictably. The hand-written modules and the generated ones share them.

## Names

- Functions drop the `cui_` prefix: `cui_icon_button` → `controls.icon_button`.
- Enum constants drop `CUI_` and live in the module of their header: `CUI_BUTTON_PRIMARY` → `cui.BUTTON_PRIMARY`, `CUI_BACKDROP_BLUR` → `app.BACKDROP_BLUR`. Each enum also gets a transparent type alias (`cui.ButtonVariant`) used in signatures.
- Color macros become packed colors: `CUI_COLOR_ACCENT` → `cui.COLOR_ACCENT`. Icons: `CUI_ICON_PLUS` → `icons.PLUS`.

## Parameters

Order: `ui`, the call's required C parameters, (closure forms) `body`, the out-parameters, then every option field in struct order. Required parameters are non-optional, options are optional, so both call styles work:

```titan
controls.button(ui, "Cancel")
controls.button { ui = ui, label = "Save", variant = cui.BUTTON_PRIMARY, icon = icons.CHECK, tooltip = "Save" }
```

Titan named calls cannot mix positional and named arguments. Option booleans default to `false`; other options default to `nil`, which means CUI's own default.

When an option field repeats a required parameter, the required one wins and the option is not exposed (`icon_button(ui, icon, ...)` has no second `icon`). Option names that are Titan keywords get a trailing `_`.

## Out-parameters: values and cells

A C `bool *`, `int *`, `float *` or `double *` becomes two optional parameters: a value (`value`) and a cell (`value_cell: cui.Bool`, `cui.Int`, `cui.Float`, `cui.Double`). Pass one of them; passing both raises. The function returns the C result first, then the new value of each out-parameter:

```titan
local changed, done = controls.checkbox(ui, task.title, task.done)    -- value form
if changed then task.done = done end
local _, on = controls.switch { ui = ui, label = "Sync", value_cell = settings.sync }   -- cell form
```

Use plain values for record fields. Use cells when several widgets share a value or when CUI keeps the pointer after the call; `layout.split` keeps its ratio pointer until the second pane, so its value form stores the ratio in CUI's per-frame memory and its cell form keeps the cell alive for the frame.

Indexes into item lists are 1-based; `0` means nothing selected.

## Scoped containers

Every CUI scope has three spellings:

```titan
-- pair (no allocation); conditional scopes end only when begin returned true
if overlay.begin_dialog { ui = ui, title = "Delete?", open_cell = s.confirm } then
  defer overlay.end_dialog(ui)
  ...
end
layout.begin_row { ui = ui, gap = 8.0 }
defer layout.end_row(ui)
-- closure
layout.column { ui = ui, pad = 24.0, body = function () ... end }
```

The closure form returns what `begin_` returns and skips the body when a conditional scope is closed. Prefer the pair with `defer` in hot loops (a closure allocates) and whenever you need `break`, `continue` or an outer `return`.

## Strings and arrays

Strings and item arrays passed to CUI are copied into CUI's per-frame memory, because some components read them after the call returns (a text field keeps its placeholder until it paints). The copy is a pointer bump and needs no garbage collection.

Arrays checked before reaching C: optional `icons` arrays must have one entry per item (`""` means no icon), point lists have an even length, and printf-style options such as `slider`'s `format` accept exactly one floating-point conversion.

## Errors

Misuse raises a `cui.Error` whose `operation` names the call (`"controls.slider"`, `"context.closed"`, `"callback.reentry"`) before anything reaches C. Catch it with `catch` and test `error is cui.Error`.
