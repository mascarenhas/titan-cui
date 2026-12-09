# `cui.controls`

Basics, actions, selection and feedback components.

Text, buttons, toggles, chips, badges, alerts, progress and loading indicators, plus the action widgets (confirm, hold, split buttons, toolbars of choices). Every option field is an optional named parameter; out-parameters come back as extra results.

```titan signature
local controls = import "cui.controls"
```

This page is generated from CUI 1.5.0 (`gen/cui-api.json`, `gen/cui-abi.json`) by `tools/gen_cui_bindings.lua`. Every option is an optional named parameter; out-parameters come back as extra results after the C return value. Indexes are 1-based (0 = none) unless a parameter says otherwise.

Each function lists its *wrapper result allocations*: the Titan heap objects the binding creates for its results (returned arrays, strings and result records) and, for the functions without a `ui`, its temporary owned C arrays. They do not include CUI's own frame-arena and widget-state memory, the native storage of open scopes and callbacks, or what your callbacks allocate.

## Records

### `Aspect`

Aspect ratio picker: each choice drawn as a rectangle of its own proportions with its ratio under it, and an optional dashed "Custom". The value at the right of the label is the size in pixels. Tab reaches the choices, Left and Right move between them.

```titan signature
record Aspect
  w: integer?
  h: integer?
  label: string?
end
```

C: `cui_aspect` (`include/cui/cui.h`)

### `CheckStep`

A step of `controls.checklist`, an onboarding card with progress and steps. The first open step shows its description and action. Clicking a step's circle toggles done.

```titan signature
record CheckStep
  title: string?
  description: string?
  action: string?
  done: boolean
end
```

C: `cui_check_step` (`include/cui/cui.h`)

### `Choice`

Radio cards: larger selectable cards for choices that need a description (plans, templates).

```titan signature
record Choice
  title: string?
  description: string?
  icon: string?
  badge: string?
end
```

C: `cui_choice` (`include/cui/cui.h`)

### `MeterPart`

A part of `controls.pattern_meter`, a stacked usage bar (storage, budgets, quotas) whose parts differ in color and in the density of their dots, so it still reads in grayscale, in print and without telling hues apart.

```titan signature
record MeterPart
  name: string?
  value: float?
  color: cui.Color?
  density: float?
end
```

C: `cui_meter_part` (`include/cui/cui.h`)

### `Reaction`

A pill of `controls.reactions`: an icon with a count. Clicking toggles `active` and adjusts the count.

```titan signature
record Reaction
  icon: string?
  count: integer
  active: boolean
end
```

C: `cui_reaction` (`include/cui/cui.h`)

### `SpeedAction`

An action of `controls.speed_dial`, a round floating action button that fans out related actions.

```titan signature
record SpeedAction
  icon: string?
  label: string?
end
```

C: `cui_speed_action` (`include/cui/cui.h`)

### `SwipeAction`

An action of `controls.swipe_item`: drag a row sideways (or swipe on a trackpad) to reveal actions behind it. A long swipe triggers the first action.

```titan signature
record SwipeAction
  icon: string?
  label: string?
  tone: cui.Tone?
end
```

C: `cui_swipe_action` (`include/cui/cui.h`)

## Functions

### `alert`

Inline alert.

```titan signature
function alert(ui: cui.Context, title: string, description: string?, tone: cui.Tone?, icon: string?,
               dismissible: boolean): boolean
```

- `description`: A second line of smaller text.
- `tone`: One of `cui.TONE_NEUTRAL`, `cui.TONE_INFO`, `cui.TONE_SUCCESS`, `cui.TONE_WARNING`, `cui.TONE_DANGER`, `cui.TONE_VIOLET`, `cui.TONE_TEAL`, `cui.TONE_ROSE` or `cui.TONE_ACCENT`.
- `icon`: An icon: a `icons.*` constant, or a string from another icon font.
- `dismissible`: Shows a close button.

C: `cui_alert_ex` (`cui.h`). Wrapper result allocations: none.

### `aspect_picker`

Aspect ratio picker: each choice drawn as a rectangle of its own proportions with its ratio under it, and an optional dashed "Custom".

```titan signature
function aspect_picker(ui: cui.Context, label: string, index: integer?, ratios: {Aspect}?, custom: boolean,
                       custom_label: string?, base: integer?, value: string?, plain: boolean): (boolean, integer)
```

- `index`: 1-based, `0` for none
- `ratios`: your choices; omitted: 1:1, 4:5, 3:2, 16:9, 9:16 and 21:9
- `custom`: adds a "Custom" choice after a divider; `index` == the count of choices selects it
- `custom_label`: default "Custom"
- `base`: the short side in pixels, for the size at the right of the label; default 1080, negative hides the size
- `value`: text at the right of the label instead of the size
- `plain`: 

Returns: the updated `index` (1-based, `0` for none).

C: `cui_aspect_picker_ex` (`cui.h`). Wrapper result allocations: none.

### `avatar`

CUI component.

```titan signature
function avatar(ui: cui.Context, name: string, size: float?, image: draw.Image?, status: string?, square: boolean)
```

- `size`: Size in points; 0 uses the component's own.
- `image`: picture to show instead of the initials of the name
- `status`: a dot at the bottom right: "online" green, "busy" red, "away" amber, anything else gray
- `square`: rounded square instead of a circle

C: `cui_avatar_ex` (`cui.h`). Wrapper result allocations: none.

### `avatar_group`

CUI component.

```titan signature
function avatar_group(ui: cui.Context, names: {string}, max_visible: integer, size: float)
```

C: `cui_avatar_group` (`cui.h`). Wrapper result allocations: none.

### `badge`

CUI component.

```titan signature
function badge(ui: cui.Context, text: string, tone: cui.Tone?, dot: boolean, solid: boolean, icon: string?,
               size: cui.ControlSize?)
```

- `tone`: One of `cui.TONE_NEUTRAL`, `cui.TONE_INFO`, `cui.TONE_SUCCESS`, `cui.TONE_WARNING`, `cui.TONE_DANGER`, `cui.TONE_VIOLET`, `cui.TONE_TEAL`, `cui.TONE_ROSE` or `cui.TONE_ACCENT`.
- `dot`: a small dot before the text, in the tone's color
- `solid`: filled with the tone's color instead of a light tint of it
- `icon`: An icon: a `icons.*` constant, or a string from another icon font.
- `size`: One of `cui.SIZE_MD`, `cui.SIZE_SM` or `cui.SIZE_LG`.

C: `cui_badge_ex` (`cui.h`). Wrapper result allocations: none.

### `banner`

Announcement banner across the top of a view.

```titan signature
function banner(ui: cui.Context, text: string, open: boolean?, open_cell: cui.Bool?, tone: cui.Tone?, icon: string?,
                action: string?, dismissible: boolean): (boolean, boolean)
```

- `open`: value form
- `open_cell`: persistent `open` (cell form)
- `tone`: One of `cui.TONE_NEUTRAL`, `cui.TONE_INFO`, `cui.TONE_SUCCESS`, `cui.TONE_WARNING`, `cui.TONE_DANGER`, `cui.TONE_VIOLET`, `cui.TONE_TEAL`, `cui.TONE_ROSE` or `cui.TONE_ACCENT`.
- `icon`: An icon: a `icons.*` constant, or a string from another icon font.
- `action`: label of a button in the banner; the call returns true when it is clicked
- `dismissible`: Shows a close button.

Returns: the updated `open`.

C: `cui_banner_ex` (`cui.h`). Wrapper result allocations: none.

### `button`

CUI component.

```titan signature
function button(ui: cui.Context, label: string, variant: cui.ButtonVariant?, size: cui.ControlSize?, icon: string?,
                icon_right: string?, disabled: boolean, loading: boolean, full_width: boolean, selected: boolean,
                tooltip: string?, shortcut: string?, width: cui.Size?, color: cui.Color?): boolean
```

- `variant`: One of `cui.BUTTON_DEFAULT`, `cui.BUTTON_SECONDARY`, `cui.BUTTON_PRIMARY`, `cui.BUTTON_OUTLINE`, `cui.BUTTON_GHOST`, `cui.BUTTON_DANGER` or `cui.BUTTON_LINK`.
- `size`: One of `cui.SIZE_MD`, `cui.SIZE_SM` or `cui.SIZE_LG`.
- `icon`: leading icon, e.g. icons.PLUS
- `icon_right`: trailing icon
- `disabled`: Greyed out, and takes no input.
- `loading`: spinner, ignores clicks
- `full_width`: Stretches to the width of its container.
- `selected`: toggled look
- `tooltip`: Text shown when the pointer rests on it.
- `shortcut`: shown as a hint in the tooltip, e.g. "Ctrl S"
- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `color`: text and icon color, e.g. cui.COLOR_ACCENT for a toggled icon

C: `cui_button_ex` (`cui.h`). Wrapper result allocations: none.

### `begin_button_group`

Connected buttons. Always pair it with `end_button_group`.

```titan signature
function begin_button_group(ui: cui.Context)
```

C: `cui_button_group_begin` (`cui.h`). Wrapper result allocations: none.

### `end_button_group`

Ends the scope opened by `begin_button_group`.

```titan signature
function end_button_group(ui: cui.Context)
```

C: `cui_button_group_end` (`cui.h`). Wrapper result allocations: none.

### `button_group`

Connected buttons. The closure form of `begin_button_group`/`end_button_group`.

```titan signature
function button_group(ui: cui.Context, body: function())
```

- `body`: builds the scope's content

C: `cui_button_group_begin` (`cui.h`). Wrapper result allocations: none.

### `checkbox`

CUI component.

```titan signature
function checkbox(ui: cui.Context, label: string, value: boolean?, value_cell: cui.Bool?, description: string?,
                  disabled: boolean, indeterminate: boolean): (boolean, boolean)
```

- `value`: value form
- `value_cell`: persistent `value` (cell form)
- `description`: A second line of smaller text.
- `disabled`: Greyed out, and takes no input.
- `indeterminate`: An animation with no amount, for work of unknown length.

Returns: the updated `value`.

C: `cui_checkbox_ex` (`cui.h`). Wrapper result allocations: none.

### `checklist`

CUI component.

```titan signature
function checklist(ui: cui.Context, id: string, steps: {CheckStep}, title: string?, description: string?): integer
```

- `steps`: edited in place
- `title`: heading of the card, default "Get started"
- `description`: A second line of smaller text.

Returns: the step whose action button was clicked (1-based), or `0`.

C: `cui_checklist_ex` (`cui.h`). Wrapper result allocations: none.

### `chip`

CUI component.

```titan signature
function chip(ui: cui.Context, label: string, selected: boolean?, selected_cell: cui.Bool?, icon: string?,
              disabled: boolean): (boolean, boolean)
```

- `selected`: value form
- `selected_cell`: persistent `selected` (cell form)
- `icon`: An icon: a `icons.*` constant, or a string from another icon font.
- `disabled`: Greyed out, and takes no input.

Returns: the updated `selected`.

C: `cui_chip_ex` (`cui.h`). Wrapper result allocations: none.

### `code`

inline code

```titan signature
function code(ui: cui.Context, text: string)
```

C: `cui_code` (`cui.h`). Wrapper result allocations: none.

### `confirm_button`

Two step destructive button: the first click morphs it into a confirm state with a countdown, the second click confirms.

```titan signature
function confirm_button(ui: cui.Context, label: string, confirm_label: string?, icon: string?,
                        variant: cui.ButtonVariant?, size: cui.ControlSize?, timeout: float?): boolean
```

- `confirm_label`: default "Click to confirm"
- `icon`: An icon: a `icons.*` constant, or a string from another icon font.
- `variant`: resting look, default secondary
- `size`: One of `cui.SIZE_MD`, `cui.SIZE_SM` or `cui.SIZE_LG`.
- `timeout`: seconds before it disarms, default 3

C: `cui_confirm_button_ex` (`cui.h`). Wrapper result allocations: none.

### `copy_button`

Icon button that copies text to the clipboard and confirms with a check.

```titan signature
function copy_button(ui: cui.Context, id: string, text: string): boolean
```

C: `cui_copy_button` (`cui.h`). Wrapper result allocations: none.

### `countdown`

Countdown: days, hours, minutes and seconds as tiles whose digits roll.

```titan signature
function countdown(ui: cui.Context, id: string, seconds_left: float, hide_days: boolean, compact: boolean)
```

- `hide_days`: no days tile; the hours tile counts the days in (49 hours, not 2 days and 1 hour)
- `compact`: small tiles joined by colons, without the unit names under them

C: `cui_countdown_ex` (`cui.h`). Wrapper result allocations: none.

### `empty_state`

Empty state.

```titan signature
function empty_state(ui: cui.Context, title: string, icon: string?, description: string?, action: string?): boolean
```

- `icon`: An icon: a `icons.*` constant, or a string from another icon font.
- `description`: A second line of smaller text.
- `action`: label of a button under the text; the call returns true when it is clicked

C: `cui_empty_state_ex` (`cui.h`). Wrapper result allocations: none.

### `gauge`

CUI component.

```titan signature
function gauge(ui: cui.Context, label: string, value: float, size: float)
```

C: `cui_gauge` (`cui.h`). Wrapper result allocations: none.

### `gradient_slider`

CUI component.

```titan signature
function gradient_slider(ui: cui.Context, label: string, min: float, max: float, value: float?,
                         value_cell: cui.Float?, track: cui.GradientTrack?, stops: {cui.GradientStop}?,
                         color: cui.Color?, step: float?, format: string?, value_text: string?, swatch: boolean,
                         tool: string?, tool_tooltip: string?, tool_on: boolean, plain: boolean,
                         disabled: boolean): (integer, float, cui.Color)
```

- `value`: value form
- `value_cell`: persistent `value` (cell form)
- `track`: the built-in track, default the hue wheel; ignored when `stops` is set
- `stops`: your own track, positions 0..1
- `color`: cui.GRADIENT_OPACITY: the color it fades in; unset: the accent
- `step`: snap to multiples of step from min; 0 = continuous
- `format`: printf format for the value; default "%.0f°" for hue, "%.0f K" for temperature, a percent of the range for opacity, "%.0f" for stops
- `value_text`: text at the right of the label instead of the formatted value
- `swatch`: a dot in the color under the thumb after the track
- `tool`: icon of a button after the track, e.g. a picker; a click returns cui.WELL_ACTION
- `tool_tooltip`: names the tool button
- `tool_on`: shows the tool button pressed, e.g. while picking
- `plain`: no well around it
- `disabled`: Greyed out, and takes no input.

Returns: the updated `value`; `color_out`, receives the color under the thumb.

C: `cui_gradient_slider_ex` (`cui.h`). Wrapper result allocations: none.

### `heading`

1..4

```titan signature
function heading(ui: cui.Context, text: string, level: integer)
```

C: `cui_heading` (`cui.h`). Wrapper result allocations: none.

### `hold_button`

Hold to confirm: a destructive action that fills while held and fires when full.

```titan signature
function hold_button(ui: cui.Context, label: string, duration: float?, icon: string?,
                     variant: cui.ButtonVariant?): boolean
```

- `duration`: seconds the button must be held before it fires, default 1.2
- `icon`: An icon: a `icons.*` constant, or a string from another icon font.
- `variant`: One of `cui.BUTTON_DEFAULT`, `cui.BUTTON_SECONDARY`, `cui.BUTTON_PRIMARY`, `cui.BUTTON_OUTLINE`, `cui.BUTTON_GHOST`, `cui.BUTTON_DANGER` or `cui.BUTTON_LINK`.

C: `cui_hold_button_ex` (`cui.h`). Wrapper result allocations: none.

### `icon`

CUI component.

```titan signature
function icon(ui: cui.Context, icon: string, size: float, color: cui.Color)
```

C: `cui_icon` (`cui.h`). Wrapper result allocations: none.

### `icon_button`

Square/round button with only an icon.

```titan signature
function icon_button(ui: cui.Context, icon: string, variant: cui.ButtonVariant?, size: cui.ControlSize?,
                     icon_right: string?, disabled: boolean, loading: boolean, full_width: boolean, selected: boolean,
                     tooltip: string?, shortcut: string?, width: cui.Size?, color: cui.Color?): boolean
```

- `variant`: One of `cui.BUTTON_DEFAULT`, `cui.BUTTON_SECONDARY`, `cui.BUTTON_PRIMARY`, `cui.BUTTON_OUTLINE`, `cui.BUTTON_GHOST`, `cui.BUTTON_DANGER` or `cui.BUTTON_LINK`.
- `size`: One of `cui.SIZE_MD`, `cui.SIZE_SM` or `cui.SIZE_LG`.
- `icon_right`: trailing icon
- `disabled`: Greyed out, and takes no input.
- `loading`: spinner, ignores clicks
- `full_width`: Stretches to the width of its container.
- `selected`: toggled look
- `tooltip`: Text shown when the pointer rests on it.
- `shortcut`: shown as a hint in the tooltip, e.g. "Ctrl S"
- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `color`: text and icon color, e.g. cui.COLOR_ACCENT for a toggled icon

C: `cui_icon_button_ex` (`cui.h`). Wrapper result allocations: none.

### `image`

CUI component.

```titan signature
function image(ui: cui.Context, tex: draw.Image, width: cui.Size?, height: cui.Size?, radius: float?,
               tint: cui.Color?)
```

- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `height`: Height: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `radius`: corner radius in points
- `tint`: color the image is multiplied by; unset draws it as it is

C: `cui_image_ex` (`cui.h`). Wrapper result allocations: none.

### `kbd`

keyboard keycap, e.g.

```titan signature
function kbd(ui: cui.Context, keys: string)
```

C: `cui_kbd` (`cui.h`). Wrapper result allocations: none.

### `label`

medium weight

```titan signature
function label(ui: cui.Context, text: string)
```

C: `cui_label` (`cui.h`). Wrapper result allocations: none.

### `link`

CUI component.

```titan signature
function link(ui: cui.Context, text: string): boolean
```

C: `cui_link` (`cui.h`). Wrapper result allocations: none.

### `meter`

CUI component.

```titan signature
function meter(ui: cui.Context, label: string, used: float, total: float, unit: string)
```

C: `cui_meter` (`cui.h`). Wrapper result allocations: none.

### `metric`

CUI component.

```titan signature
function metric(ui: cui.Context, label: string, value: string, delta: float?, delta_label: string?, spark: {float}?,
                icon: string?, width: cui.Size?, lower_is_better: boolean, color: cui.Color?)
```

- `delta`: change shown beside the value with a trend arrow, as a percentage (4.2 shows +4.2%); 0 hides it
- `delta_label`: text shown instead of the percentage, e.g. "+12 this week"; `delta` still sets arrow and color
- `spark`: values for a sparkline under the value; needs at least 2
- `icon`: An icon: a `icons.*` constant, or a string from another icon font.
- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `lower_is_better`: build times, errors, latency: a fall is good news, shown in green
- `color`: the value's color, e.g. cui.COLOR_DANGER while a count needs attention; unset: the text color

C: `cui_metric_ex` (`cui.h`). Wrapper result allocations: none.

### `muted`

small, muted

```titan signature
function muted(ui: cui.Context, text: string)
```

C: `cui_muted` (`cui.h`). Wrapper result allocations: none.

### `option_action`

Option field with action: a compact segmented choice and the icon button of the action it feeds (save as png, jpg or webp, then download).

```titan signature
function option_action(ui: cui.Context, label: string, items: {string}, icon: string, index: integer?,
                       tooltip: string?, action_on: boolean, action_disabled: boolean, value: string?,
                       plain: boolean): (integer, integer)
```

- `index`: 1-based, `0` for none
- `tooltip`: names the action button
- `action_on`: shows the action button pressed
- `action_disabled`: 
- `value`: text at the right of the label
- `plain`: 

Returns: the updated `index` (1-based, `0` for none).

C: `cui_option_action_ex` (`cui.h`). Wrapper result allocations: none.

### `palette_strip`

Palette strip: a joined row of color swatches (up to 16).

```titan signature
function palette_strip(ui: cui.Context, label: string, colors: {cui.Color}, locked: {boolean}, seed: integer?,
                       value: string?, no_shuffle: boolean, height: float?, plain: boolean): (integer, integer)
```

- `colors`: edited in place
- `locked`: edited in place
- `seed`: shuffle state, yours: shuffle recolors the unlocked swatches from it and moves it on, so the same seed gives the same colors; `nil` only reports the press
- `value`: text at the right of the label, e.g. "Click a swatch to lock it"
- `no_shuffle`: no shuffle button
- `height`: default 32
- `plain`: 

Returns: the updated `seed`; `0` when `seed` is omitted.

C: `cui_palette_strip_ex` (`cui.h`). Wrapper result allocations: none.

### `pattern_meter`

CUI component.

```titan signature
function pattern_meter(ui: cui.Context, id: string, parts: {MeterPart}, total: float?, label: string?, unit: string?,
                       format: string?, free_label: string?, grayscale: boolean, no_legend: boolean, height: float?,
                       width: cui.Size?): integer
```

- `total`: the whole bar; 0 means the sum of the parts (no free space)
- `label`: the title over the bar, e.g. "Storage"
- `unit`: after every value, e.g. "GB"
- `format`: printf format of a value, default "%g"
- `free_label`: the legend entry of the free space, default "Free"; "" leaves it out
- `grayscale`: every part in the foreground color, told apart by density alone
- `no_legend`: Hides the legend.
- `height`: points, default 18
- `width`: default: fill

C: `cui_pattern_meter_ex` (`cui.h`). Wrapper result allocations: none.

### `progress`

CUI component.

```titan signature
function progress(ui: cui.Context, value: float, indeterminate: boolean, tone: cui.Tone?, height: float?,
                  label: string?, show_value: boolean, width: cui.Size?, dither: boolean)
```

- `indeterminate`: no value: a segment (or with `dither`, a soft band of dots) travels the track
- `tone`: One of `cui.TONE_NEUTRAL`, `cui.TONE_INFO`, `cui.TONE_SUCCESS`, `cui.TONE_WARNING`, `cui.TONE_DANGER`, `cui.TONE_VIOLET`, `cui.TONE_TEAL`, `cui.TONE_ROSE` or `cui.TONE_ACCENT`.
- `height`: points, default 6 (8 with `dither`)
- `label`: a row above the bar with this name
- `show_value`: a whole percentage at the end of that row
- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `dither`: drawn in dots: the fill dissolves over 60 points past its edge, and the pattern drifts forward while the bar is not full; reduced motion holds it still

C: `cui_progress_ex` (`cui.h`). Wrapper result allocations: none.

### `radio`

CUI component.

```titan signature
function radio(ui: cui.Context, label: string, option: integer, value: integer?, value_cell: cui.Int?,
               description: string?, disabled: boolean, indeterminate: boolean): (boolean, integer)
```

- `value`: value form
- `value_cell`: persistent `value` (cell form)
- `description`: A second line of smaller text.
- `disabled`: Greyed out, and takes no input.
- `indeterminate`: An animation with no amount, for work of unknown length.

Returns: the updated `value`.

C: `cui_radio_ex` (`cui.h`). Wrapper result allocations: none.

### `radio_cards`

CUI component.

```titan signature
function radio_cards(ui: cui.Context, id: string, choices: {Choice}, index: integer?,
                     columns: integer?): (boolean, integer)
```

- `index`: 1-based, `0` for none
- `columns`: cards per row; 0 puts up to 3 choices in one row and more in 2 columns

Returns: the updated `index` (1-based, `0` for none).

C: `cui_radio_cards_ex` (`cui.h`). Wrapper result allocations: none.

### `radio_group`

CUI component.

```titan signature
function radio_group(ui: cui.Context, id: string, items: {string}, index: integer?): (boolean, integer)
```

- `index`: 1-based, `0` for none

Returns: the updated `index` (1-based, `0` for none).

C: `cui_radio_group` (`cui.h`). Wrapper result allocations: none.

### `range_slider`

Range slider with two non-crossing thumbs.

```titan signature
function range_slider(ui: cui.Context, label: string, min: float, max: float, lo: float?, lo_cell: cui.Float?,
                      hi: float?, hi_cell: cui.Float?): (boolean, float, float)
```

- `lo`: value form
- `lo_cell`: persistent `lo` (cell form)
- `hi`: value form
- `hi_cell`: persistent `hi` (cell form)

Returns: the updated `lo`; the updated `hi`.

C: `cui_range_slider` (`cui.h`). Wrapper result allocations: none.

### `rating`

CUI component.

```titan signature
function rating(ui: cui.Context, id: string, max: integer, value: integer?, value_cell: cui.Int?): (boolean, integer)
```

- `value`: value form
- `value_cell`: persistent `value` (cell form)

Returns: the updated `value`.

C: `cui_rating` (`cui.h`). Wrapper result allocations: none.

### `ratio_slider`

Ratio slider: a whole split into two named parts, with a bar between them to drag. `ratio` is the first part's share, 0..1.

```titan signature
function ratio_slider(ui: cui.Context, first: string, second: string, ratio: float?, ratio_cell: cui.Float?,
                      tone: cui.Tone?, step: float?, height: float?, width: cui.Size?,
                      disabled: boolean): (boolean, float)
```

- `ratio`: value form
- `ratio_cell`: persistent `ratio` (cell form)
- `tone`: color of the first part; 0 uses the accent
- `step`: arrow key step as a share, default 0.01 (one percent)
- `height`: default 52
- `width`: default fill
- `disabled`: Greyed out, and takes no input.

Returns: the updated `ratio`.

C: `cui_ratio_slider_ex` (`cui.h`). Wrapper result allocations: none.

### `reactions`

CUI component.

```titan signature
function reactions(ui: cui.Context, id: string, items: {Reaction}): integer
```

- `items`: edited in place

Returns: the reaction that changed (1-based), or `0`.

C: `cui_reactions` (`cui.h`). Wrapper result allocations: none.

### `secondary`

secondary color

```titan signature
function secondary(ui: cui.Context, text: string)
```

C: `cui_secondary` (`cui.h`). Wrapper result allocations: none.

### `seed_field`

Seed field: a random seed in the monospaced font.

```titan signature
function seed_field(ui: cui.Context, label: string, seed: integer?, locked: boolean?, locked_cell: cui.Bool?,
                    value: string?, random_text: string?, fixed_text: string?,
                    plain: boolean): (integer, integer, boolean)
```

- `locked`: value form
- `locked_cell`: persistent `locked` (cell form)
- `value`: text at the right of the label
- `random_text`: the mode word in the field while unlocked, default "random"
- `fixed_text`: and while locked, default "fixed"
- `plain`: 

Returns: the updated `seed`; the updated `locked`.

C: `cui_seed_field_ex` (`cui.h`). Wrapper result allocations: none.

### `segmented`

Segmented control: a row of options with a gliding highlight.

```titan signature
function segmented(ui: cui.Context, id: string, items: {string}, index: integer?, size: cui.ControlSize?,
                   full_width: boolean, icons: {string}?): (boolean, integer)
```

- `index`: 1-based, `0` for none
- `size`: One of `cui.SIZE_MD`, `cui.SIZE_SM` or `cui.SIZE_LG`.
- `full_width`: Stretches to the width of its container.
- `icons`: One icon per item, in the same order as the items.

Returns: the updated `index` (1-based, `0` for none).

C: `cui_segmented_ex` (`cui.h`). Wrapper result allocations: none.

### `skeleton`

CUI component.

```titan signature
function skeleton(ui: cui.Context, width: cui.Size, height: float)
```

C: `cui_skeleton` (`cui.h`). Wrapper result allocations: none.

### `begin_skeleton_group`

Skeleton group: placeholders for content that is loading, built inside it with controls.skeleton (in rows and columns as the content will be), share one shine that passes over them together. Always pair it with `end_skeleton_group`.

```titan signature
function begin_skeleton_group(ui: cui.Context, dither: boolean, width: cui.Size?, gap: float?)
```

- `dither`: in dots, with a band of brighter dots passing over them
- `width`: default: fill
- `gap`: between what is built inside, default 8

C: `cui_skeleton_group_begin_ex` (`cui.h`). Wrapper result allocations: none.

### `end_skeleton_group`

Ends the scope opened by `begin_skeleton_group`.

```titan signature
function end_skeleton_group(ui: cui.Context)
```

C: `cui_skeleton_group_end` (`cui.h`). Wrapper result allocations: none.

### `skeleton_group`

Skeleton group: placeholders for content that is loading, built inside it with controls.skeleton (in rows and columns as the content will be), share one shine that passes over them together. The closure form of `begin_skeleton_group`/`end_skeleton_group`.

```titan signature
function skeleton_group(ui: cui.Context, body: function(), dither: boolean, width: cui.Size?, gap: float?)
```

- `body`: builds the scope's content
- `dither`: in dots, with a band of brighter dots passing over them
- `width`: default: fill
- `gap`: between what is built inside, default 8

C: `cui_skeleton_group_begin_ex` (`cui.h`). Wrapper result allocations: none.

### `slider`

Elastic slider: the track stretches like rubber when dragged past its ends.

```titan signature
function slider(ui: cui.Context, label: string, min: float, max: float, value: float?, value_cell: cui.Float?,
                step: float?, show_value: boolean, format: string?, disabled: boolean,
                width: cui.Size?): (boolean, float)
```

- `value`: value form
- `value_cell`: persistent `value` (cell form)
- `step`: 0 = continuous
- `show_value`: Shows the value as text.
- `format`: printf format for the value, default "%.0f"
- `disabled`: Greyed out, and takes no input.
- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.

Returns: the updated `value`.

C: `cui_slider_ex` (`cui.h`). Wrapper result allocations: none.

### `speed_dial`

CUI component.

```titan signature
function speed_dial(ui: cui.Context, id: string, actions: {SpeedAction}, icon: string?, placement: cui.Placement?,
                    tooltip: string?): integer
```

- `icon`: An icon: a `icons.*` constant, or a string from another icon font.
- `placement`: One of `cui.PLACE_BOTTOM_START`, `cui.PLACE_BOTTOM`, `cui.PLACE_BOTTOM_END`, `cui.PLACE_TOP_START`, `cui.PLACE_TOP`, `cui.PLACE_TOP_END`, `cui.PLACE_RIGHT_START`, `cui.PLACE_LEFT_START`, `cui.PLACE_RIGHT` or `cui.PLACE_LEFT`.
- `tooltip`: Text shown when the pointer rests on it.

Returns: the chosen action (1-based), or `0`.

C: `cui_speed_dial_ex` (`cui.h`). Wrapper result allocations: none.

### `spinner`

most styles are square; upload and download are 25/32 as wide as tall, transfer 50/32, bounce 40/28, scan 28/32

```titan signature
function spinner(ui: cui.Context, size: float, style: cui.SpinnerStyle?, color: cui.Color?, track: cui.Color?)
```

- `color`: default the secondary text color for the ring, the text color for dots
- `track`: the dots' base (a comet's ring, a dot matrix's dots), default `color` at 12%

C: `cui_spinner_ex` (`cui.h`). Wrapper result allocations: none.

### `split_button`

Split button: a main action with a menu of related actions on the chevron.

```titan signature
function split_button(ui: cui.Context, label: string, items: {string}, variant: cui.ButtonVariant?,
                      size: cui.ControlSize?, icon: string?, item_icons: {string}?, disabled: boolean): integer
```

- `variant`: default primary
- `size`: One of `cui.SIZE_MD`, `cui.SIZE_SM` or `cui.SIZE_LG`.
- `icon`: An icon: a `icons.*` constant, or a string from another icon font.
- `item_icons`: one icon per menu item, in the order of the items; `nil` for none
- `disabled`: Greyed out, and takes no input.

C: `cui_split_button_ex` (`cui.h`). Wrapper result allocations: none.

### `status_button`

CUI component.

```titan signature
function status_button(ui: cui.Context, label: string, status: cui.Status, busy_label: string?,
                       success_label: string?, error_label: string?, icon: string?, variant: cui.ButtonVariant?,
                       size: cui.ControlSize?): boolean
```

- `busy_label`: default label + "..."
- `success_label`: default "Done"
- `error_label`: default "Failed"
- `icon`: An icon: a `icons.*` constant, or a string from another icon font.
- `variant`: default primary
- `size`: One of `cui.SIZE_MD`, `cui.SIZE_SM` or `cui.SIZE_LG`.

C: `cui_status_button_ex` (`cui.h`). Wrapper result allocations: none.

### `status_spinner`

Status spinner: a dither ring while the status is busy that resolves when the work ends: it fills to a disc in the success color with a check, or the danger color with a cross, holds it for a moment and dissolves away.

```titan signature
function status_spinner(ui: cui.Context, id: string, status: cui.Status, size: float?, color: cui.Color?,
                        keep: boolean): boolean
```

- `size`: points, default 20
- `color`: the ring while busy, default the text color
- `keep`: the check or cross stays instead of dissolving away

C: `cui_status_spinner_ex` (`cui.h`). Wrapper result allocations: none.

### `status_tag`

CUI component.

```titan signature
function status_tag(ui: cui.Context, label: string, status: cui.TagStatus, size: cui.ControlSize?, removable: boolean,
                    icon: string?, tone: cui.Tone?, id: string?): boolean
```

- `size`: cui.SIZE_SM is 24 points high, for tables and tag groups; default 30
- `removable`: the tag becomes a button that shows an x on hover: the call returns true when it is clicked, or on Enter, Delete or Backspace
- `icon`: instead of the state's icon
- `tone`: instead of the state's color; 0 keeps it (gray for cui.TAG_CUSTOM)
- `id`: identity of a removable tag when two share a label

C: `cui_status_tag_ex` (`cui.h`). Wrapper result allocations: none.

### `step_slider`

Step slider: a few discrete stops marked with dots; the thumb snaps to each and glides between them.

```titan signature
function step_slider(ui: cui.Context, label: string, min: integer, max: integer, value: integer?,
                     value_cell: cui.Int?, labels: {string}?, format: string?, value_text: string?, tool: string?,
                     tool_tooltip: string?, tool_on: boolean, plain: boolean, disabled: boolean): (integer, integer)
```

- `value`: value form
- `value_cell`: persistent `value` (cell form)
- `labels`: one label per step from `min` to `max`; when `max <= min` there are two steps (`min` and `min + 1`), so two labels
- `format`: printf format for the value, default "%d"
- `value_text`: text at the right of the label instead
- `tool`: icon of a button after the track; a click returns cui.WELL_ACTION
- `tool_tooltip`: 
- `tool_on`: 
- `plain`: 
- `disabled`: Greyed out, and takes no input.

Returns: the updated `value`.

C: `cui_step_slider_ex` (`cui.h`). Wrapper result allocations: none.

### `begin_swipe_item`

Always pair it with `end_swipe_item`.

```titan signature
function begin_swipe_item(ui: cui.Context, id: string, left: {SwipeAction}, right: {SwipeAction})
```

C: `cui_swipe_item_begin` (`cui.h`). Wrapper result allocations: none.

### `end_swipe_item`

Ends the scope opened by `begin_swipe_item`.

```titan signature
function end_swipe_item(ui: cui.Context): integer
```

Returns: the raw action code: `-1` for none, `0` to `#left - 1` for the left actions, `100 + i` for the zero-based right action `i`.

C: `cui_swipe_item_end` (`cui.h`). Wrapper result allocations: none.

### `swipe_item`

The closure form of `begin_swipe_item`/`end_swipe_item`.

```titan signature
function swipe_item(ui: cui.Context, id: string, left: {SwipeAction}, right: {SwipeAction}, body: function()): integer
```

- `body`: builds the scope's content

Returns: the raw action code: `-1` for none, `0` to `#left - 1` for the left actions, `100 + i` for the zero-based right action `i`.

C: `cui_swipe_item_begin` (`cui.h`). Wrapper result allocations: none.

### `switch`

CUI component.

```titan signature
function switch(ui: cui.Context, label: string, value: boolean?, value_cell: cui.Bool?, description: string?,
                disabled: boolean, indeterminate: boolean): (boolean, boolean)
```

- `value`: value form
- `value_cell`: persistent `value` (cell form)
- `description`: A second line of smaller text.
- `disabled`: Greyed out, and takes no input.
- `indeterminate`: An animation with no amount, for work of unknown length.

Returns: the updated `value`.

C: `cui_switch_ex` (`cui.h`). Wrapper result allocations: none.

### `text`

CUI component.

```titan signature
function text(ui: cui.Context, text: string, font: integer?, size: float?, color: cui.Color?, align: cui.TextAlign?,
              nowrap: boolean, tabular: boolean, selectable: boolean, width: cui.Size?, line_height: float?,
              direction: cui.Direction?)
```

- `font`: default cui.FONT_BODY (0)
- `size`: default theme text_body
- `color`: default foreground
- `align`: One of `cui.TEXT_START`, `cui.TEXT_CENTER`, `cui.TEXT_RIGHT`, `cui.TEXT_LEFT` or `cui.TEXT_END`.
- `nowrap`: single line, ellipsis when it does not fit
- `tabular`: tabular numbers
- `selectable`: reserved
- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `line_height`: multiplier, default 1.45
- `direction`: inherited; AUTO examines this text

C: `cui_text_ex` (`cui.h`). Wrapper result allocations: none.

### `theme_switcher`

Theme switcher: light, dark and (optionally) system, as a compact icon segmented control. mode is 0 light, 1 dark, 2 system.

```titan signature
function theme_switcher(ui: cui.Context, with_system: boolean, mode: integer?,
                        mode_cell: cui.Int?): (boolean, integer)
```

- `mode`: value form
- `mode_cell`: persistent `mode` (cell form)

Returns: the updated `mode`.

C: `cui_theme_switcher` (`cui.h`). Wrapper result allocations: none.

### `theme_toggle`

Sun and moon icon button that toggles the theme with a morph.

```titan signature
function theme_toggle(ui: cui.Context): boolean
```

C: `cui_theme_toggle` (`cui.h`). Wrapper result allocations: none.

### `toggle_group`

Toggle group: a row of toggles (bold, italic...). values[i] is toggled when item i is clicked; with exclusive set exactly one stays on.

```titan signature
function toggle_group(ui: cui.Context, id: string, labels: {string}, values: {boolean}, icons: {string}?,
                      exclusive: boolean, icon_only: boolean, size: cui.ControlSize?): boolean
```

- `values`: edited in place
- `icons`: One icon per item, in the same order as the items.
- `exclusive`: clicking an item turns it on and every other one off, like radio buttons
- `icon_only`: items that have an icon show only the icon, with their label as the tooltip
- `size`: One of `cui.SIZE_MD`, `cui.SIZE_SM` or `cui.SIZE_LG`.

C: `cui_toggle_group_ex` (`cui.h`). Wrapper result allocations: none.

### `begin_user_menu`

User menu: an avatar, a name and a line of detail that opens a menu of account actions. Call `end_user_menu` only when it returns true.

```titan signature
function begin_user_menu(ui: cui.Context, name: string, detail: string?, status: string?, avatar: draw.Image?,
                         compact: boolean, placement: cui.Placement?, width: float?): boolean
```

- `detail`: second line under the name, e.g. an email address; also in the menu's header
- `status`: status dot on the avatar: "online", "busy", "away" or anything else (gray)
- `avatar`: picture for the avatar instead of the name's initials
- `compact`: only the avatar as the button, as wide as it needs; the menu then opens below it
- `placement`: One of `cui.PLACE_BOTTOM_START`, `cui.PLACE_BOTTOM`, `cui.PLACE_BOTTOM_END`, `cui.PLACE_TOP_START`, `cui.PLACE_TOP`, `cui.PLACE_TOP_END`, `cui.PLACE_RIGHT_START`, `cui.PLACE_LEFT_START`, `cui.PLACE_RIGHT` or `cui.PLACE_LEFT`.
- `width`: Width in points; 0 uses the component's own.

C: `cui_user_menu_begin` (`cui.h`). Wrapper result allocations: none.

### `end_user_menu`

Ends the scope opened by `begin_user_menu`.

```titan signature
function end_user_menu(ui: cui.Context)
```

C: `cui_user_menu_end` (`cui.h`). Wrapper result allocations: none.

### `user_menu`

User menu: an avatar, a name and a line of detail that opens a menu of account actions. The closure form of `begin_user_menu`/`end_user_menu`: `body` runs only when the scope opens.

```titan signature
function user_menu(ui: cui.Context, name: string, body: function(), detail: string?, status: string?,
                   avatar: draw.Image?, compact: boolean, placement: cui.Placement?, width: float?): boolean
```

- `body`: builds the scope's content
- `detail`: second line under the name, e.g. an email address; also in the menu's header
- `status`: status dot on the avatar: "online", "busy", "away" or anything else (gray)
- `avatar`: picture for the avatar instead of the name's initials
- `compact`: only the avatar as the button, as wide as it needs; the menu then opens below it
- `placement`: One of `cui.PLACE_BOTTOM_START`, `cui.PLACE_BOTTOM`, `cui.PLACE_BOTTOM_END`, `cui.PLACE_TOP_START`, `cui.PLACE_TOP`, `cui.PLACE_TOP_END`, `cui.PLACE_RIGHT_START`, `cui.PLACE_LEFT_START`, `cui.PLACE_RIGHT` or `cui.PLACE_LEFT`.
- `width`: Width in points; 0 uses the component's own.

C: `cui_user_menu_begin` (`cui.h`). Wrapper result allocations: none.
