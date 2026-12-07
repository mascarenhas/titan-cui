# `cui.overlay` reference

Dialogs, sheets, popovers, menus, tooltips and toasts (Phase 1 slice). `begin_dialog` and friends end only when `begin_` returned `true`: `if overlay.begin_dialog { ... } then defer overlay.end_dialog(ui) ... end`.

```titan
local overlay = import "cui.overlay"
```

## Declarations

### `begin_dialog`

```titan
function begin_dialog(ui: cui.Context, title: string, open: boolean?, open_cell: cui.Bool?, description: string?,
                      width: float?, no_close_button: boolean, persistent: boolean, draggable: boolean,
                      resizable: boolean): (boolean, boolean)
```

Modal dialog, shown while open is true; closing (Esc, outside click, x) sets it false.
Call `end_dialog` only when the first result is true.

- `title`: Dialog title.
- `open`: Whether it is open (value form).
- `open_cell`: Persistent open flag (cell form).
- `description`: Text under the title.
- `width`: Default 440.
- `no_close_button`: Hide the x in the corner.
- `persistent`: Clicking outside or Esc does not close.
- `draggable`: The header moves the dialog.
- `resizable`: The edges and corners resize it.

Returns: Shown (build the body), and open after this frame.

### `end_dialog`

```titan
function end_dialog(ui: cui.Context)
```

Close the dialog opened by a `begin_dialog` that returned true.

### `dialog`

```titan
function dialog(ui: cui.Context, title: string, body: function(), open: boolean?, open_cell: cui.Bool?,
                description: string?, width: float?, no_close_button: boolean, persistent: boolean,
                draggable: boolean, resizable: boolean): (boolean, boolean)
```

Modal dialog around `body` (body runs only while shown).

Returns: Shown, and open after this frame.

### `begin_dialog_footer`

```titan
function begin_dialog_footer(ui: cui.Context)
```

Open a right-aligned row for dialog actions. Pair with `end_dialog_footer`.

### `end_dialog_footer`

```titan
function end_dialog_footer(ui: cui.Context)
```

Close the dialog footer.

### `dialog_footer`

```titan
function dialog_footer(ui: cui.Context, body: function())
```

Dialog footer around `body`.

### `begin_sheet`

```titan
function begin_sheet(ui: cui.Context, title: string, open: boolean?, open_cell: cui.Bool?, side: cui.Side?,
                     size: float?, description: string?): (boolean, boolean)
```

Sheet sliding in from a window edge, shown while open is true.
Call `end_sheet` only when the first result is true.

- `side`: `cui.SIDE_*`, default right.
- `size`: Width or height in points, default 400.
- `description`: Text under the title.

Returns: Shown, and open after this frame.

### `end_sheet`

```titan
function end_sheet(ui: cui.Context)
```

Close the sheet opened by a `begin_sheet` that returned true.

### `sheet`

```titan
function sheet(ui: cui.Context, title: string, body: function(), open: boolean?, open_cell: cui.Bool?,
               side: cui.Side?, size: float?, description: string?): (boolean, boolean)
```

Sheet around `body` (body runs only while shown).

Returns: Shown, and open after this frame.

### `begin_popover`

```titan
function begin_popover(ui: cui.Context, id: string, placement: cui.Placement?, width: float?, pad: float?,
                       gap: float?): boolean
```

Popover anchored to the previous component; toggle it with `popover_toggle`/`popover_open`.
Call `end_popover` only when it returns true.

- `placement`: `cui.PLACE_*`.
- `width`: Width in points.
- `pad`: Inner padding.
- `gap`: Gap between the anchor and the popover.

Returns: Open (build the body).

### `end_popover`

```titan
function end_popover(ui: cui.Context)
```

Close the popover opened by a `begin_popover` that returned true.

### `popover`

```titan
function popover(ui: cui.Context, id: string, body: function(), placement: cui.Placement?, width: float?,
                 pad: float?, gap: float?): boolean
```

Popover around `body` (body runs only while open).

Returns: Open.

### `popover_open`

```titan
function popover_open(ui: cui.Context, id: string)
```

Open the popover with this id.

### `popover_close`

```titan
function popover_close(ui: cui.Context, id: string)
```

Close the popover with this id.

### `popover_toggle`

```titan
function popover_toggle(ui: cui.Context, id: string)
```

Toggle the popover with this id.

### `popover_is_open`

```titan
function popover_is_open(ui: cui.Context, id: string): boolean
```

Whether the popover with this id is open.

### `begin_menu`

```titan
function begin_menu(ui: cui.Context, label: string, icon: string?, variant: cui.ButtonVariant?,
                    placement: cui.Placement?, width: float?, icon_only: boolean): boolean
```

Dropdown menu: a button that opens a menu. Call `end_menu` only when it returns true.

- `label`: Button label.
- `icon`: Button icon.
- `variant`: `cui.BUTTON_*`.
- `placement`: `cui.PLACE_*`.
- `width`: Menu width.
- `icon_only`: An icon button with the label as its tooltip.

Returns: Open (build the items).

### `end_menu`

```titan
function end_menu(ui: cui.Context)
```

Close the menu opened by a `begin_menu` that returned true.

### `menu`

```titan
function menu(ui: cui.Context, label: string, body: function(), icon: string?, variant: cui.ButtonVariant?,
              placement: cui.Placement?, width: float?, icon_only: boolean): boolean
```

Menu around `body` (body runs only while open).

Returns: Open.

### `begin_context_menu`

```titan
function begin_context_menu(ui: cui.Context, id: string): boolean
```

Context menu opening on right click over the previous component.
Call `end_context_menu` only when it returns true.

### `end_context_menu`

```titan
function end_context_menu(ui: cui.Context)
```

Close the context menu opened by a `begin_context_menu` that returned true.

### `context_menu`

```titan
function context_menu(ui: cui.Context, id: string, body: function()): boolean
```

Context menu around `body` (body runs only while open).

Returns: Open.

### `menu_item`

```titan
function menu_item(ui: cui.Context, label: string, icon: string?, shortcut: string?, danger: boolean,
                   disabled: boolean, checked: boolean, font: integer?, text_size: float?): boolean
```

Menu item.

- `label`: Item text.
- `icon`: Leading icon.
- `shortcut`: Shortcut hint at the right edge.
- `danger`: Destructive style.
- `disabled`: Greyed out.
- `checked`: Check mark at the right edge.
- `font`: Label font role.
- `text_size`: Label size in points.

Returns: True when chosen.

### `menu_separator`

```titan
function menu_separator(ui: cui.Context)
```

Separator line in a menu.

### `menu_label`

```titan
function menu_label(ui: cui.Context, text: string)
```

Section label in a menu.

### `tooltip`

```titan
function tooltip(ui: cui.Context, text: string)
```

Tooltip for the previous component.

### `toast`

```titan
function toast(ui: cui.Context, title: string, description: string?, tone: cui.Tone?, duration: float?,
               action: string?, show_timer: boolean): integer
```

Queue a toast.

- `title`: Toast title.
- `description`: Body text.
- `tone`: `cui.TONE_*`.
- `duration`: Seconds, default 4; negative stays until dismissed.
- `action`: Optional action button label.
- `show_timer`: A draining line shows how long the action stays.

Returns: Handle for `toast_action_clicked`/`toast_dismiss`.

### `toast_action_clicked`

```titan
function toast_action_clicked(ui: cui.Context, handle: integer): boolean
```

Whether the toast's action button was pressed before it started closing.

### `toast_dismiss`

```titan
function toast_dismiss(ui: cui.Context, handle: integer)
```

Dismiss a toast.

