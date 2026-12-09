# `cui.overlay`

Dialogs, sheets, popovers, menus, tooltips and toasts.

Conditional scopes (`begin_dialog`, `begin_popover`, `begin_menu`, ...) are ended only when `begin_*` returned true; the closure forms (`dialog { body = ... }`) do that for you.

```titan signature
local overlay = import "cui.overlay"
```

This page is generated from CUI 1.5.0 (`gen/cui-api.json`, `gen/cui-abi.json`) by `tools/gen_cui_bindings.lua`. Every option is an optional named parameter; out-parameters come back as extra results after the C return value. Indexes are 1-based (0 = none) unless a parameter says otherwise.

Each function lists its *wrapper result allocations*: the Titan heap objects the binding creates for its results (returned arrays, strings and result records) and, for the functions without a `ui`, its temporary owned C arrays. They do not include CUI's own frame-arena and widget-state memory, the native storage of open scopes and callbacks, or what your callbacks allocate.

## Records

### `Command`

C struct `overlay.Command`.

```titan signature
record Command
  title: string?
  icon: string?
  group: string?
  shortcut: string?
end
```

C: `cui_command` (`include/cui/cui.h`)

### `TourStep`

A step of `overlay.tour`: a spotlight on one control at a time, with a card beside it that says what the control does.

```titan signature
record TourStep
  target: integer?
  title: string?
  body: string?
  placement: cui.Placement?
end
```

C: `cui_tour_step` (`include/cui/cui.h`)

## Functions

### `command_palette`

Spotlight style command palette.

```titan signature
function command_palette(ui: cui.Context, commands: {Command}, open: boolean?,
                         open_cell: cui.Bool?): (integer, boolean)
```

- `open`: value form
- `open_cell`: persistent `open` (cell form)

Returns: the chosen command (1-based), or `0`; the updated `open`.

C: `cui_command_palette` (`cui.h`). Wrapper result allocations: none.

### `command_palette_query`

The text typed into the palette's search field, or "" while it is closed.

```titan signature
function command_palette_query(ui: cui.Context): string?
```

C: `cui_command_palette_query` (`cui.h`). Wrapper result allocations: the returned string.

### `confirm_popover`

Confirm popover: a small question anchored to the previous component.

```titan signature
function confirm_popover(ui: cui.Context, id: string, title: string?, description: string?, confirm_label: string?,
                         cancel_label: string?, danger: boolean, placement: cui.Placement?): boolean
```

- `title`: the question, in medium weight at the top, e.g. "Delete this file?"
- `description`: A second line of smaller text.
- `confirm_label`: default "Confirm"
- `cancel_label`: default "Cancel"
- `danger`: Drawn in the danger color, for destructive actions.
- `placement`: One of `cui.PLACE_BOTTOM_START`, `cui.PLACE_BOTTOM`, `cui.PLACE_BOTTOM_END`, `cui.PLACE_TOP_START`, `cui.PLACE_TOP`, `cui.PLACE_TOP_END`, `cui.PLACE_RIGHT_START`, `cui.PLACE_LEFT_START`, `cui.PLACE_RIGHT` or `cui.PLACE_LEFT`.

C: `cui_confirm_popover_ex` (`cui.h`). Wrapper result allocations: none.

### `begin_context_menu`

Context menu: opens on right click over the previous component. Call `end_context_menu` only when it returns true.

```titan signature
function begin_context_menu(ui: cui.Context, id: string): boolean
```

C: `cui_context_menu_begin` (`cui.h`). Wrapper result allocations: none.

### `end_context_menu`

Ends the scope opened by `begin_context_menu`.

```titan signature
function end_context_menu(ui: cui.Context)
```

C: `cui_context_menu_end` (`cui.h`). Wrapper result allocations: none.

### `context_menu`

Context menu: opens on right click over the previous component. The closure form of `begin_context_menu`/`end_context_menu`: `body` runs only when the scope opens.

```titan signature
function context_menu(ui: cui.Context, id: string, body: function()): boolean
```

- `body`: builds the scope's content

C: `cui_context_menu_begin` (`cui.h`). Wrapper result allocations: none.

### `begin_dialog`

Modal dialog. Call `end_dialog` only when it returns true.

```titan signature
function begin_dialog(ui: cui.Context, title: string, open: boolean?, open_cell: cui.Bool?, description: string?,
                      width: float?, no_close_button: boolean, persistent: boolean, draggable: boolean,
                      resizable: boolean): (boolean, boolean)
```

- `open`: value form
- `open_cell`: persistent `open` (cell form)
- `description`: A second line of smaller text.
- `width`: default 440
- `no_close_button`: hides the x in the corner (Esc and a click outside still close it unless `persistent`)
- `persistent`: clicking outside or Esc does not close
- `draggable`: the header moves the dialog; it stays inside the window
- `resizable`: the edges and corners resize it, down to a minimum size; the content is clipped when it no longer fits

Returns: the updated `open`.

C: `cui_dialog_begin` (`cui.h`). Wrapper result allocations: none.

### `end_dialog`

Ends the scope opened by `begin_dialog`.

```titan signature
function end_dialog(ui: cui.Context)
```

C: `cui_dialog_end` (`cui.h`). Wrapper result allocations: none.

### `dialog`

Modal dialog. The closure form of `begin_dialog`/`end_dialog`: `body` runs only when the scope opens.

```titan signature
function dialog(ui: cui.Context, title: string, body: function(), open: boolean?, open_cell: cui.Bool?,
                description: string?, width: float?, no_close_button: boolean, persistent: boolean,
                draggable: boolean, resizable: boolean): (boolean, boolean)
```

- `body`: builds the scope's content
- `open`: value form
- `open_cell`: persistent `open` (cell form)
- `description`: A second line of smaller text.
- `width`: default 440
- `no_close_button`: hides the x in the corner (Esc and a click outside still close it unless `persistent`)
- `persistent`: clicking outside or Esc does not close
- `draggable`: the header moves the dialog; it stays inside the window
- `resizable`: the edges and corners resize it, down to a minimum size; the content is clipped when it no longer fits

Returns: the updated `open`.

C: `cui_dialog_begin` (`cui.h`). Wrapper result allocations: none.

### `begin_dialog_footer`

A right-aligned row for dialog actions. Always pair it with `end_dialog_footer`.

```titan signature
function begin_dialog_footer(ui: cui.Context)
```

C: `cui_dialog_footer_begin` (`cui.h`). Wrapper result allocations: none.

### `end_dialog_footer`

Ends the scope opened by `begin_dialog_footer`.

```titan signature
function end_dialog_footer(ui: cui.Context)
```

C: `cui_dialog_footer_end` (`cui.h`). Wrapper result allocations: none.

### `dialog_footer`

A right-aligned row for dialog actions. The closure form of `begin_dialog_footer`/`end_dialog_footer`.

```titan signature
function dialog_footer(ui: cui.Context, body: function())
```

- `body`: builds the scope's content

C: `cui_dialog_footer_begin` (`cui.h`). Wrapper result allocations: none.

### `begin_expandable_card`

Expandable card: a card whose header opens a body with a height spring. Call `end_expandable_card` only when it returns true.

```titan signature
function begin_expandable_card(ui: cui.Context, title: string, open: boolean?, open_cell: cui.Bool?,
                               description: string?, icon: string?, badge: string?,
                               badge_tone: cui.Tone?): (boolean, boolean)
```

- `open`: value form
- `open_cell`: persistent `open` (cell form)
- `description`: A second line of smaller text.
- `icon`: An icon: a `icons.*` constant, or a string from another icon font.
- `badge`: small badge in the header before the chevron, colored by `badge_tone`; `nil` for none
- `badge_tone`: One of `cui.TONE_NEUTRAL`, `cui.TONE_INFO`, `cui.TONE_SUCCESS`, `cui.TONE_WARNING`, `cui.TONE_DANGER`, `cui.TONE_VIOLET`, `cui.TONE_TEAL`, `cui.TONE_ROSE` or `cui.TONE_ACCENT`.

Returns: the updated `open`.

C: `cui_expandable_card_begin` (`cui.h`). Wrapper result allocations: none.

### `end_expandable_card`

Ends the scope opened by `begin_expandable_card`.

```titan signature
function end_expandable_card(ui: cui.Context)
```

C: `cui_expandable_card_end` (`cui.h`). Wrapper result allocations: none.

### `expandable_card`

Expandable card: a card whose header opens a body with a height spring. The closure form of `begin_expandable_card`/`end_expandable_card`: `body` runs only when the scope opens.

```titan signature
function expandable_card(ui: cui.Context, title: string, body: function(), open: boolean?, open_cell: cui.Bool?,
                         description: string?, icon: string?, badge: string?,
                         badge_tone: cui.Tone?): (boolean, boolean)
```

- `body`: builds the scope's content
- `open`: value form
- `open_cell`: persistent `open` (cell form)
- `description`: A second line of smaller text.
- `icon`: An icon: a `icons.*` constant, or a string from another icon font.
- `badge`: small badge in the header before the chevron, colored by `badge_tone`; `nil` for none
- `badge_tone`: One of `cui.TONE_NEUTRAL`, `cui.TONE_INFO`, `cui.TONE_SUCCESS`, `cui.TONE_WARNING`, `cui.TONE_DANGER`, `cui.TONE_VIOLET`, `cui.TONE_TEAL`, `cui.TONE_ROSE` or `cui.TONE_ACCENT`.

Returns: the updated `open`.

C: `cui_expandable_card_begin` (`cui.h`). Wrapper result allocations: none.

### `expandable_text`

Text clamped to a few lines with a fade and Show more / Show less.

```titan signature
function expandable_text(ui: cui.Context, id: string, text: string, lines: integer?, size: float?, color: cui.Color?,
                         fade_to: cui.Color?): boolean
```

- `lines`: lines shown while collapsed, default 3
- `size`: Size in points; 0 uses the component's own.
- `color`: A theme color such as `cui.COLOR_ACCENT`, or `cui.rgb(0x7747ff)`; unset uses the theme's.
- `fade_to`: color the last line fades into; set it to the surface behind the text, default the background

C: `cui_expandable_text_ex` (`cui.h`). Wrapper result allocations: none.

### `begin_hover_card`

Hover card: rich content that appears when the pointer rests on the previous component, and stays while the pointer is over either. Call `end_hover_card` only when it returns true.

```titan signature
function begin_hover_card(ui: cui.Context, id: string, placement: cui.Placement?, width: float?,
                          delay: float?): boolean
```

- `placement`: One of `cui.PLACE_BOTTOM_START`, `cui.PLACE_BOTTOM`, `cui.PLACE_BOTTOM_END`, `cui.PLACE_TOP_START`, `cui.PLACE_TOP`, `cui.PLACE_TOP_END`, `cui.PLACE_RIGHT_START`, `cui.PLACE_LEFT_START`, `cui.PLACE_RIGHT` or `cui.PLACE_LEFT`.
- `width`: Width in points; 0 uses the component's own.
- `delay`: seconds the pointer must rest on the component before the card shows, default 0.45

C: `cui_hover_card_begin` (`cui.h`). Wrapper result allocations: none.

### `end_hover_card`

Ends the scope opened by `begin_hover_card`.

```titan signature
function end_hover_card(ui: cui.Context)
```

C: `cui_hover_card_end` (`cui.h`). Wrapper result allocations: none.

### `hover_card`

Hover card: rich content that appears when the pointer rests on the previous component, and stays while the pointer is over either. The closure form of `begin_hover_card`/`end_hover_card`: `body` runs only when the scope opens.

```titan signature
function hover_card(ui: cui.Context, id: string, body: function(), placement: cui.Placement?, width: float?,
                    delay: float?): boolean
```

- `body`: builds the scope's content
- `placement`: One of `cui.PLACE_BOTTOM_START`, `cui.PLACE_BOTTOM`, `cui.PLACE_BOTTOM_END`, `cui.PLACE_TOP_START`, `cui.PLACE_TOP`, `cui.PLACE_TOP_END`, `cui.PLACE_RIGHT_START`, `cui.PLACE_LEFT_START`, `cui.PLACE_RIGHT` or `cui.PLACE_LEFT`.
- `width`: Width in points; 0 uses the component's own.
- `delay`: seconds the pointer must rest on the component before the card shows, default 0.45

C: `cui_hover_card_begin` (`cui.h`). Wrapper result allocations: none.

### `begin_menu`

Dropdown menu: a button that opens a menu. Call `end_menu` only when it returns true.

```titan signature
function begin_menu(ui: cui.Context, label: string, icon: string?, variant: cui.ButtonVariant?,
                    placement: cui.Placement?, width: float?, icon_only: boolean): boolean
```

- `icon`: An icon: a `icons.*` constant, or a string from another icon font.
- `variant`: One of `cui.BUTTON_DEFAULT`, `cui.BUTTON_SECONDARY`, `cui.BUTTON_PRIMARY`, `cui.BUTTON_OUTLINE`, `cui.BUTTON_GHOST`, `cui.BUTTON_DANGER` or `cui.BUTTON_LINK`.
- `placement`: One of `cui.PLACE_BOTTOM_START`, `cui.PLACE_BOTTOM`, `cui.PLACE_BOTTOM_END`, `cui.PLACE_TOP_START`, `cui.PLACE_TOP`, `cui.PLACE_TOP_END`, `cui.PLACE_RIGHT_START`, `cui.PLACE_LEFT_START`, `cui.PLACE_RIGHT` or `cui.PLACE_LEFT`.
- `width`: Width in points; 0 uses the component's own.
- `icon_only`: an icon button (the ellipsis unless `icon` is set) with the label as its tooltip

C: `cui_menu_begin` (`cui.h`). Wrapper result allocations: none.

### `end_menu`

Ends the scope opened by `begin_menu`.

```titan signature
function end_menu(ui: cui.Context)
```

C: `cui_menu_end` (`cui.h`). Wrapper result allocations: none.

### `menu`

Dropdown menu: a button that opens a menu. The closure form of `begin_menu`/`end_menu`: `body` runs only when the scope opens.

```titan signature
function menu(ui: cui.Context, label: string, body: function(), icon: string?, variant: cui.ButtonVariant?,
              placement: cui.Placement?, width: float?, icon_only: boolean): boolean
```

- `body`: builds the scope's content
- `icon`: An icon: a `icons.*` constant, or a string from another icon font.
- `variant`: One of `cui.BUTTON_DEFAULT`, `cui.BUTTON_SECONDARY`, `cui.BUTTON_PRIMARY`, `cui.BUTTON_OUTLINE`, `cui.BUTTON_GHOST`, `cui.BUTTON_DANGER` or `cui.BUTTON_LINK`.
- `placement`: One of `cui.PLACE_BOTTOM_START`, `cui.PLACE_BOTTOM`, `cui.PLACE_BOTTOM_END`, `cui.PLACE_TOP_START`, `cui.PLACE_TOP`, `cui.PLACE_TOP_END`, `cui.PLACE_RIGHT_START`, `cui.PLACE_LEFT_START`, `cui.PLACE_RIGHT` or `cui.PLACE_LEFT`.
- `width`: Width in points; 0 uses the component's own.
- `icon_only`: an icon button (the ellipsis unless `icon` is set) with the label as its tooltip

C: `cui_menu_begin` (`cui.h`). Wrapper result allocations: none.

### `menu_item`

CUI component.

```titan signature
function menu_item(ui: cui.Context, label: string, icon: string?, shortcut: string?, danger: boolean,
                   disabled: boolean, checked: boolean, font: integer?, text_size: float?): boolean
```

- `icon`: An icon: a `icons.*` constant, or a string from another icon font.
- `shortcut`: The shortcut shown beside it, as text such as `"Ctrl N"`.
- `danger`: Drawn in the danger color, for destructive actions.
- `disabled`: Greyed out, and takes no input.
- `checked`: a check mark at the right edge of the item
- `font`: the label's font, default cui.FONT_BODY: a style menu shows each style in its own
- `text_size`: the label's size in points, default the body size; the item grows to fit it

C: `cui_menu_item_ex` (`cui.h`). Wrapper result allocations: none.

### `menu_label`

CUI component.

```titan signature
function menu_label(ui: cui.Context, text: string)
```

C: `cui_menu_label` (`cui.h`). Wrapper result allocations: none.

### `menu_separator`

CUI component.

```titan signature
function menu_separator(ui: cui.Context)
```

C: `cui_menu_separator` (`cui.h`). Wrapper result allocations: none.

### `begin_popover`

Popover anchored to the previous component. Call `end_popover` only when it returns true.

```titan signature
function begin_popover(ui: cui.Context, id: string, placement: cui.Placement?, width: float?, pad: float?,
                       gap: float?): boolean
```

- `placement`: One of `cui.PLACE_BOTTOM_START`, `cui.PLACE_BOTTOM`, `cui.PLACE_BOTTOM_END`, `cui.PLACE_TOP_START`, `cui.PLACE_TOP`, `cui.PLACE_TOP_END`, `cui.PLACE_RIGHT_START`, `cui.PLACE_LEFT_START`, `cui.PLACE_RIGHT` or `cui.PLACE_LEFT`.
- `width`: Width in points; 0 uses the component's own.
- `pad`: Padding inside, in points.
- `gap`: Space between the items, in points.

C: `cui_popover_begin` (`cui.h`). Wrapper result allocations: none.

### `end_popover`

Ends the scope opened by `begin_popover`.

```titan signature
function end_popover(ui: cui.Context)
```

C: `cui_popover_end` (`cui.h`). Wrapper result allocations: none.

### `popover`

Popover anchored to the previous component. The closure form of `begin_popover`/`end_popover`: `body` runs only when the scope opens.

```titan signature
function popover(ui: cui.Context, id: string, body: function(), placement: cui.Placement?, width: float?, pad: float?,
                 gap: float?): boolean
```

- `body`: builds the scope's content
- `placement`: One of `cui.PLACE_BOTTOM_START`, `cui.PLACE_BOTTOM`, `cui.PLACE_BOTTOM_END`, `cui.PLACE_TOP_START`, `cui.PLACE_TOP`, `cui.PLACE_TOP_END`, `cui.PLACE_RIGHT_START`, `cui.PLACE_LEFT_START`, `cui.PLACE_RIGHT` or `cui.PLACE_LEFT`.
- `width`: Width in points; 0 uses the component's own.
- `pad`: Padding inside, in points.
- `gap`: Space between the items, in points.

C: `cui_popover_begin` (`cui.h`). Wrapper result allocations: none.

### `popover_close`

CUI component.

```titan signature
function popover_close(ui: cui.Context, id: string)
```

C: `cui_popover_close` (`cui.h`). Wrapper result allocations: none.

### `popover_is_open`

CUI component.

```titan signature
function popover_is_open(ui: cui.Context, id: string): boolean
```

C: `cui_popover_is_open` (`cui.h`). Wrapper result allocations: none.

### `popover_open`

Open, close, toggle or read a popover by the id it began with, from its id scope.

```titan signature
function popover_open(ui: cui.Context, id: string)
```

C: `cui_popover_open` (`cui.h`). Wrapper result allocations: none.

### `popover_toggle`

CUI component.

```titan signature
function popover_toggle(ui: cui.Context, id: string)
```

C: `cui_popover_toggle` (`cui.h`). Wrapper result allocations: none.

### `begin_sheet`

Call `end_sheet` only when it returns true.

```titan signature
function begin_sheet(ui: cui.Context, title: string, open: boolean?, open_cell: cui.Bool?, side: cui.Side?,
                     size: float?, description: string?): (boolean, boolean)
```

- `open`: value form
- `open_cell`: persistent `open` (cell form)
- `side`: One of `cui.SIDE_RIGHT`, `cui.SIDE_LEFT`, `cui.SIDE_BOTTOM` or `cui.SIDE_TOP`.
- `size`: Size in points; 0 uses the component's own.
- `description`: A second line of smaller text.

Returns: the updated `open`.

C: `cui_sheet_begin` (`cui.h`). Wrapper result allocations: none.

### `end_sheet`

Ends the scope opened by `begin_sheet`.

```titan signature
function end_sheet(ui: cui.Context)
```

C: `cui_sheet_end` (`cui.h`). Wrapper result allocations: none.

### `sheet`

The closure form of `begin_sheet`/`end_sheet`: `body` runs only when the scope opens.

```titan signature
function sheet(ui: cui.Context, title: string, body: function(), open: boolean?, open_cell: cui.Bool?,
               side: cui.Side?, size: float?, description: string?): (boolean, boolean)
```

- `body`: builds the scope's content
- `open`: value form
- `open_cell`: persistent `open` (cell form)
- `side`: One of `cui.SIDE_RIGHT`, `cui.SIDE_LEFT`, `cui.SIDE_BOTTOM` or `cui.SIDE_TOP`.
- `size`: Size in points; 0 uses the component's own.
- `description`: A second line of smaller text.

Returns: the updated `open`.

C: `cui_sheet_begin` (`cui.h`). Wrapper result allocations: none.

### `toast`

Queue a toast.

```titan signature
function toast(ui: cui.Context, title: string, description: string?, tone: cui.Tone?, duration: float?,
               action: string?, show_timer: boolean): integer
```

- `description`: A second line of smaller text.
- `tone`: One of `cui.TONE_NEUTRAL`, `cui.TONE_INFO`, `cui.TONE_SUCCESS`, `cui.TONE_WARNING`, `cui.TONE_DANGER`, `cui.TONE_VIOLET`, `cui.TONE_TEAL`, `cui.TONE_ROSE` or `cui.TONE_ACCENT`.
- `duration`: seconds, default 4; negative = until dismissed
- `action`: optional action button label
- `show_timer`: a draining line shows how long the action stays (undo)

C: `cui_toast_ex` (`cui.h`). Wrapper result allocations: none.

### `toast_action_clicked`

CUI component.

```titan signature
function toast_action_clicked(ui: cui.Context, handle: integer): boolean
```

C: `cui_toast_action_clicked` (`cui.h`). Wrapper result allocations: none.

### `toast_dismiss`

CUI component.

```titan signature
function toast_dismiss(ui: cui.Context, handle: integer)
```

C: `cui_toast_dismiss` (`cui.h`). Wrapper result allocations: none.

### `tooltip`

Tooltip for the previous component.

```titan signature
function tooltip(ui: cui.Context, text: string)
```

C: `cui_tooltip` (`cui.h`). Wrapper result allocations: none.

### `tour`

What happened this frame: one of cui.TOUR_*.

```titan signature
function tour(ui: cui.Context, id: string, steps: {TourStep}, step: integer?, width: float?, padding: float?,
              block_target: boolean, next_label: string?, back_label: string?, done_label: string?,
              count_format: string?): (integer, integer)
```

- `step`: 1-based, `0` for none
- `width`: the card, default 300
- `padding`: room around the target inside the spotlight, default 6
- `block_target`: the spotlighted control ignores the pointer too
- `next_label`: default "Next", "Back", "Done"
- `back_label`: default "Next", "Back", "Done"
- `done_label`: default "Next", "Back", "Done"
- `count_format`: the step count, default "%d of %d" (step, then total)

Returns: the updated `step` (1-based, `0` for none).

C: `cui_tour_ex` (`cui.h`). Wrapper result allocations: none.

### `begin_veil`

Veil: covers what is built inside it (a picture, a secret such as an API key, a spoiler) with a slowly moving dither in muted tones that keeps its space. Always pair it with `end_veil`.

```titan signature
function begin_veil(ui: cui.Context, id: string, revealed: boolean?, revealed_cell: cui.Bool?, label: string?,
                    hint: string?, toggle: boolean, radius: float?, color: cui.Color?,
                    width: cui.Size?): (boolean, boolean)
```

- `revealed`: value form
- `revealed_cell`: persistent `revealed` (cell form)
- `label`: a line in the middle of the veil, e.g. "Sensitive image"; `nil` for none
- `hint`: a smaller line under it, e.g. "Click to show"
- `toggle`: a click on the revealed content covers it again
- `radius`: corners of the veil, default 0
- `color`: the veil's ground, default the muted surface; its dots are a step toward the text color
- `width`: default: the content's width

Returns: the updated `revealed`.

C: `cui_veil_begin_ex` (`cui.h`). Wrapper result allocations: none.

### `end_veil`

Ends the scope opened by `begin_veil`.

```titan signature
function end_veil(ui: cui.Context)
```

C: `cui_veil_end` (`cui.h`). Wrapper result allocations: none.

### `veil`

Veil: covers what is built inside it (a picture, a secret such as an API key, a spoiler) with a slowly moving dither in muted tones that keeps its space. The closure form of `begin_veil`/`end_veil`.

```titan signature
function veil(ui: cui.Context, id: string, body: function(), revealed: boolean?, revealed_cell: cui.Bool?,
              label: string?, hint: string?, toggle: boolean, radius: float?, color: cui.Color?,
              width: cui.Size?): (boolean, boolean)
```

- `body`: builds the scope's content
- `revealed`: value form
- `revealed_cell`: persistent `revealed` (cell form)
- `label`: a line in the middle of the veil, e.g. "Sensitive image"; `nil` for none
- `hint`: a smaller line under it, e.g. "Click to show"
- `toggle`: a click on the revealed content covers it again
- `radius`: corners of the veil, default 0
- `color`: the veil's ground, default the muted surface; its dots are a step toward the text color
- `width`: default: the content's width

Returns: the updated `revealed`.

C: `cui_veil_begin_ex` (`cui.h`). Wrapper result allocations: none.
