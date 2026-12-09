# `cui.planning`

Calendars, gantt charts, kanban boards, node editors and boards.

Planning surfaces; kanban, node editor and board are scope families (begin/end pairs or the closure forms).

```titan signature
local planning = import "cui.planning"
```

This page is generated from CUI 1.5.0 (`gen/cui-api.json`, `gen/cui-abi.json`) by `tools/gen_cui_bindings.lua`. Every option is an optional named parameter; out-parameters come back as extra results after the C return value. Indexes are 1-based (0 = none) unless a parameter says otherwise.

Each function lists its *wrapper result allocations*: the Titan heap objects the binding creates for its results (returned arrays, strings and result records) and, for the functions without a `ui`, its temporary owned C arrays. They do not include CUI's own frame-arena and widget-state memory, the native storage of open scopes and callbacks, or what your callbacks allocate.

## Records

### `BoardTarget`

What a board's context menu was opened on: an item or a line (their ids, `-1` when not one), and the canvas point. A right click opens it (selecting what it was on), as does Shift+F10 for the selected item or line.

```titan signature
record BoardTarget
  item: integer
  link: integer
  x: float
  y: float
end
```

C: `cui_board_target` (`include/cui/cui.h`)

### `CalEvent`

An event of `planning.week_calendar`, which shows seven day columns on an hour grid. Drag an event to move it (15 minute steps), drag its bottom edge to resize it.

```titan signature
record CalEvent
  title: string?
  detail: string?
  day: integer
  start: float
  end_: float
  tone: cui.Tone
end
```

C: `cui_cal_event` (`include/cui/cui.h`)

### `GanttTask`

C struct `planning.GanttTask`.

```titan signature
record GanttTask
  name: string?
  owner: string?
  start: integer
  end_: integer
  progress: float
  tone: cui.Tone
  depends_on: integer
  milestone: boolean
  state: cui.GanttState
end
```

C: `cui_gantt_task` (`include/cui/cui.h`)

### `KanbanMove`

Kanban board: columns of cards you drag between columns and within them. The board reports drops; you move the card in your data:

```titan signature
record KanbanMove
  card: integer
  from_column: integer
  to_column: integer
  to_index: integer
end
```

C: `cui_kanban_move` (`include/cui/cui.h`)

### `MonthEvent`

Month calendar: a month grid with events. All-day and multi-day events are bars across the days they cover; timed events are a dot, a time and a title. A day with more than fits says "+N more" and opens a list of them. On a narrow screen the cells show colored dots and the selected day's events are listed under the grid.

```titan signature
record MonthEvent
  title: string?
  start: cui.Date?
  end_: cui.Date?
  time: float?
  all_day: boolean
  tone: cui.Tone?
end
```

C: `cui_month_event` (`include/cui/cui.h`)

### `MonthResult`

C struct `planning.MonthResult`.

```titan signature
record MonthResult
  event: integer
  day_clicked: boolean
  day_activated: boolean
  month_changed: boolean
end
```

C: `cui_month_result` (`include/cui/cui.h`)

## Functions

### `board_activated`

An item double-clicked or given Enter, with (`x`, `y`) the canvas point clicked (its centre for Enter), reported in the frame after; `item_id` -1 for a double click on the empty canvas: the place for a new item.

```titan signature
function board_activated(ui: cui.Context, item_id: integer?, item_id_cell: cui.Int?, x: float?, x_cell: cui.Float?,
                         y: float?, y_cell: cui.Float?): (boolean, integer, float, float)
```

- `item_id`: value form
- `item_id_cell`: persistent `item_id` (cell form)
- `x`: value form
- `x_cell`: persistent `x` (cell form)
- `y`: value form
- `y_cell`: persistent `y` (cell form)

Returns: the updated `item_id`; the updated `x`; the updated `y`.

C: `cui_board_activated` (`cui.h`). Wrapper result allocations: none.

### `begin_board`

Call `end_board` only when it returns true.

```titan signature
function begin_board(ui: cui.Context, id: string, view: cui.NodeView, width: cui.Size?, height: cui.Size?,
                     min_zoom: float?, max_zoom: float?, snap: float?, no_grid: boolean, minimap: boolean,
                     drag_selects: boolean, read_only: boolean, no_connect: boolean): boolean
```

- `width`: default: fill the width, 480 tall
- `height`: default: fill the width, 480 tall
- `min_zoom`: default 0.1 .. 4
- `max_zoom`: default 0.1 .. 4
- `snap`: moved and resized items land on this grid step, in canvas points, when dropped; 0 off
- `no_grid`: Hides the grid lines.
- `minimap`: an overview in the bottom right corner; click or drag it to move there
- `drag_selects`: dragging the empty canvas draws a marquee and Shift and drag pans
- `read_only`: pan, zoom and select only: nothing moves, resizes, is deleted or joined
- `no_connect`: no handles on the items: lines are not made from the board

C: `cui_board_begin_ex` (`cui.h`). Wrapper result allocations: none.

### `end_board`

Ends the scope opened by `begin_board`.

```titan signature
function end_board(ui: cui.Context)
```

C: `cui_board_end` (`cui.h`). Wrapper result allocations: none.

### `board`

The closure form of `begin_board`/`end_board`: `body` runs only when the scope opens.

```titan signature
function board(ui: cui.Context, id: string, view: cui.NodeView, body: function(), width: cui.Size?, height: cui.Size?,
               min_zoom: float?, max_zoom: float?, snap: float?, no_grid: boolean, minimap: boolean,
               drag_selects: boolean, read_only: boolean, no_connect: boolean): boolean
```

- `body`: builds the scope's content
- `width`: default: fill the width, 480 tall
- `height`: default: fill the width, 480 tall
- `min_zoom`: default 0.1 .. 4
- `max_zoom`: default 0.1 .. 4
- `snap`: moved and resized items land on this grid step, in canvas points, when dropped; 0 off
- `no_grid`: Hides the grid lines.
- `minimap`: an overview in the bottom right corner; click or drag it to move there
- `drag_selects`: dragging the empty canvas draws a marquee and Shift and drag pans
- `read_only`: pan, zoom and select only: nothing moves, resizes, is deleted or joined
- `no_connect`: no handles on the items: lines are not made from the board

C: `cui_board_begin_ex` (`cui.h`). Wrapper result allocations: none.

### `begin_board_item`

An item at `rect` in canvas points, moved and resized in place. Call `end_board_item` only when it returns true.

```titan signature
function begin_board_item(ui: cui.Context, item_id: integer, rect: cui.Rect, fill: cui.Color?, tone: cui.Tone?,
                          border: cui.Color?, border_width: float?, radius: float?, pad: float?, min_width: float?,
                          min_height: float?, fixed_size: boolean, locked: boolean): (boolean, cui.Rect)
```

- `rect`: value in; the updated value is returned
- `fill`: background; unset: `tone`. Content keeps the theme's text colors, so pick a light fill in a light theme
- `tone`: background as a light tint of a tone of the theme when `fill` is unset; NEUTRAL: the surface
- `border`: unset: from the fill's tone
- `border_width`: default 1; negative for none
- `radius`: corner radius, default the theme's control radius; negative: a pill
- `pad`: space around the content, default 12
- `min_width`: resizing stops here, default 64 x 32
- `min_height`: resizing stops here, default 64 x 32
- `fixed_size`: the edges do not resize it
- `locked`: cannot be moved, resized or deleted; it can still be selected

Returns: the updated `rect`.

C: `cui_board_item_begin_ex` (`cui.h`). Wrapper result allocations: none.

### `end_board_item`

Ends the scope opened by `begin_board_item`.

```titan signature
function end_board_item(ui: cui.Context)
```

C: `cui_board_item_end` (`cui.h`). Wrapper result allocations: none.

### `board_item`

An item at `rect` in canvas points, moved and resized in place. The closure form of `begin_board_item`/`end_board_item`: `body` runs only when the scope opens.

```titan signature
function board_item(ui: cui.Context, item_id: integer, body: function(), rect: cui.Rect, fill: cui.Color?,
                    tone: cui.Tone?, border: cui.Color?, border_width: float?, radius: float?, pad: float?,
                    min_width: float?, min_height: float?, fixed_size: boolean, locked: boolean): (boolean, cui.Rect)
```

- `body`: builds the scope's content
- `rect`: value in; the updated value is returned
- `fill`: background; unset: `tone`. Content keeps the theme's text colors, so pick a light fill in a light theme
- `tone`: background as a light tint of a tone of the theme when `fill` is unset; NEUTRAL: the surface
- `border`: unset: from the fill's tone
- `border_width`: default 1; negative for none
- `radius`: corner radius, default the theme's control radius; negative: a pill
- `pad`: space around the content, default 12
- `min_width`: resizing stops here, default 64 x 32
- `min_height`: resizing stops here, default 64 x 32
- `fixed_size`: the edges do not resize it
- `locked`: cannot be moved, resized or deleted; it can still be selected

Returns: the updated `rect`.

C: `cui_board_item_begin_ex` (`cui.h`). Wrapper result allocations: none.

### `board_item_deleted`

What the user deleted, one id per call; call them right after planning.begin_board.

```titan signature
function board_item_deleted(ui: cui.Context, item_id: integer?, item_id_cell: cui.Int?): (boolean, integer)
```

- `item_id`: value form
- `item_id_cell`: persistent `item_id` (cell form)

Returns: the updated `item_id`.

C: `cui_board_item_deleted` (`cui.h`). Wrapper result allocations: none.

### `board_label_changed`

A line whose `label_edit` was changed and kept, one per call, reported in the frame after; call it right after planning.begin_board, like the events below.

```titan signature
function board_label_changed(ui: cui.Context, link_id: integer?, link_id_cell: cui.Int?): (boolean, integer)
```

- `link_id`: value form
- `link_id_cell`: persistent `link_id` (cell form)

Returns: the updated `link_id`.

C: `cui_board_label_changed` (`cui.h`). Wrapper result allocations: none.

### `board_link`

A line between two items, drawn under them.

```titan signature
function board_link(ui: cui.Context, link_id: integer, from_item: integer, to_item: integer, path: cui.BoardPath?,
                    dash: cui.BoardDash?, start_cap: cui.BoardCap?, end_cap: cui.BoardCap?, label: string?,
                    label_edit: cui.TextBuffer?, width: float?, color: cui.Color?, tone: cui.Tone?): boolean
```

- `path`: One of `cui.BOARD_CURVE`, `cui.BOARD_STRAIGHT` or `cui.BOARD_ELBOW`.
- `dash`: One of `cui.BOARD_SOLID`, `cui.BOARD_DASHED` or `cui.BOARD_DOTTED`.
- `start_cap`: at the `from` item; default none
- `end_cap`: at the `to` item; default none
- `label`: text in a pill halfway along the line; `nil` for none
- `label_edit`: an editable label instead: a click edits it in place, Enter or a click elsewhere keeps it, Esc puts it back; empty, it shows only while the line is selected; edited in place
- `width`: points at 100%, default 1.5
- `color`: unset: `tone`
- `tone`: NEUTRAL: the strong border color

C: `cui_board_link_ex` (`cui.h`). Wrapper result allocations: none.

### `board_link_created`

A line pulled from an item's handle and dropped on another item: add it if you want it.

```titan signature
function board_link_created(ui: cui.Context, from_item: integer?, from_item_cell: cui.Int?, to_item: integer?,
                            to_item_cell: cui.Int?): (boolean, integer, integer)
```

- `from_item`: value form
- `from_item_cell`: persistent `from_item` (cell form)
- `to_item`: value form
- `to_item_cell`: persistent `to_item` (cell form)

Returns: the updated `from_item`; the updated `to_item`.

C: `cui_board_link_created` (`cui.h`). Wrapper result allocations: none.

### `board_link_dropped`

A line pulled from an item's handle and dropped on the empty canvas at (`x`, `y`), canvas points: the place for a new item joined to it.

```titan signature
function board_link_dropped(ui: cui.Context, from_item: integer?, from_item_cell: cui.Int?, x: float?,
                            x_cell: cui.Float?, y: float?, y_cell: cui.Float?): (boolean, integer, float, float)
```

- `from_item`: value form
- `from_item_cell`: persistent `from_item` (cell form)
- `x`: value form
- `x_cell`: persistent `x` (cell form)
- `y`: value form
- `y_cell`: persistent `y` (cell form)

Returns: the updated `from_item`; the updated `x`; the updated `y`.

C: `cui_board_link_dropped` (`cui.h`). Wrapper result allocations: none.

### `board_link_removed`

CUI component.

```titan signature
function board_link_removed(ui: cui.Context, link_id: integer?, link_id_cell: cui.Int?): (boolean, integer)
```

- `link_id`: value form
- `link_id_cell`: persistent `link_id` (cell form)

Returns: the updated `link_id`.

C: `cui_board_link_removed` (`cui.h`). Wrapper result allocations: none.

### `begin_board_menu`

The context menu of board `id` (after planning.end_board): true while it is open, with what it is for in `target`; fill it with overlay.menu_item and friends, then call planning.end_board_menu. Call `end_board_menu` only when it returns true.

```titan signature
function begin_board_menu(ui: cui.Context, id: string, target: BoardTarget): boolean
```

- `target`: updated in place

C: `cui_board_menu_begin` (`cui.h`). Wrapper result allocations: none.

### `end_board_menu`

Ends the scope opened by `begin_board_menu`.

```titan signature
function end_board_menu(ui: cui.Context)
```

C: `cui_board_menu_end` (`cui.h`). Wrapper result allocations: none.

### `board_menu`

The context menu of board `id` (after planning.end_board): true while it is open, with what it is for in `target`; fill it with overlay.menu_item and friends, then call planning.end_board_menu. The closure form of `begin_board_menu`/`end_board_menu`: `body` runs only when the scope opens.

```titan signature
function board_menu(ui: cui.Context, id: string, target: BoardTarget, body: function()): boolean
```

- `target`: updated in place
- `body`: builds the scope's content

C: `cui_board_menu_begin` (`cui.h`). Wrapper result allocations: none.

### `board_selected`

Inside a board: the item is selected.

```titan signature
function board_selected(ui: cui.Context, item_id: integer): boolean
```

C: `cui_board_selected` (`cui.h`). Wrapper result allocations: none.

### `gantt`

Returns the activated task index or 0.

```titan signature
function gantt(ui: cui.Context, id: string, tasks: {GanttTask}, origin: cui.Date, days: integer, day_width: float?,
               row_height: float?, height: cui.Size?, today: integer?, read_only: boolean, plain: boolean): integer
```

- `tasks`: edited in place
- `day_width`: points per day, default 30
- `row_height`: points per task row, default 40
- `height`: Height: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `today`: day to mark as today, counted from `origin`, with an accent line and a "Today" chip; 0 marks none
- `read_only`: Shows the value but does not let it be edited.
- `plain`: no surface, border or rounded corners: the chart sits on what you draw behind it

Returns: the activated task (1-based), or `0`.

C: `cui_gantt_ex` (`cui.h`). Wrapper result allocations: none.

### `begin_kanban`

Always pair it with `end_kanban`.

```titan signature
function begin_kanban(ui: cui.Context, id: string)
```

C: `cui_kanban_begin` (`cui.h`). Wrapper result allocations: none.

### `end_kanban`

Ends the scope opened by `begin_kanban`.

```titan signature
function end_kanban(ui: cui.Context): (boolean, KanbanMove)
```

C: `cui_kanban_end` (`cui.h`). Wrapper result allocations: none.

### `kanban`

The closure form of `begin_kanban`/`end_kanban`.

```titan signature
function kanban(ui: cui.Context, id: string, body: function()): (boolean, KanbanMove)
```

- `body`: builds the scope's content

C: `cui_kanban_begin` (`cui.h`). Wrapper result allocations: none.

### `begin_kanban_card`

true when clicked Always pair it with `end_kanban_card`.

```titan signature
function begin_kanban_card(ui: cui.Context, card_id: integer): boolean
```

C: `cui_kanban_card_begin` (`cui.h`). Wrapper result allocations: none.

### `end_kanban_card`

Ends the scope opened by `begin_kanban_card`.

```titan signature
function end_kanban_card(ui: cui.Context)
```

C: `cui_kanban_card_end` (`cui.h`). Wrapper result allocations: none.

### `kanban_card`

true when clicked The closure form of `begin_kanban_card`/`end_kanban_card`.

```titan signature
function kanban_card(ui: cui.Context, card_id: integer, body: function()): boolean
```

- `body`: builds the scope's content

C: `cui_kanban_card_begin` (`cui.h`). Wrapper result allocations: none.

### `begin_kanban_column`

true: "+" clicked Always pair it with `end_kanban_column`.

```titan signature
function begin_kanban_column(ui: cui.Context, title: string, card_count: integer, dot: cui.Color?, limit: integer?,
                             width: float?): boolean
```

- `dot`: a small dot of this color before the title; unset for none
- `limit`: work in progress limit: the count reads "3 / 5" and turns red above it; 0 for none
- `width`: Width in points; 0 uses the component's own.

C: `cui_kanban_column_begin_ex` (`cui.h`). Wrapper result allocations: none.

### `end_kanban_column`

Ends the scope opened by `begin_kanban_column`.

```titan signature
function end_kanban_column(ui: cui.Context)
```

C: `cui_kanban_column_end` (`cui.h`). Wrapper result allocations: none.

### `kanban_column`

true: "+" clicked The closure form of `begin_kanban_column`/`end_kanban_column`.

```titan signature
function kanban_column(ui: cui.Context, title: string, card_count: integer, body: function(), dot: cui.Color?,
                       limit: integer?, width: float?): boolean
```

- `body`: builds the scope's content
- `dot`: a small dot of this color before the title; unset for none
- `limit`: work in progress limit: the count reads "3 / 5" and turns red above it; 0 for none
- `width`: Width in points; 0 uses the component's own.

C: `cui_kanban_column_begin_ex` (`cui.h`). Wrapper result allocations: none.

### `month_calendar`

CUI component.

```titan signature
function month_calendar(ui: cui.Context, id: string, month: cui.Date, events: {MonthEvent}, selected: cui.Date?,
                        first_weekday: integer?, cell_height: float?, month_names: {string}?, day_names: {string}?,
                        hour12: boolean, today: cui.Date?, into: MonthResult?): MonthResult
```

- `month`: updated in place
- `selected`: the selected day: yours to read and set; updated in place
- `first_weekday`: 0 Monday (default) .. 6 Sunday
- `cell_height`: default 104, 44 on a phone
- `month_names`: 12 names for another language, January first
- `day_names`: 7 short names, Monday first
- `hour12`: 9:30a rather than 9:30
- `today`: overrides the system date when set (another time zone, tests)
- `into`: record to fill instead of a new one

Returns: what happened this frame (written into `into` when given).

C: `cui_month_calendar_ex` (`cui.h`). Wrapper result allocations: a result record unless `into` is given.

### `begin_node`

A node at canvas position (`x`, `y`), updated while it is dragged. Always pair it with `end_node`.

```titan signature
function begin_node(ui: cui.Context, node_id: integer, title: string, x: float?, x_cell: cui.Float?, y: float?,
                    y_cell: cui.Float?, width: float?, icon: string?): (boolean, float, float)
```

- `x`: value form
- `x_cell`: persistent `x` (cell form)
- `y`: value form
- `y_cell`: persistent `y` (cell form)
- `width`: Width in points; 0 uses the component's own.
- `icon`: An icon: a `icons.*` constant, or a string from another icon font.

Returns: the updated `x`; the updated `y`.

C: `cui_node_begin_ex` (`cui.h`). Wrapper result allocations: none.

### `end_node`

Ends the scope opened by `begin_node`.

```titan signature
function end_node(ui: cui.Context)
```

C: `cui_node_end` (`cui.h`). Wrapper result allocations: none.

### `node`

A node at canvas position (`x`, `y`), updated while it is dragged. The closure form of `begin_node`/`end_node`.

```titan signature
function node(ui: cui.Context, node_id: integer, title: string, body: function(), x: float?, x_cell: cui.Float?,
              y: float?, y_cell: cui.Float?, width: float?, icon: string?): (boolean, float, float)
```

- `body`: builds the scope's content
- `x`: value form
- `x_cell`: persistent `x` (cell form)
- `y`: value form
- `y_cell`: persistent `y` (cell form)
- `width`: Width in points; 0 uses the component's own.
- `icon`: An icon: a `icons.*` constant, or a string from another icon font.

Returns: the updated `x`; the updated `y`.

C: `cui_node_begin_ex` (`cui.h`). Wrapper result allocations: none.

### `begin_node_content`

A row for ordinary components. Always pair it with `end_node_content`.

```titan signature
function begin_node_content(ui: cui.Context)
```

C: `cui_node_content_begin` (`cui.h`). Wrapper result allocations: none.

### `end_node_content`

Ends the scope opened by `begin_node_content`.

```titan signature
function end_node_content(ui: cui.Context)
```

C: `cui_node_content_end` (`cui.h`). Wrapper result allocations: none.

### `node_content`

A row for ordinary components. The closure form of `begin_node_content`/`end_node_content`.

```titan signature
function node_content(ui: cui.Context, body: function())
```

- `body`: builds the scope's content

C: `cui_node_content_begin` (`cui.h`). Wrapper result allocations: none.

### `node_deleted`

CUI component.

```titan signature
function node_deleted(ui: cui.Context, node_id: integer?, node_id_cell: cui.Int?): (boolean, integer)
```

- `node_id`: value form
- `node_id_cell`: persistent `node_id` (cell form)

Returns: the updated `node_id`.

C: `cui_node_deleted` (`cui.h`). Wrapper result allocations: none.

### `begin_node_editor`

Call `end_node_editor` only when it returns true.

```titan signature
function begin_node_editor(ui: cui.Context, id: string, view: cui.NodeView, width: cui.Size?, height: cui.Size?,
                           min_zoom: float?, max_zoom: float?, no_grid: boolean, minimap: boolean,
                           plain: boolean): boolean
```

- `width`: default: fill the width, 440 tall
- `height`: default: fill the width, 440 tall
- `min_zoom`: default 0.25 .. 2
- `max_zoom`: default 0.25 .. 2
- `no_grid`: Hides the grid lines.
- `minimap`: an overview of the graph in the bottom right corner; click it to move there
- `plain`: no background or border: the canvas sits on what you draw behind it

C: `cui_node_editor_begin_ex` (`cui.h`). Wrapper result allocations: none.

### `end_node_editor`

Ends the scope opened by `begin_node_editor`.

```titan signature
function end_node_editor(ui: cui.Context)
```

C: `cui_node_editor_end` (`cui.h`). Wrapper result allocations: none.

### `node_editor`

The closure form of `begin_node_editor`/`end_node_editor`: `body` runs only when the scope opens.

```titan signature
function node_editor(ui: cui.Context, id: string, view: cui.NodeView, body: function(), width: cui.Size?,
                     height: cui.Size?, min_zoom: float?, max_zoom: float?, no_grid: boolean, minimap: boolean,
                     plain: boolean): boolean
```

- `body`: builds the scope's content
- `width`: default: fill the width, 440 tall
- `height`: default: fill the width, 440 tall
- `min_zoom`: default 0.25 .. 2
- `max_zoom`: default 0.25 .. 2
- `no_grid`: Hides the grid lines.
- `minimap`: an overview of the graph in the bottom right corner; click it to move there
- `plain`: no background or border: the canvas sits on what you draw behind it

C: `cui_node_editor_begin_ex` (`cui.h`). Wrapper result allocations: none.

### `node_input`

A row with a pin on the left (input) or right (output). type picks the pin color from the series palette and limits links to pins of the same type (0 connects to anything).

```titan signature
function node_input(ui: cui.Context, pin_id: integer, label: string, type_: integer?): boolean
```

- `type_`: 0 links to any pin; another number links only to pins of that type and picks their color

C: `cui_node_input_ex` (`cui.h`). Wrapper result allocations: none.

### `node_link`

A link from an output pin to an input pin.

```titan signature
function node_link(ui: cui.Context, link_id: integer, from_pin: integer, to_pin: integer): boolean
```

C: `cui_node_link` (`cui.h`). Wrapper result allocations: none.

### `node_link_created`

What the user did this frame, one event per call; call them after planning.begin_node_editor (and up to the end of the frame).

```titan signature
function node_link_created(ui: cui.Context, from_pin: integer?, from_pin_cell: cui.Int?, to_pin: integer?,
                           to_pin_cell: cui.Int?): (boolean, integer, integer)
```

- `from_pin`: value form
- `from_pin_cell`: persistent `from_pin` (cell form)
- `to_pin`: value form
- `to_pin_cell`: persistent `to_pin` (cell form)

Returns: the updated `from_pin`; the updated `to_pin`.

C: `cui_node_link_created` (`cui.h`). Wrapper result allocations: none.

### `node_link_removed`

CUI component.

```titan signature
function node_link_removed(ui: cui.Context, link_id: integer?, link_id_cell: cui.Int?): (boolean, integer)
```

- `link_id`: value form
- `link_id_cell`: persistent `link_id` (cell form)

Returns: the updated `link_id`.

C: `cui_node_link_removed` (`cui.h`). Wrapper result allocations: none.

### `node_output`

A row with a pin on the left (input) or right (output). type picks the pin color from the series palette and limits links to pins of the same type (0 connects to anything).

```titan signature
function node_output(ui: cui.Context, pin_id: integer, label: string, type_: integer?): boolean
```

- `type_`: 0 links to any pin; another number links only to pins of that type and picks their color

C: `cui_node_output_ex` (`cui.h`). Wrapper result allocations: none.

### `week_calendar`

Returns the activated event index or 0.

```titan signature
function week_calendar(ui: cui.Context, id: string, week_start: cui.Date, events: {CalEvent}, start_hour: float?,
                       end_hour: float?, hour_height: float?, height: cui.Size?, read_only: boolean,
                       plain: boolean): integer
```

- `events`: edited in place
- `start_hour`: first hour shown, default 7; set together with `end_hour`
- `end_hour`: last hour shown, default 21; used only when it is greater than `start_hour`
- `hour_height`: points per hour, default 52
- `height`: Height: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `read_only`: Shows the value but does not let it be edited.
- `plain`: no surface, border or rounded corners: the grid sits on what you draw behind it

Returns: the activated event (1-based), or `0`.

C: `cui_week_calendar_ex` (`cui.h`). Wrapper result allocations: none.
