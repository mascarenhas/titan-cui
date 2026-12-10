# Build a sortable table, data grid, and list

Use `views.Table<|T|>` for typed rows with clickable column sorting and selection, and `views.List<|T|>` for custom row layouts whose widget state stays attached to each item. Both live in [`cui.views`](../reference/cui-views.md).

## Show a sortable table

Define `views.Column<|T|>` descriptors with `text` or `cell`, plus an ascending `less` comparator on any column you want sortable. Call `Table:set_rows` only when your underlying data changes—never unconditionally every frame—so sorting runs once per update rather than on every redraw:

```titan module
local cui = import "cui"
local controls = import "cui.controls"
local views = import "cui.views"

record Service
  const name: string
  const rps: integer
  const p95_ms: integer
end

local const COL_NAME = views.Column<|Service|> {
  title = "Service",
  text = function (s: Service): string return s.name end,
  less = function (a: Service, b: Service): boolean return a.name < b.name end,
}

local const COL_RPS = views.Column<|Service|> {
  title = "Req/s",
  align = cui.TEXT_RIGHT,
  descending_first = true,
  text = function (s: Service): string return "" .. s.rps end,
  less = function (a: Service, b: Service): boolean return a.rps < b.rps end,
}

local const COL_P95 = views.Column<|Service|> {
  title = "p95 (ms)",
  align = cui.TEXT_RIGHT,
  descending_first = true,
  cell = function (ui: cui.Context, s: Service)
    const tone = s.p95_ms > 200 and cui.TONE_DANGER or cui.TONE_SUCCESS
    controls.badge { ui = ui, text = s.p95_ms .. " ms", tone = tone, size = cui.SIZE_SM }
  end,
  less = function (a: Service, b: Service): boolean return a.p95_ms < b.p95_ms end,
}

local const COLUMNS: {views.Column<|Service|>} = { COL_NAME, COL_RPS, COL_P95 }

--- Configure a table sorted by throughput descending.
function make_services_table(initial: const? {Service}): views.Table<|Service|>
  const tbl = views.Table<|Service|>()
  tbl:sort_by(COL_RPS, true)
  tbl:set_rows(initial)
  return tbl
end

--- Render the table and return any clicked service.
function draw_services(ui: cui.Context, tbl: views.Table<|Service|>): Service?
  return tbl:show { ui = ui, id = "services", columns = COLUMNS, striped = true, selectable = true }
end
```

Clicking a sortable column header updates the table order automatically after `Table:show` returns. Inspect the active sort with `const col?, desc = tbl:sorted_by()`, or pass `tbl:sort_by(nil, false)` to restore the exact order last passed to `set_rows`.

## Switch to a virtualized grid for large datasets

When a table holds hundreds or thousands of rows, call `Table:grid` instead of `Table:show` on the same `views.Table<|T|>` and `views.Column<|T|>` descriptors. Only the rows currently scrolled into view run their `text`/`cell` callbacks, while selection, keyboard cursor, and Shift-click anchor follow each row value across sorts and `set_rows`:

```titan module
local cui = import "cui"
local views = import "cui.views"

record MetricRow
  const id: string
  const value: float
end

--- Render a large table as a virtualized grid with multi-selection and checkboxes.
function draw_grid(ui: cui.Context, tbl: views.Table<|MetricRow|>, cols: const? {views.Column<|MetricRow|>}): {MetricRow}
  const _ = tbl:grid {
    ui = ui,
    id = "metrics-grid",
    columns = cols,
    height = cui.FILL,
    row_height = 36.0,
    striped = true,
    selectable = true,
    checkboxes = true,
  }
  return tbl:selection()
end
```

## Build a stable-identity or reorderable list

Use `views.List<|T|>` when each row contains interactive controls (buttons, switches, or text fields) that must keep focus when earlier items are inserted or deleted, or when users drag rows to reorder them. Pass `reorderable = true` to enable drag handles; mutate the list after `List:show` returns (note-then-apply), while `List:select` is safe inside a row builder:

```titan module
local cui = import "cui"
local controls = import "cui.controls"
local inputs = import "cui.inputs"
local layout = import "cui.layout"
local views = import "cui.views"

record Step
  const name: cui.TextBuffer
end

--- Draw a reorderable list whose rows hold live TextBuffers and a delete button.
function draw_steps(ui: cui.Context, steps: views.List<|Step|>): boolean
  local doomed: Step? = nil
  const reordered = steps:show {
    ui = ui,
    id = "pipeline-steps",
    reorderable = true,
    row = function (u: cui.Context, step: Step)
      layout.row { ui = u, gap = 8.0, width = cui.FILL, body = function ()
        const _ = inputs.input { ui = u, id = "name", buffer = step.name, width = cui.FILL }
        if controls.button(u, "Select") then steps:select(step) end
        if controls.button(u, "Remove") then doomed = step end
      end }
    end,
  }
  if doomed ~= nil then steps:remove(doomed) end
  return reordered
end
```

Each row in `steps` is scoped under its item's private id, so the plain `"name"` id inside `inputs.input` stays unique per `Step` and keeps focus if an earlier step is removed. In `reorderable` mode, up to 256 rows can be dragged (rows past 256 render as plain rows) and external edits between frames cancel an in-progress drag rather than dropping onto a shifted row. See [`cui.views` reference](../reference/cui-views.md) for every method and limit.
