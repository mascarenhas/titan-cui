# `cui.controls` reference

Text, buttons, selection controls and feedback (the Phase 1 slice of the generated module). Out-parameters come back as extra return values: `local changed, on = controls.checkbox(ui, "Done", task.done)`.

```titan
local controls = import "cui.controls"
```

## Declarations

### `heading`

```titan
function heading(ui: cui.Context, text: string, level: integer)
```

Heading.

- `text`: Heading text.
- `level`: 1..4.

### `text`

```titan
function text(ui: cui.Context, text: string, font: integer?, size: float?, color: cui.Color?, align: cui.TextAlign?,
              nowrap: boolean, tabular: boolean, selectable: boolean, width: cui.Size?, line_height: float?,
              direction: cui.Direction?)
```

Text with optional font, size, color, alignment, and wrapping.

- `text`: Text.
- `font`: Font role, default `cui.FONT_BODY`.
- `size`: Size in points, default the theme body size.
- `color`: Default foreground.
- `align`: `cui.TEXT_*` alignment.
- `nowrap`: Single line, ellipsis when it does not fit.
- `tabular`: Tabular numbers.
- `selectable`: Reserved by CUI.
- `width`: Width of the text box.
- `line_height`: Line height multiplier, default 1.45.
- `direction`: `cui.DIRECTION_*`, inherited by default.

### `label`

```titan
function label(ui: cui.Context, text: string)
```

Medium-weight label.

### `secondary`

```titan
function secondary(ui: cui.Context, text: string)
```

Text in the secondary color.

### `muted`

```titan
function muted(ui: cui.Context, text: string)
```

Small, muted text.

### `code`

```titan
function code(ui: cui.Context, text: string)
```

Inline code.

### `kbd`

```titan
function kbd(ui: cui.Context, keys: string)
```

Keyboard keycap, e.g. "Ctrl K".

### `link`

```titan
function link(ui: cui.Context, text: string): boolean
```

Link text.

Returns: True when clicked.

### `icon`

```titan
function icon(ui: cui.Context, icon: string, size: float, color: cui.Color)
```

An icon glyph (`cui.icons.*`).

- `icon`: Icon string.
- `size`: Size in points.
- `color`: Icon color.

### `button`

```titan
function button(ui: cui.Context, label: string, variant: cui.ButtonVariant?, size: cui.ControlSize?, icon: string?,
                icon_right: string?, disabled: boolean, loading: boolean, full_width: boolean, selected: boolean,
                tooltip: string?, shortcut: string?, width: cui.Size?, color: cui.Color?): boolean
```

Button.

- `label`: Button text.
- `variant`: `cui.BUTTON_*`.
- `size`: `cui.SIZE_MD` (default), `cui.SIZE_SM`, or `cui.SIZE_LG`.
- `icon`: Leading icon, e.g. `icons.PLUS`.
- `icon_right`: Trailing icon.
- `disabled`: Greyed out, takes no input.
- `loading`: Spinner, ignores clicks.
- `full_width`: Stretch to the width of the parent.
- `selected`: Toggled look.
- `tooltip`: Tooltip text.
- `shortcut`: Shown as a hint in the tooltip, e.g. "Ctrl S".
- `width`: Button width.
- `color`: Text and icon color.

Returns: True when clicked.

### `icon_button`

```titan
function icon_button(ui: cui.Context, icon: string, variant: cui.ButtonVariant?, size: cui.ControlSize?,
                     icon_right: string?, disabled: boolean, loading: boolean, full_width: boolean,
                     selected: boolean, tooltip: string?, shortcut: string?, width: cui.Size?,
                     color: cui.Color?): boolean
```

Square or round button showing only an icon; give it a tooltip so it has a name.
(`cui_button_opts.icon` is suppressed: the positional `icon` wins, design §6.2a.)

- `icon`: Icon string, e.g. `icons.TRASH_2`.

Returns: True when clicked.

### `segmented`

```titan
function segmented(ui: cui.Context, id: string, items: {string}, index: integer?, size: cui.ControlSize?,
                   full_width: boolean, icons: {string}?): (boolean, integer)
```

Segmented control: a row of options with a gliding highlight.

- `id`: Identity.
- `items`: Option labels.
- `index`: Selected option, 1-based (0 = none).
- `size`: Control size.
- `full_width`: Stretch to the parent.
- `icons`: One icon per item (`""` for none).

Returns: Changed, and the selected index (1-based, 0 = none).

### `checkbox`

```titan
function checkbox(ui: cui.Context, label: string, value: boolean?, value_cell: cui.Bool?, description: string?,
                  disabled: boolean, indeterminate: boolean): (boolean, boolean)
```

Checkbox.

- `label`: Label text.
- `value`: Current value (value form).
- `value_cell`: Persistent value (cell form).
- `description`: Helper text under the label.
- `disabled`: Greyed out, takes no input.
- `indeterminate`: Mixed state.

Returns: Changed, and the value after this frame.

### `switch`

```titan
function switch(ui: cui.Context, label: string, value: boolean?, value_cell: cui.Bool?, description: string?,
                disabled: boolean, indeterminate: boolean): (boolean, boolean)
```

Switch.

- `label`: Label text.
- `value`: Current value (value form).
- `value_cell`: Persistent value (cell form).
- `description`: Helper text under the label.
- `disabled`: Greyed out, takes no input.
- `indeterminate`: Mixed state.

Returns: Changed, and the value after this frame.

### `slider`

```titan
function slider(ui: cui.Context, label: string, min: float, max: float, value: float?, value_cell: cui.Float?,
                step: float?, show_value: boolean, format: string?, disabled: boolean,
                width: cui.Size?): (boolean, float)
```

Elastic slider: the track stretches like rubber when dragged past its ends.

- `label`: Label text.
- `min`: Minimum.
- `max`: Maximum.
- `value`: Current value (value form).
- `value_cell`: Persistent value (cell form).
- `step`: 0 = continuous.
- `show_value`: Show the value in the header.
- `format`: printf format for one double, default "%.0f".
- `disabled`: Greyed out, takes no input.
- `width`: Slider width.

Returns: Changed, and the value after this frame.

### `progress`

```titan
function progress(ui: cui.Context, value: float, indeterminate: boolean, tone: cui.Tone?, height: float?,
                  label: string?, show_value: boolean, width: cui.Size?, dither: boolean)
```

Progress bar.

- `value`: 0..1.
- `indeterminate`: A segment travels the track.
- `tone`: `cui.TONE_*`.
- `height`: Points, default 6.
- `label`: A row above the bar with this name.
- `show_value`: A whole percentage at the end of the label row.
- `width`: Bar width.
- `dither`: Drawn in dots.

### `spinner`

```titan
function spinner(ui: cui.Context, size: float, style: cui.SpinnerStyle?, color: cui.Color?, track: cui.Color?)
```

Spinner: says that something is happening, for as long as you call it.

- `size`: Height in points (20 when 0).
- `style`: `cui.SPINNER_*`.
- `color`: Spinner color.
- `track`: Base color of dotted styles.

### `badge`

```titan
function badge(ui: cui.Context, text: string, tone: cui.Tone?, dot: boolean, solid: boolean, icon: string?,
               size: cui.ControlSize?)
```

Badge.

- `text`: Badge text.
- `tone`: `cui.TONE_*`.
- `dot`: A small dot before the text.
- `solid`: Filled with the tone's color.
- `icon`: Leading icon.
- `size`: Control size.

### `alert`

```titan
function alert(ui: cui.Context, title: string, description: string?, tone: cui.Tone?, icon: string?,
               dismissible: boolean): boolean
```

Inline alert.

- `title`: Alert title.
- `description`: Body text.
- `tone`: `cui.TONE_*`.
- `icon`: Leading icon.
- `dismissible`: Show a close button.

Returns: False once dismissed.

