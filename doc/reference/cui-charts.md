# `cui.charts`

Line, bar, donut, radar, scatter, heatmap and the other charts.

Charts take arrays of records (`cui.Series`, `cui.VizItem`, ...) copied into the frame for the frame they are drawn in.

```titan signature
local charts = import "cui.charts"
```

This page is generated from CUI 1.5.0 (`gen/cui-api.json`, `gen/cui-abi.json`) by `tools/gen_cui_bindings.lua`. Every option is an optional named parameter; out-parameters come back as extra results after the C return value. Indexes are 1-based (0 = none) unless a parameter says otherwise.

Each function lists its *wrapper result allocations*: the Titan heap objects the binding creates for its results (returned arrays, strings and result records) and, for the functions without a `ui`, its temporary owned C arrays. They do not include CUI's own frame-arena and widget-state memory, the native storage of open scopes and callbacks, or what your callbacks allocate.

## Records

### `Candle`

Candlestick chart: open, high, low and close per period with volume under it, for prices. The wheel zooms around the pointer, dragging (or Shift+wheel) pans, a crosshair shows each candle's values, and the price axis fits the candles in view. Zoomed out past a few points per candle, candles merge per pixel column, so a long history stays fast. When the view shows the newest candle it follows new ones as they are appended. With the chart focused, Left and Right move the crosshair (Shift: ten at a time), Home and End jump to the ends, + and - zoom and 0 fits everything.

```titan signature
record Candle
  open: float?
  high: float?
  low: float?
  close: float?
  volume: float?
end
```

C: `cui_candle` (`include/cui/cui.h`)

### `GaugeBand`

Radial gauge: one value as a large number on an arc, for dashboards (load, speed, temperature, a score against a goal). Three styles: cui.GAUGE_SEGMENTS a ring of short segments, lit in each band's tone up to the value,

```titan signature
record GaugeBand
  to: float?
  tone: cui.Tone?
  name: string?
end
```

C: `cui_gauge_band` (`include/cui/cui.h`)

### `SankeyLink`

Sankey: flows between nodes; columns follow the links from the sources. Slim nodes in the colors you give them, flows shaded from source to target color, and hovering a node or a flow lights its whole path upstream and downstream.

```titan signature
record SankeyLink
  from: integer
  to: integer
  value: float?
end
```

C: `cui_sankey_link` (`include/cui/cui.h`)

### `ScatterSeries`

Scatter (or bubble) chart: points per series, optional sizes.

```titan signature
record ScatterSeries
  name: string?
  points: {cui.Vec2}?
  sizes: {float}?
  color: cui.Color?
end
```

C: `cui_scatter_series` (`include/cui/cui.h`)

### `Series`

Charts

```titan signature
record Series
  name: string?
  values: {float}?
  color: cui.Color?
end
```

C: `cui_series` (`include/cui/cui.h`)

## Functions

### `activity_rings`

Activity rings: concentric progress rings; values past 1 keep winding.

```titan signature
function activity_rings(ui: cui.Context, id: string, rings: {cui.VizItem}, size: float?, thickness: float?,
                        center: string?, caption: string?, legend: boolean): integer
```

- `size`: Size in points; 0 uses the component's own.
- `thickness`: width of each ring in points; 0 uses a tenth of `size`, at least 8
- `center`: large text in the middle of the rings, e.g. a total
- `caption`: small muted text under `center`; shown only with `center`
- `legend`: names and shares beside the rings

Returns: the clicked ring (1-based), or `0`.

C: `cui_activity_rings_ex` (`cui.h`). Wrapper result allocations: none.

### `bar_chart`

CUI component.

```titan signature
function bar_chart(ui: cui.Context, id: string, series: {Series}, width: cui.Size?, height: float?, labels: {string}?,
                   area: boolean, no_grid: boolean, no_legend: boolean, stacked: boolean, smooth: boolean,
                   format: string?, min: float?, max: float?, annotations: {cui.ChartAnnotation}?, dither: boolean,
                   x_min: float?, x_max: float?)
```

- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `height`: default 220
- `labels`: x axis labels
- `area`: fill under lines
- `no_grid`: Hides the grid lines.
- `no_legend`: Hides the legend.
- `stacked`: bars stack in one column; lines stack on the series before them
- `smooth`: curved lines
- `format`: value format for axis and tooltip, default "%.0f"
- `min`: fixed y range when min != max
- `max`: fixed y range when min != max
- `annotations`: lines and points drawn over the chart (line and bar charts)
- `dither`: line chart: every series filled with dots that thin out from its line to the bottom of its band (implies `area`); with `stacked`, bands never mix colors
- `x_min`: line and bar charts: what the first and last point stand for, in annotation x units; equal: annotation x is the point's index
- `x_max`: line and bar charts: what the first and last point stand for, in annotation x units; equal: annotation x is the point's index

C: `cui_bar_chart_ex` (`cui.h`). Wrapper result allocations: none.

### `bar_list`

Bar list: ranked horizontal bars.

```titan signature
function bar_list(ui: cui.Context, id: string, items: {cui.VizItem}, width: cui.Size?, format: string?,
                  max_rows: integer?, keep_order: boolean, color: cui.Color?): integer
```

- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `format`: A printf format for the values, such as `"%.0f ms"`.
- `max_rows`: shows only this many rows from the top; 0 shows all
- `keep_order`: keeps the items in the order given instead of sorting them largest first
- `color`: A theme color such as `cui.COLOR_ACCENT`, or `cui.rgb(0x7747ff)`; unset uses the theme's.

Returns: the clicked item (1-based, in `items` order), or `0`.

C: `cui_bar_list_ex` (`cui.h`). Wrapper result allocations: none.

### `calendar_heatmap`

Calendar heatmap: one cell per day from start, weeks as columns, in five levels, with month and weekday labels and a Less / More legend.

```titan signature
function calendar_heatmap(ui: cui.Context, id: string, start: cui.Date, values: {float}, cell: float?,
                          color: cui.Color?, format: string?, unit: string?): integer
```

- `cell`: size of a day's square in points, default 11
- `color`: the top step, default the accent
- `format`: A printf format for the values, such as `"%.0f ms"`.
- `unit`: A unit shown after the value.

Returns: the clicked day (1-based index into `values`), or `0`.

C: `cui_calendar_heatmap_ex` (`cui.h`). Wrapper result allocations: none.

### `candlestick`

Returns the candle under the crosshair (pointer or keys), or 0.

```titan signature
function candlestick(ui: cui.Context, id: string, candles: {Candle}, width: cui.Size?, height: float?,
                     labels: {string}?, format: string?, overlays: {Series}?, no_volume: boolean, ohlc: boolean,
                     up: cui.Color?, down: cui.Color?): integer
```

- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `height`: default 320
- `labels`: one per candle (dates or times): the time axis and the tooltip
- `format`: prices, default "%.2f"
- `overlays`: series drawn as lines over the candles; at most 4
- `no_volume`: volume bars show when any candle has volume
- `ohlc`: OHLC bars instead of candle bodies
- `up`: default the success and danger colors
- `down`: default the success and danger colors

Returns: the candle under the crosshair, pointer or keys (1-based), or `0`.

C: `cui_candlestick_ex` (`cui.h`). Wrapper result allocations: none.

### `donut_chart`

CUI component.

```titan signature
function donut_chart(ui: cui.Context, id: string, values: {float}, labels: {string}, width: cui.Size?, height: float?,
                     area: boolean, no_grid: boolean, no_legend: boolean, stacked: boolean, smooth: boolean,
                     format: string?, min: float?, max: float?, annotations: {cui.ChartAnnotation}?, dither: boolean,
                     x_min: float?, x_max: float?)
```

- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `height`: default 220
- `area`: fill under lines
- `no_grid`: Hides the grid lines.
- `no_legend`: Hides the legend.
- `stacked`: bars stack in one column; lines stack on the series before them
- `smooth`: curved lines
- `format`: value format for axis and tooltip, default "%.0f"
- `min`: fixed y range when min != max
- `max`: fixed y range when min != max
- `annotations`: lines and points drawn over the chart (line and bar charts)
- `dither`: line chart: every series filled with dots that thin out from its line to the bottom of its band (implies `area`); with `stacked`, bands never mix colors
- `x_min`: line and bar charts: what the first and last point stand for, in annotation x units; equal: annotation x is the point's index
- `x_max`: line and bar charts: what the first and last point stand for, in annotation x units; equal: annotation x is the point's index

C: `cui_donut_chart_ex` (`cui.h`). Wrapper result allocations: none.

### `funnel`

Funnel: stages narrowing by value, with the conversion between them.

```titan signature
function funnel(ui: cui.Context, id: string, stages: {cui.VizItem}, width: cui.Size?, height: float?, format: string?,
                color: cui.Color?): integer
```

- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `height`: Height in points; 0 uses the component's own.
- `format`: A printf format for the values, such as `"%.0f ms"`.
- `color`: A theme color such as `cui.COLOR_ACCENT`, or `cui.rgb(0x7747ff)`; unset uses the theme's.

Returns: the clicked stage (1-based), or `0`.

C: `cui_funnel_ex` (`cui.h`). Wrapper result allocations: none.

### `heatmap`

Heatmap: a rows x cols matrix (values[row * cols + col]) in five steps from the empty surface to the accent, with the range and a Less / More key below.

```titan signature
function heatmap(ui: cui.Context, id: string, values: {float}, rows: integer, cols: integer, row_labels: {string}?,
                 col_labels: {string}?, cell: float?, min: float?, max: float?, color: cui.Color?, format: string?,
                 width: cui.Size?): integer
```

- `row_labels`: one label per row, left of the grid; `nil` for none
- `col_labels`: one label per column, under the grid; labels that would overlap are skipped
- `cell`: cell size, default fits the width
- `min`: value range, default the data's
- `max`: value range, default the data's
- `color`: the top step, default the accent; the steps mix toward it from the empty surface
- `format`: A printf format for the values, such as `"%.0f ms"`.
- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.

Returns: the clicked cell (1-based, row by row: `(row - 1) * cols + col`), or `0`.

C: `cui_heatmap_ex` (`cui.h`). Wrapper result allocations: none.

### `line_chart`

CUI component.

```titan signature
function line_chart(ui: cui.Context, id: string, series: {Series}, width: cui.Size?, height: float?,
                    labels: {string}?, area: boolean, no_grid: boolean, no_legend: boolean, stacked: boolean,
                    smooth: boolean, format: string?, min: float?, max: float?, annotations: {cui.ChartAnnotation}?,
                    dither: boolean, x_min: float?, x_max: float?)
```

- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `height`: default 220
- `labels`: x axis labels
- `area`: fill under lines
- `no_grid`: Hides the grid lines.
- `no_legend`: Hides the legend.
- `stacked`: bars stack in one column; lines stack on the series before them
- `smooth`: curved lines
- `format`: value format for axis and tooltip, default "%.0f"
- `min`: fixed y range when min != max
- `max`: fixed y range when min != max
- `annotations`: lines and points drawn over the chart (line and bar charts)
- `dither`: line chart: every series filled with dots that thin out from its line to the bottom of its band (implies `area`); with `stacked`, bands never mix colors
- `x_min`: line and bar charts: what the first and last point stand for, in annotation x units; equal: annotation x is the point's index
- `x_max`: line and bar charts: what the first and last point stand for, in annotation x units; equal: annotation x is the point's index

C: `cui_line_chart_ex` (`cui.h`). Wrapper result allocations: none.

### `radar_chart`

Radar chart: series over shared axes (series[i].values[axis]), light fills with crisp outlines on hairline rings.

```titan signature
function radar_chart(ui: cui.Context, id: string, series: {Series}, axes: {string}, size: float?, max: float?,
                     format: string?, no_legend: boolean): integer
```

- `size`: Size in points; 0 uses the component's own.
- `max`: value at the outer ring; 0 picks a round number above the largest value
- `format`: A printf format for the values, such as `"%.0f ms"`.
- `no_legend`: Hides the legend.

Returns: the clicked axis (1-based), or `0`.

C: `cui_radar_chart_ex` (`cui.h`). Wrapper result allocations: none.

### `radial_gauge`

CUI component.

```titan signature
function radial_gauge(ui: cui.Context, id: string, value: float, min: float, max: float, label: string?,
                      format: string?, unit: string?, size: float?, sweep: float?, bands: {GaugeBand}?,
                      ticks: integer?, target: float?, show_target: boolean, no_needle: boolean,
                      style: cui.GaugeStyle?, detail: string?, color: cui.Color?)
```

- `label`: under the value
- `format`: the value, the ends and the target, default whole numbers with large ones shortened (1.8k)
- `unit`: after the value, smaller and muted
- `size`: width, default 200; the height follows the sweep
- `sweep`: degrees of arc, default 270 (90 to 300); the ring is always a full turn
- `bands`: colored stretches of the arc, each from the one before up to its `to`; at most 16
- `ticks`: -1 hides the min and max labels at the ends of the arc
- `target`: a marker on the arc, when show_target is set
- `show_target`: draws the marker at `target`, labelled with its value (arc style)
- `no_needle`: kept for older code; no style has a needle
- `style`: cui.GAUGE_AUTO picks segments with `bands`, else the arc
- `detail`: a muted line under the gauge, e.g. "190 of 500 GB"; `nil` for none
- `color`: the value's color; unset: the band the value is in, else the accent (the ring: the first series color)

C: `cui_radial_gauge_ex` (`cui.h`). Wrapper result allocations: none.

### `sankey`

Sankey diagram. Returns the clicked node (1-based), `#nodes` plus the 1-based link for a clicked link, or `0` when neither was clicked.

```titan signature
function sankey(ui: cui.Context, id: string, nodes: {string}, links: {SankeyLink}, width: cui.Size?, height: float?,
                format: string?, node_width: float?, node_colors: {cui.Color}?): integer
```

- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `height`: Height in points; 0 uses the component's own.
- `format`: A printf format for the values, such as `"%.0f ms"`.
- `node_width`: width of the node bars in points, default 6
- `node_colors`: Optional, one color per node. Omit the array for defaults, or pass `cui.TRANSPARENT` for an individual node to use its default color.

Returns: the clicked node (1-based), `#nodes` plus the 1-based link for a clicked link, or `0`.

C: `cui_sankey_ex` (`cui.h`). Wrapper result allocations: none.

### `scatter_chart`

CUI component.

```titan signature
function scatter_chart(ui: cui.Context, id: string, series: {ScatterSeries}, width: cui.Size?, height: float?,
                       x_label: string?, y_label: string?, x_format: string?, y_format: string?,
                       no_legend: boolean): integer
```

- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `height`: Height in points; 0 uses the component's own.
- `x_label`: title under the x axis; also names the x value in the tooltip
- `y_label`: title above the y axis; also names the y value in the tooltip
- `x_format`: printf format for the x axis labels and the tooltip
- `y_format`: printf format for the y axis labels and the tooltip
- `no_legend`: Hides the legend.

Returns: the clicked point (1-based, counting through the series in order), or `0`.

C: `cui_scatter_chart_ex` (`cui.h`). Wrapper result allocations: none.

### `sparkline`

CUI component.

```titan signature
function sparkline(ui: cui.Context, values: {float}, width: cui.Size, height: float, color: cui.Color)
```

C: `cui_sparkline` (`cui.h`). Wrapper result allocations: none.

### `split_bar`

Split bar: one bar split into parts, with a legend of values and shares.

```titan signature
function split_bar(ui: cui.Context, id: string, items: {cui.VizItem}, width: cui.Size?, height: float?,
                   format: string?, no_legend: boolean): integer
```

- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `height`: Height in points; 0 uses the component's own.
- `format`: A printf format for the values, such as `"%.0f ms"`.
- `no_legend`: Hides the legend.

Returns: the clicked item (1-based), or `0`.

C: `cui_split_bar_ex` (`cui.h`). Wrapper result allocations: none.

### `treemap`

CUI component.

```titan signature
function treemap(ui: cui.Context, id: string, items: {cui.VizItem}, width: cui.Size?, height: float?, format: string?,
                 selected: integer?): (integer, integer)
```

- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `height`: default 300
- `format`: the values, e.g. "%.0f KB"
- `selected`: the selected item or 0, kept by you; a click selects, a second click clears. Omitted: no selection; 1-based

Returns: the clicked item (1-based), or `0`; the updated `selected` (1-based, `0` for none); `0` when `selected` is omitted.

C: `cui_treemap_ex` (`cui.h`). Wrapper result allocations: none.

### `waffle`

Waffle: a 10 x 10 grid of squares split by share, with a legend.

```titan signature
function waffle(ui: cui.Context, id: string, items: {cui.VizItem}, cell: float?, columns: integer?, rows: integer?,
                format: string?): integer
```

- `cell`: size of a square in points, default 18
- `columns`: squares per row, at most 60; default 10
- `rows`: rows of squares, at most 60; default 10
- `format`: A printf format for the values, such as `"%.0f ms"`.

Returns: the clicked item (1-based), or `0`.

C: `cui_waffle_ex` (`cui.h`). Wrapper result allocations: none.
