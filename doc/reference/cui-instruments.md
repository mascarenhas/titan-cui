# `cui.instruments`

Instruments and canvas tools: dot-matrix charts, event tracks, readouts and toolbars.

Instrument components and the canvas tool palette (toolbar buttons, presence, selection bars).

```titan signature
local instruments = import "cui.instruments"
```

This page is generated from CUI 1.5.0 (`gen/cui-api.json`, `gen/cui-abi.json`) by `tools/gen_cui_bindings.lua`. Every option is an optional named parameter; out-parameters come back as extra results after the C return value. Indexes are 1-based (0 = none) unless a parameter says otherwise.

Each function lists its *wrapper result allocations*: the Titan heap objects the binding creates for its results (returned arrays, strings and result records) and, for the functions without a `ui`, its temporary owned C arrays. They do not include CUI's own frame-arena and widget-state memory, the native storage of open scopes and callbacks, or what your callbacks allocate.

## Records

### `CanvasToggle`

Canvas controls: a floating rail of zoom controls over the previous component, at its end edge: zoom in, the zoom as a percentage (a click resets it to 100%), zoom out, fit, and toggles of your own (grid, layers). It drives a pan and zoom view, the same struct as the node editor's, so it works with a node editor as it is; zooming keeps the middle of the component in place and eases there. Zoom steps through presets (25% to 400% unless you pass your own). Tab moves through the buttons.

```titan signature
record CanvasToggle
  icon: string?
  label: string?
  on: cui.Bool?
end
```

C: `cui_canvas_toggle` (`include/cui/cui.h`)

### `DotChartResult`

C struct `instruments.DotChartResult`.

```titan signature
record DotChartResult
  hovered: integer
  x: float
  value: float
  clicked: boolean
end
```

C: `cui_dot_chart_result` (`include/cui/cui.h`)

### `DotSeries`

Dot-matrix chart: values drawn as a grid of dots, lit up to each column's value and dim above it. Several series stack, each in its own band, and an `accent` series is drawn in the accent color: the item being edited, or the part that matters. The pointer, or the arrow keys once it is focused, show a readout of the value under it, and a click returns where it landed, so an app can add something there.

```titan signature
record DotSeries
  values: {float}?
  name: string?
  accent: boolean
end
```

C: `cui_dot_series` (`include/cui/cui.h`)

### `EventTrackResult`

C struct `instruments.EventTrackResult`.

```titan signature
record EventTrackResult
  changed: boolean
  added: integer
  removed: integer
  selected: integer
  dragging: boolean
end
```

C: `cui_event_track_result` (`include/cui/cui.h`)

### `LiveUser`

Live cursors: other people's pointers over the previous component (a canvas, a document, a node editor), each an arrow in their color with a name flag and an optional chat bubble. You pass where each pointer is whenever it changes; the cursors glide there, at the same speed at any frame rate. Positions are points from the component's top-left corner, or canvas points under `view` (the node editor's pan and zoom). Cursors only draw: they take no input and no focus.

```titan signature
record LiveUser
  name: string?
  color: cui.Color?
  tone: cui.Tone?
  x: float?
  y: float?
  says: string?
  speaking: boolean
  away: boolean
  avatar: draw.Image?
end
```

C: `cui_live_user` (`include/cui/cui.h`)

### `SelectionAction`

Selection bar: a floating bar that slides up under the previous component (a list, a table, a grid) while something in it is selected: "3 selected" with a clear button, then labeled actions. Esc clears the selection too. Give it the count, or your array of flags in `selected` and it counts and clears them itself.

```titan signature
record SelectionAction
  icon: string?
  label: string?
  tone: cui.Tone?
end
```

C: `cui_selection_action` (`include/cui/cui.h`)

### `TextFormat`

C struct `instruments.TextFormat`.

```titan signature
record TextFormat
  color: cui.Tone
  bold: boolean
  underline: boolean
  link: boolean
  style: integer
  size: float
  align: cui.FormatAlign
  list: cui.FormatList
end
```

C: `cui_text_format` (`include/cui/cui.h`)

### `TextStyle`

One text style of the style menu.

```titan signature
record TextStyle
  name: string?
  size: float?
  preview_size: float?
  font: integer?
end
```

C: `cui_text_style` (`include/cui/cui.h`)

## Functions

### `canvas_controls`

Returns cui.CANVAS_* flags.

```titan signature
function canvas_controls(ui: cui.Context, id: string, view: cui.NodeView, steps: {float}?, content: cui.Rect?,
                         toggles: {CanvasToggle}?, no_fit: boolean, start_side: boolean): integer
```

- `steps`: zoom presets, ascending; omitted: 0.25 0.33 0.5 0.67 0.8 1 1.25 1.5 2 3 4
- `content`: the content's bounds in canvas points, for fit; empty: fit is only reported
- `no_fit`: leaves out the fit button
- `start_side`: the rail sits at the start edge (left, or right in a right-to-left interface)

C: `cui_canvas_controls_ex` (`cui.h`). Wrapper result allocations: none.

### `dot_chart`

CUI component.

```titan signature
function dot_chart(ui: cui.Context, id: string, series: {DotSeries}, count: integer, width: cui.Size?, height: float?,
                   x_min: float?, x_max: float?, x_units: cui.AxisUnits?, x_format: string?, x_step: float?,
                   min: float?, max: float?, format: string?, unit: string?, pitch: float?, no_grid: boolean,
                   no_axis: boolean, no_readout: boolean, annotations: {cui.ChartAnnotation}?,
                   x_label: (function(float): string)?, value_label: (function(float): string)?,
                   into: DotChartResult?): DotChartResult
```

- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `height`: the plot and its labels, default 200
- `x_min`: what the first and last sample stand for; equal: 0 to count - 1
- `x_max`: what the first and last sample stand for; equal: 0 to count - 1
- `x_units`: One of `cui.AXIS_NUMBER` or `cui.AXIS_HOURS`.
- `x_format`: x labels with cui.AXIS_NUMBER, default "%g"
- `x_step`: spacing of the x labels in x units; 0 picks one that fits
- `min`: value range when min != max; otherwise 0 to the largest stacked value
- `max`: value range when min != max; otherwise 0 to the largest stacked value
- `format`: values in the readout, default "%.0f"
- `unit`: after values in the readout, e.g. "MG"
- `pitch`: distance between dot centers in points, default 6
- `no_grid`: hides the dim dots of the empty grid
- `no_axis`: hides the x labels, e.g. when an event track under the chart has them
- `no_readout`: no value label under the pointer
- `annotations`: lines and points drawn over the dots
- `x_label`: writes the x labels and the readout's x in place of x_units and x_format; x_units still picks the spacing
- `value_label`: writes the readout's value in place of `format`; `unit` still follows it
- `into`: record to fill instead of a new one

Returns: what happened this frame (written into `into` when given).

C: `cui_dot_chart_ex` (`cui.h`). Wrapper result allocations: a result record unless `into` is given.

### `dot_display`

Dot-matrix display: text drawn with a 5 by 7 dot font, for clocks, counters and status lines.

```titan signature
function dot_display(ui: cui.Context, text: string, pitch: float?, color: cui.Color?, accent: boolean,
                     no_dim: boolean, marquee: boolean, align: cui.TextAlign?, width: cui.Size?)
```

- `pitch`: distance between dot centers in points, default 4
- `color`: lit dots; unset: the foreground
- `accent`: lit dots in the accent color
- `no_dim`: hides the unlit dots
- `marquee`: scrolls text that is wider than the box instead of shrinking it
- `align`: where the text sits in a wider box, default start
- `width`: default fit to the text

C: `cui_dot_display_ex` (`cui.h`). Wrapper result allocations: none.

### `event_track`

Event track: moments on a time axis, as dots you drag along it.

```titan signature
function event_track(ui: cui.Context, id: string, times: {float}, capacity: integer, min: float, max: float,
                     width: cui.Size?, step: float?, units: cui.AxisUnits?, format: string?, label_step: float?,
                     selected: integer?, no_add: boolean, no_remove: boolean, no_axis: boolean,
                     label: (function(float): string)?, into: EventTrackResult?): (EventTrackResult, integer)
```

- `times`: edited in place, at most `capacity` entries
- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `step`: events snap to multiples of this from `min`; 0 does not snap
- `units`: One of `cui.AXIS_NUMBER` or `cui.AXIS_HOURS`.
- `format`: labels with cui.AXIS_NUMBER, default "%g"
- `label_step`: spacing of the axis labels; 0 picks one that fits
- `selected`: the selected event or 0, kept by you; omitting it keeps it in the track; 1-based
- `no_add`: clicks and Enter do not add events
- `no_remove`: double-clicks and Delete do not remove events
- `no_axis`: hides the axis labels under the dots
- `label`: writes the axis labels and the selected event's time in place of units and format; units still picks the spacing
- `into`: record to fill instead of a new one

Returns: what happened this frame (written into `into` when given); the updated `selected` (1-based, `0` for none); `0` when `selected` is omitted.

C: `cui_event_track_ex` (`cui.h`). Wrapper result allocations: a result record unless `into` is given.

### `flyout_mark`

A small triangle in the corner of the previous component (at the end side) that says it opens a flyout or a menu.

```titan signature
function flyout_mark(ui: cui.Context)
```

C: `cui_flyout_mark` (`cui.h`). Wrapper result allocations: none.

### `format_bar`

Returns cui.FORMAT_* flags.

```titan signature
function format_bar(ui: cui.Context, id: string, format: TextFormat, styles: {TextStyle}?, colors: {cui.Tone}?,
                    footer: string?, footer_keys: string?, delete_question: string?, no_delete: boolean,
                    no_more: boolean): integer
```

- `format`: updated in place
- `styles`: Omitted: Header, Title, Subtitle and Normal text
- `colors`: the color grid; omitted: eight tones, the text color first
- `footer`: a muted line under the styles, default "Text options"; "" leaves it out
- `footer_keys`: keycaps beside it, default "Ctrl Alt 0" ("" for none); a hint, the shortcut is yours
- `delete_question`: default "Delete this text?"
- `no_delete`: leaves out the delete button
- `no_more`: leaves out the "..." button

C: `cui_format_bar_ex` (`cui.h`). Wrapper result allocations: none.

### `live_cursors`

CUI component.

```titan signature
function live_cursors(ui: cui.Context, id: string, users: {LiveUser}, view: cui.NodeView?, no_glide: boolean)
```

- `view`: positions are canvas points under this pan and zoom; omitted: points in the component
- `no_glide`: jump to each new position

C: `cui_live_cursors_ex` (`cui.h`). Wrapper result allocations: none.

### `presence_pill`

Presence pill: who is here, as overlapping avatars in their colors.

```titan signature
function presence_pill(ui: cui.Context, id: string, users: {LiveUser}, size: float?, max_visible: integer?)
```

- `size`: avatar size, default 26
- `max_visible`: default 5; the rest become "+n"

C: `cui_presence_pill_ex` (`cui.h`). Wrapper result allocations: none.

### `readout`

Readout: one figure as an instrument shows it.

```titan signature
function readout(ui: cui.Context, label: string, value: string, unit: string?, detail: string?,
                 size: cui.ControlSize?, tone: cui.Tone?, accent: boolean, align: cui.TextAlign?, width: cui.Size?)
```

- `unit`: after the value, smaller and muted, e.g. "MG"
- `detail`: a muted line under the value; `nil` for none
- `size`: the value's size: cui.SIZE_SM 17, cui.SIZE_MD 28 (default), cui.SIZE_LG 44 points
- `tone`: the value's color; 0 is the foreground
- `accent`: the value in the accent color
- `align`: default start
- `width`: default fit

C: `cui_readout_ex` (`cui.h`). Wrapper result allocations: none.

### `result_card`

Result card: a picture with rounded corners, an optional status chip in the top corner, and a title and caption on a soft fade at the bottom, for a render, an export or a generated image.

```titan signature
function result_card(ui: cui.Context, id: string, image: draw.Image, title: string, caption: string?, badge: string?,
                     badge_tone: cui.Tone?, image_w: integer?, image_h: integer?, width: cui.Size?,
                     aspect: float?): boolean
```

- `caption`: under the title, wraps
- `badge`: the status chip, e.g. "Done in 4.2 s"; `nil` for none
- `badge_tone`: the chip's dot, default success
- `image_w`: the picture's size in pixels, to crop it without stretching; 0: stretched
- `image_h`: the picture's size in pixels, to crop it without stretching; 0: stretched
- `width`: default fill, up to 320
- `aspect`: height over width, default 1.25

C: `cui_result_card_ex` (`cui.h`). Wrapper result allocations: none.

### `selection_bar`

Returns the action picked, cui.SELECTION_CLEARED when the clear button or Esc cleared the selection, or cui.SELECTION_NONE.

```titan signature
function selection_bar(ui: cui.Context, id: string, count: integer, actions: {SelectionAction}, selected: {boolean}?,
                       count_format: string?, anchor: integer?, no_escape: boolean): integer
```

- `selected`: your flags, one per item: counted, and cleared by the clear button and Esc; edited in place
- `count_format`: default "%d selected"
- `anchor`: the component it sits under; 0: the previous component
- `no_escape`: Esc does not clear

C: `cui_selection_bar_ex` (`cui.h`). Wrapper result allocations: none.

### `selection_ring`

Selection ring: a ring in someone's color around the previous component, for "this item is selected by Kate", with an optional name flag on its corner.

```titan signature
function selection_ring(ui: cui.Context, color: cui.Color, name: string?, radius: float?)
```

- `name`: a small flag at the top end corner; `nil` for none
- `radius`: the ring's corner radius; 0 follows the component's corners

C: `cui_selection_ring_ex` (`cui.h`). Wrapper result allocations: none.

### `toolbar_button`

CUI component.

```titan signature
function toolbar_button(ui: cui.Context, icon: string, label: string?, tooltip: string?, shortcut: string?,
                        toggle: boolean?, toggle_cell: cui.Bool?, disabled: boolean, tone: cui.Tone?,
                        flyout: boolean): (boolean, boolean)
```

- `label`: text on the button (icon may be omitted); also its name in the overflow menu
- `tooltip`: the name of an icon only button
- `shortcut`: shown in the tooltip, e.g. "Ctrl B"
- `toggle`: toggle button: flipped on click, shown pressed while true; value form
- `toggle_cell`: persistent `toggle` (cell form)
- `disabled`: Greyed out, and takes no input.
- `tone`: icon and label color: always on a plain button (cui.TONE_DANGER for delete), only while on for a toggle
- `flyout`: the corner mark that says the button opens more options (instruments.flyout_mark)

Returns: the updated `toggle`; `false` when `toggle` and `toggle_cell` are omitted.

C: `cui_toolbar_button_ex` (`cui.h`). Wrapper result allocations: none.

### `toolbar_cycle`

A small picker that steps through its choices on each click ("1x", "2x", "4x").

```titan signature
function toolbar_cycle(ui: cui.Context, id: string, items: {string}, index: integer?, label: string?,
                       tooltip: string?, shortcut: string?, toggle: boolean?, toggle_cell: cui.Bool?,
                       disabled: boolean, tone: cui.Tone?, flyout: boolean): (boolean, integer, boolean)
```

- `index`: 1-based, `0` for none
- `label`: text on the button (icon may be omitted); also its name in the overflow menu
- `tooltip`: the name of an icon only button
- `shortcut`: shown in the tooltip, e.g. "Ctrl B"
- `toggle`: toggle button: flipped on click, shown pressed while true; value form
- `toggle_cell`: persistent `toggle` (cell form)
- `disabled`: Greyed out, and takes no input.
- `tone`: icon and label color: always on a plain button (cui.TONE_DANGER for delete), only while on for a toggle
- `flyout`: the corner mark that says the button opens more options (instruments.flyout_mark)

Returns: the updated `index` (1-based, `0` for none); the updated `toggle`; `false` when `toggle` and `toggle_cell` are omitted.

C: `cui_toolbar_cycle_ex` (`cui.h`). Wrapper result allocations: none.

### `begin_toolbar_group`

A group of items: a raised well in the grouped style, set apart by separators in the others. Always pair it with `end_toolbar_group`.

```titan signature
function begin_toolbar_group(ui: cui.Context)
```

C: `cui_toolbar_group_begin` (`cui.h`). Wrapper result allocations: none.

### `end_toolbar_group`

Ends the scope opened by `begin_toolbar_group`.

```titan signature
function end_toolbar_group(ui: cui.Context)
```

C: `cui_toolbar_group_end` (`cui.h`). Wrapper result allocations: none.

### `toolbar_group`

A group of items: a raised well in the grouped style, set apart by separators in the others. The closure form of `begin_toolbar_group`/`end_toolbar_group`.

```titan signature
function toolbar_group(ui: cui.Context, body: function())
```

- `body`: builds the scope's content

C: `cui_toolbar_group_begin` (`cui.h`). Wrapper result allocations: none.

### `toolbar_primary`

The main action at the end of a grouped toolbar: a larger button filled with the text color.

```titan signature
function toolbar_primary(ui: cui.Context, icon: string, label: string?, tooltip: string?, shortcut: string?,
                         toggle: boolean?, toggle_cell: cui.Bool?, disabled: boolean, tone: cui.Tone?,
                         flyout: boolean): (boolean, boolean)
```

- `label`: text on the button (icon may be omitted); also its name in the overflow menu
- `tooltip`: the name of an icon only button
- `shortcut`: shown in the tooltip, e.g. "Ctrl B"
- `toggle`: toggle button: flipped on click, shown pressed while true; value form
- `toggle_cell`: persistent `toggle` (cell form)
- `disabled`: Greyed out, and takes no input.
- `tone`: icon and label color: always on a plain button (cui.TONE_DANGER for delete), only while on for a toggle
- `flyout`: the corner mark that says the button opens more options (instruments.flyout_mark)

Returns: the updated `toggle`; `false` when `toggle` and `toggle_cell` are omitted.

C: `cui_toolbar_primary_ex` (`cui.h`). Wrapper result allocations: none.

### `toolbar_radio`

An inset set of icons of which one is on, like a segmented control.

```titan signature
function toolbar_radio(ui: cui.Context, id: string, icons: {string}, index: integer?,
                       labels: {string}?): (boolean, integer)
```

- `index`: 1-based, `0` for none
- `labels`: a name for each icon, for the overflow menu; `nil` leaves them unnamed

Returns: the updated `index` (1-based, `0` for none).

C: `cui_toolbar_radio_ex` (`cui.h`). Wrapper result allocations: none.
