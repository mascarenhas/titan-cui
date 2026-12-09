# Use the generated components

Eleven `cui.*` modules (`cui.controls`, `cui.inputs`, `cui.navigation`, `cui.overlay`, `cui.data`, `cui.charts`, `cui.planning`, `cui.devtools`, `cui.ai`, `cui.instruments`, `cui.social`) are generated from CUI's API catalog and C declarations. They all share the [binding conventions](../explanation/binding-conventions.md); this guide shows how to call them for each argument, state, scope, and error shape.

## Pass options

Call a component with positional arguments when you need only its required parameters, or with a named-argument brace call when you pass options. Titan does not mix positional and named arguments in one call:

```titan fragment
if controls.button(ui, "Cancel") then
  controls.muted(ui, "Cancelled")
end
if controls.button { ui = ui, label = "Save", variant = cui.BUTTON_PRIMARY, icon = icons.CHECK, tooltip = "Save changes" } then
  controls.muted(ui, "Saved")
end
```

Omitted optional parameters (`T?`) default to `nil` (CUI's own default), and omitted `boolean` options default to `false`. Option names that collide with Titan keywords carry a trailing underscore (`_`).

## Read results

Components report changes and interaction in three shapes:

- **Boolean and out-parameter values**: the C return value comes first, followed by the updated value of each out-parameter. Store the returned value back into your state.
- **Single integer index**: when converted from a C list index, the Titan index is 1-based; `0` means none only where the individual API documents it (some APIs, such as `charts.sankey` or `controls.swipe_item`, use combined or raw action encodings—check the reference page).
- **Result records**: components with several outputs return a typed record such as `instruments.DotChartResult` or `instruments.EventTrackResult`. Pass an existing record as `into` to reuse it across frames without allocating a new one.

```titan fragment
local enabled = true
const toggled, next_enabled = controls.checkbox(ui, "Enable alerts", enabled)
if toggled then enabled = next_enabled end

const series: {instruments.DotSeries} = {
  instruments.DotSeries { values = { 20.0, 65.0, 90.0, 45.0 }, accent = true },
}
const reuse = instruments.DotChartResult { hovered = 0, x = 0.0, value = 0.0, clicked = false }
const r = instruments.dot_chart { ui = ui, id = "levels", series = series, count = 4, height = 180.0,
                                  x_min = 0.0, x_max = 3.0, min = 0.0, max = 100.0, unit = "MG", into = reuse }
if r.clicked then
  controls.text(ui, string.format("Clicked at %.1f (%.0f)", r.x, r.value))
end
```

## Pass records and arrays

Structured inputs use generated records (`charts.Series`, `charts.SankeyLink`, `cui.ChartAnnotation`, `data.TableColumn`). Construct them with named fields; omitted optional fields use CUI's defaults, while converted index fields in input records are 1-based (`0` means none only where the individual API documents it):

```titan fragment
const nodes: {string} = { "Direct", "Search", "Checkout", "Paid" }
const links: {charts.SankeyLink} = {
  charts.SankeyLink { from = 1, to = 3, value = 42.0 },
  charts.SankeyLink { from = 2, to = 3, value = 28.0 },
  charts.SankeyLink { from = 3, to = 4, value = 55.0 },
}
const picked = charts.sankey { ui = ui, id = "funnel", nodes = nodes, links = links, width = cui.FILL, height = 220.0 }
if picked > 0 then
  controls.muted(ui, "Selected index " .. picked)
end
```

Strings and item arrays are copied into CUI's per-frame memory, so temporary strings and fresh arrays are safe. Parallel arrays (for example `node_colors` alongside `nodes`, or `icons` alongside `items`) must match the primary array's length, or the call raises a `cui.Error` before reaching C.

## Read and write in/out arrays and output buffers

Some components edit a Titan array in place and need an explicit `capacity` so CUI never writes past your limit. `instruments.event_track` reads `times`, writes dragged, added, or removed timestamps back into `times`, and never grows it past `capacity`:

```titan fragment
const times: {float} = { 8.0, 13.5 }
local selected = 1
const ev, next_selected = instruments.event_track { ui = ui, id = "cups", times = times, capacity = 16,
                                                    min = 6.0, max = 24.0, step = 0.25, units = cui.AXIS_HOURS,
                                                    selected = selected }
selected = next_selected
if ev.changed then
  controls.muted(ui, "Events: " .. #times .. ", selected: " .. selected)
end
```

Passing `#times > capacity` or a negative `capacity` raises before CUI runs.

Output-buffer helpers take a capacity and return the total number of items found plus an array of at most `cap` items written. For `diff_compute`, total `-1` means allocation failed (with an empty hunk array); handle it separately from zero differences. Helpers that take no `Context` omit `ui`:

```titan fragment
const total, hunks, stats = data.diff_compute("a\nb\n", "a\nc\nd\n", 0, 16)
if total > 0 and #hunks > 0 then
  const _ = stats.added + hunks[1].old_start
end
```

Line and column numbers inside results such as `DiffHunk` (`old_start`, `new_start`) are coordinates, not 1-based list indexes, so they keep CUI's 0-based meaning.

## Keep state between frames

Two kinds of state live across frames:

- **State records** own C storage that CUI reads and updates across frames (`data.LogBuffer`, `data.TerminalBuffer`, `cui.NodeView`). Allocate one when you create your screen state and pass it each frame. Members CUI manages are read-only methods; writable members have `set_*` methods.
- **State cells** (`cui.Bool`, `cui.Int`, `cui.Float`, `cui.Double`) hold one scalar that several widgets can share or that CUI reads later in the frame. Pass the `*_cell` parameter instead of the plain value; passing both raises.

```titan fragment
const log_buf = data.LogBuffer(128, 8192)
log_buf:append(cui.LOG_INFO, "build started", 0.0)
data.log_view { ui = ui, id = "build-log", buf = log_buf, width = cui.FILL, height = 160.0 }

const open_cell = cui.Bool(false)
const _, is_open = controls.switch { ui = ui, label = "Show details", value_cell = open_cell }
if is_open then
  controls.muted(ui, "Lines: " .. log_buf:count())
end
```

Both state records and cells are garbage-collected: you do not close them.

## Open scopes

Every generated scope comes in a `begin_*` / `end_*` pair and a closure form that takes `body`. Scopes fall into two kinds:

- **Conditional scopes** (`overlay.begin_dialog`, `overlay.begin_popover`, `overlay.begin_menu`, and similar): `begin_*` returns a boolean controlling scope admission. Call `end_*` only when it returned `true` (use `defer` inside the `if`), or use the closure form, which skips `body` and `end_*` when closed.
- **Unconditional scopes** (`instruments.begin_toolbar_group`, `overlay.begin_dialog_footer`, `data.begin_table`, and similar): always pair `begin_*` with `defer end_*`, or use the closure form. Some unconditional scopes still return an interaction boolean; read the individual API's reference page to see whether its return value controls scope admission.

```titan fragment
const confirm = cui.Bool(true)
if overlay.begin_dialog { ui = ui, title = "Delete item?", open_cell = confirm } then
  defer overlay.end_dialog(ui)
  controls.text(ui, "This removes the item permanently.")
end

instruments.begin_toolbar_group(ui)
defer instruments.end_toolbar_group(ui)
const _ = instruments.toolbar_button { ui = ui, icon = icons.PLUS, tooltip = "Add" }
```

Use the `begin_*` / `defer end_*` pair inside hot loops (to avoid allocating a closure per frame) or whenever you need `break` or an outer `return`. An `end_*` that does not match the innermost open `begin_*` raises `scope.mismatch`.

When a scope borrows a Titan array to write back into at `end_*`, do not edit an order array (`{integer}`) while it is borrowed; owning record fields (such as `data.tree_table`'s `nodes`) can be mutated without replacing their records, though CUI may overwrite fields on copy-back. A duplicate borrow is rejected by the next `begin_*`; if elements or length changed, `end_*` skips that array's copy-back and raises the component operation.

## Handle errors

Many shape and lifecycle errors are detected before the corresponding C operation. Borrow violations and callback failures can be raised after it finishes. Catch `cui.Error` with `catch`, test `error is cui.Error`, and inspect `operation` and `message` for wrapper errors:

```titan fragment
local message = "Ready"
do
  const _ = data.LogBuffer(0, 1024)
catch
  if error is cui.Error then
    message = (error as cui.Error):text()
  else
    raise
  end
end
controls.muted(ui, message)
```

Look up the exact parameters, record fields, return values, and allocation notes of every generated component in its reference page under [Part III — Reference](../index.md#part-iii--reference).
