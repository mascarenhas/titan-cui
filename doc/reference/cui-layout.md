# `cui.layout` reference

Containers and spacing. Scoped containers come in three spellings: `begin_x`/`end_x` (pair with `defer`), and the closure form `x { ..., body = function () ... end }`. See [binding conventions](../explanation/binding-conventions.md).

```titan signature
local layout = import "cui.layout"
```

## Declarations

### `begin_box`

```titan signature
function begin_box(ui: cui.Context, id: string?, dir: cui.Dir?, width: cui.Size?, height: cui.Size?,
                   min_width: float?, max_width: float?, min_height: float?, max_height: float?,
                   pad: float?, pad_x: float?, pad_y: float?, pad_top: float?, pad_right: float?,
                   pad_bottom: float?, pad_left: float?, gap: float?, columns: integer?, min_column_width: float?,
                   wrap: boolean, align: cui.Align?, justify: cui.Justify?, bg: cui.Color?,
                   border_color: cui.Color?, border: float?, radius: float?, radius_tl: float?,
                   radius_tr: float?, radius_br: float?, radius_bl: float?, elevation: cui.Elevation?,
                   scroll_x: boolean, scroll_y: boolean, clip: boolean, opacity: float?,
                   direction: cui.Direction?): integer
```

Open a box (direction from `dir`, default column). Pair with `end_box`.

Returns: The box id.

### `end_box`

```titan signature
function end_box(ui: cui.Context)
```

Close the innermost box, row, or column.

### `box`

```titan signature
function box(ui: cui.Context, body: function(), id: string?, dir: cui.Dir?, width: cui.Size?, height: cui.Size?,
             min_width: float?, max_width: float?, min_height: float?, max_height: float?,
             pad: float?, pad_x: float?, pad_y: float?, pad_top: float?, pad_right: float?,
             pad_bottom: float?, pad_left: float?, gap: float?, columns: integer?, min_column_width: float?,
             wrap: boolean, align: cui.Align?, justify: cui.Justify?, bg: cui.Color?,
             border_color: cui.Color?, border: float?, radius: float?, radius_tl: float?,
             radius_tr: float?, radius_br: float?, radius_bl: float?, elevation: cui.Elevation?,
             scroll_x: boolean, scroll_y: boolean, clip: boolean, opacity: float?,
             direction: cui.Direction?): integer
```

Box around `body`.

Returns: The box id.

### `begin_row`

```titan signature
function begin_row(ui: cui.Context, id: string?, dir: cui.Dir?, width: cui.Size?, height: cui.Size?,
                   min_width: float?, max_width: float?, min_height: float?, max_height: float?,
                   pad: float?, pad_x: float?, pad_y: float?, pad_top: float?, pad_right: float?,
                   pad_bottom: float?, pad_left: float?, gap: float?, columns: integer?, min_column_width: float?,
                   wrap: boolean, align: cui.Align?, justify: cui.Justify?, bg: cui.Color?,
                   border_color: cui.Color?, border: float?, radius: float?, radius_tl: float?,
                   radius_tr: float?, radius_br: float?, radius_bl: float?, elevation: cui.Elevation?,
                   scroll_x: boolean, scroll_y: boolean, clip: boolean, opacity: float?,
                   direction: cui.Direction?): integer
```

Open a row (children left to right). Pair with `end_row`.

Returns: The row id.

### `end_row`

```titan signature
function end_row(ui: cui.Context)
```

Close the innermost row (`cui_box_end`).

### `row`

```titan signature
function row(ui: cui.Context, body: function(), id: string?, dir: cui.Dir?, width: cui.Size?, height: cui.Size?,
             min_width: float?, max_width: float?, min_height: float?, max_height: float?,
             pad: float?, pad_x: float?, pad_y: float?, pad_top: float?, pad_right: float?,
             pad_bottom: float?, pad_left: float?, gap: float?, columns: integer?, min_column_width: float?,
             wrap: boolean, align: cui.Align?, justify: cui.Justify?, bg: cui.Color?,
             border_color: cui.Color?, border: float?, radius: float?, radius_tl: float?,
             radius_tr: float?, radius_br: float?, radius_bl: float?, elevation: cui.Elevation?,
             scroll_x: boolean, scroll_y: boolean, clip: boolean, opacity: float?,
             direction: cui.Direction?): integer
```

Row around `body`.

Returns: The row id.

### `begin_column`

```titan signature
function begin_column(ui: cui.Context, id: string?, dir: cui.Dir?, width: cui.Size?, height: cui.Size?,
                      min_width: float?, max_width: float?, min_height: float?, max_height: float?,
                      pad: float?, pad_x: float?, pad_y: float?, pad_top: float?, pad_right: float?,
                      pad_bottom: float?, pad_left: float?, gap: float?, columns: integer?, min_column_width: float?,
                      wrap: boolean, align: cui.Align?, justify: cui.Justify?, bg: cui.Color?,
                      border_color: cui.Color?, border: float?, radius: float?, radius_tl: float?,
                      radius_tr: float?, radius_br: float?, radius_bl: float?, elevation: cui.Elevation?,
                      scroll_x: boolean, scroll_y: boolean, clip: boolean, opacity: float?,
                      direction: cui.Direction?): integer
```

Open a column (children top to bottom). Pair with `end_column`.

Returns: The column id.

### `end_column`

```titan signature
function end_column(ui: cui.Context)
```

Close the innermost column (`cui_box_end`).

### `column`

```titan signature
function column(ui: cui.Context, body: function(), id: string?, dir: cui.Dir?, width: cui.Size?, height: cui.Size?,
                min_width: float?, max_width: float?, min_height: float?, max_height: float?,
                pad: float?, pad_x: float?, pad_y: float?, pad_top: float?, pad_right: float?,
                pad_bottom: float?, pad_left: float?, gap: float?, columns: integer?, min_column_width: float?,
                wrap: boolean, align: cui.Align?, justify: cui.Justify?, bg: cui.Color?,
                border_color: cui.Color?, border: float?, radius: float?, radius_tl: float?,
                radius_tr: float?, radius_br: float?, radius_bl: float?, elevation: cui.Elevation?,
                scroll_x: boolean, scroll_y: boolean, clip: boolean, opacity: float?,
                direction: cui.Direction?): integer
```

Column around `body`.

Returns: The column id.

### `begin_card`

```titan signature
function begin_card(ui: cui.Context, id: string?, width: cui.Size?, height: cui.Size?, min_width: float?,
                    max_width: float?, pad: float?, pad_x: float?, pad_y: float?, gap: float?, dir: cui.Dir?,
                    align: cui.Align?, wrap: boolean, hoverable: boolean, muted: boolean, selected: boolean): boolean
```

Open a card: a bordered surface with generous padding. Pair with `end_card`.

Returns: True when clicked (`hoverable` cards).

### `end_card`

```titan signature
function end_card(ui: cui.Context)
```

Close the innermost card.

### `card`

```titan signature
function card(ui: cui.Context, body: function(), id: string?, width: cui.Size?, height: cui.Size?, min_width: float?,
              max_width: float?, pad: float?, pad_x: float?, pad_y: float?, gap: float?, dir: cui.Dir?,
              align: cui.Align?, wrap: boolean, hoverable: boolean, muted: boolean, selected: boolean): boolean
```

Card around `body`.

Returns: True when clicked (`hoverable` cards).

### `begin_scroll`

```titan signature
function begin_scroll(ui: cui.Context, id: string?, width: cui.Size?, height: cui.Size?, horizontal: boolean,
                      pad: float?, gap: float?, fade_edges: boolean, fade_color: cui.Color?)
```

Open a scroll area with smooth scrolling, overlay scrollbars, and single-finger touch-scrolling with frame-rate-independent inertia (obeying reduced motion). While a touch stays within the 8-point slop threshold, child widget presses and text-input focus wait so dragging scrolls cleanly without focusing inputs or mutating sliders. Inside a vertical-only scroll area, a horizontal drag replays the press at the landing point so horizontal controls such as `controls.slider` capture live. Tapping a coasting scroll area stops inertia without activating child widgets, and touch hits skip the 12-point overlay scrollbar strip. Pair with `end_scroll`.

### `end_scroll`

```titan signature
function end_scroll(ui: cui.Context)
```

Close the innermost scroll area.

### `scroll`

```titan signature
function scroll(ui: cui.Context, body: function(), id: string?, width: cui.Size?, height: cui.Size?,
                horizontal: boolean, pad: float?, gap: float?, fade_edges: boolean, fade_color: cui.Color?)
```

Scroll area around `body`, with the same touch-scroll, inertia, and child-gesture disambiguation behavior as `begin_scroll`.

### `scroll_to`

```titan signature
function scroll_to(ui: cui.Context, scroll_id: string, y: float)
```

Scroll the area with id `scroll_id` to `y` points.

### `scroll_reveal`

```titan signature
function scroll_reveal(ui: cui.Context, scroll_id: string, row: integer)
```

Scroll the area the least that shows component `row` (keyboard selection in lists).

### `begin_split`

```titan signature
function begin_split(ui: cui.Context, id: string, ratio: float?, ratio_cell: cui.Float?, vertical: boolean,
                     min_first: float?, min_second: float?, width: cui.Size?, height: cui.Size?): float
```

Open a resizable split view; build the first pane, call `split_next`, build the second, then `end_split`.

- `ratio`: Size of the first pane in 0..1 (value form).
- `ratio_cell`: Persistent ratio (cell form).

Returns: The ratio after this frame's drag.

### `split_next`

```titan signature
function split_next(ui: cui.Context)
```

Move to the second pane of the innermost split.

### `end_split`

```titan signature
function end_split(ui: cui.Context)
```

Close the innermost split.

### `split`

```titan signature
function split(ui: cui.Context, id: string, body_first: function(), body_second: function(), ratio: float?,
               ratio_cell: cui.Float?, vertical: boolean, min_first: float?, min_second: float?, width: cui.Size?,
               height: cui.Size?): float
```

Split view with two panes.

Returns: The ratio after this frame.

### `begin_virtual_list`

```titan signature
function begin_virtual_list(ui: cui.Context, id: string, count: integer, row_height: float,
                            height: cui.Size): (integer, integer)
```

Open a virtual list: only visible rows are built. Pair with `end_virtual_list`.

Returns: First and last visible rows, 1-based inclusive (first > last when none).

### `end_virtual_list`

```titan signature
function end_virtual_list(ui: cui.Context)
```

Close the innermost virtual list.

### `virtual_list`

```titan signature
function virtual_list(ui: cui.Context, id: string, count: integer, row_height: float, height: cui.Size,
                      body: function(integer))
```

Virtual list calling `body(i)` for each visible row inside an integer id scope.

### `spacer`

```titan signature
function spacer(ui: cui.Context)
```

Flexible space.

### `gap`

```titan signature
function gap(ui: cui.Context, size: float)
```

Fixed space of `size` points.

### `separator`

```titan signature
function separator(ui: cui.Context)
```

Hairline separator following the parent direction.

