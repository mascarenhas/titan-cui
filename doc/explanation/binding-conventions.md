# Binding conventions

The `cui.*` modules follow one set of rules, so a CUI C call maps to Titan predictably. The hand-written modules and the generated ones share them.

## Names

- Functions drop the `cui_` prefix: `cui_icon_button` → `controls.icon_button`.
- Enum constants drop `CUI_` and live in the module of their header: `CUI_BUTTON_PRIMARY` → `cui.BUTTON_PRIMARY`, `CUI_BACKDROP_BLUR` → `app.BACKDROP_BLUR`. Each enum also gets a transparent type alias (`cui.ButtonVariant`) used in signatures.
- Color macros become packed colors: `CUI_COLOR_ACCENT` → `cui.COLOR_ACCENT`. Icons: `CUI_ICON_PLUS` → `icons.PLUS`.

## Parameters

Order is generally: `ui`, the call's required C parameters, (closure forms) `body`, the out-parameters, then option fields in struct order (existing pinned signatures can override order). Required parameters are non-optional, options are optional, so both call styles work:

```titan fragment
controls.button(ui, "Cancel")
controls.button { ui = ui, label = "Save", variant = cui.BUTTON_PRIMARY, icon = icons.CHECK, tooltip = "Save" }
```

Titan named calls cannot mix positional and named arguments. Option booleans default to `false`; other options default to `nil`, which means CUI's own default.

When an option field repeats a required parameter, the required one wins and the option is not exposed (`icon_button(ui, icon, ...)` has no second `icon`). Option names that are Titan keywords get a trailing `_`.

## Out-parameters: values and cells

Many mutable scalar pointers (`bool *`, `int *`, `float *`, or `double *`) become two optional parameters: a value (`value`) and a cell (`value_cell: cui.Bool`, `cui.Int`, `cui.Float`, `cui.Double`). Pass one of them; passing both raises. The function returns the C result first, then the new value of each out-parameter:

```titan fragment
local done = false
local changed, now_done = controls.checkbox(ui, "Write docs", done)   -- value form
if changed then done = now_done end
const sync = cui.Bool(true)
local _, on = controls.switch { ui = ui, label = "Sync", value_cell = sync }   -- cell form
if on and done then controls.label(ui, "Synced") end
```

Use plain values for record fields. Use cells when several widgets share a value or when CUI keeps the pointer after the call; `layout.split` keeps its ratio pointer until the second pane, so its value form stores the ratio in CUI's per-frame memory and its cell form keeps the cell alive for the frame.

When converted from a C list index, the Titan index is 1-based; `0` means none only where the individual API documents it (touch slots use `ui:touch_down(1)` for slot 1 and `0` for the first active touch; tree nodes passed to callbacks and node numbers returned by helpers are 1-based). Read the specific API's reference page for its return encoding and whether a boolean controls scope admission.

## Scoped containers

Every CUI scope has three spellings:

```titan fragment
-- pair (avoids the caller's closure; scope may grow internal storage); conditional scopes end only when begin returned true
const confirm = cui.Bool(true)
if overlay.begin_dialog { ui = ui, title = "Delete?", open_cell = confirm } then
  defer overlay.end_dialog(ui)
  controls.label(ui, "This cannot be undone.")
end
layout.begin_row { ui = ui, gap = 8.0 }
defer layout.end_row(ui)
-- closure
layout.column { ui = ui, pad = 24.0, body = function () controls.label(ui, "Inside") end }
```

The closure's returns are scope-specific (and may include values produced at `end_*`), and it skips the body when a conditional scope is closed. Prefer the pair with `defer` in hot loops (the pair avoids allocating the caller's closure, though the scope may grow internal storage) and whenever you need `break` or an outer `return`.

## Strings and arrays

Generated NUL-terminated string parameters marshaled through `cstr` reject embedded NUL; counted byte strings can preserve it. Frame-scoped arguments (strings and item arrays that need to outlive a call, such as a text field's placeholder) use CUI's per-frame arena, which is a pointer bump needing no garbage collection; native descriptor strings can have longer lifetimes.

Arrays checked before reaching C: optional `icons` arrays must have one entry per item (`""` means no icon), point lists have an even length, and printf-style options such as `slider`'s `format` accept exactly one floating-point conversion.

## Errors

Many shape and lifecycle errors are detected before the corresponding C operation, raising a `cui.Error` whose `operation` names the call (`"controls.slider"`, `"context.closed"`, `"callback.reentry"`). Borrow violations and callback failures can be raised after the C operation finishes. Catch `cui.Error` with `catch`, test `error is cui.Error`, and inspect `operation` for wrapper errors.
