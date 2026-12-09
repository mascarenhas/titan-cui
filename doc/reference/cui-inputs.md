# `cui.inputs`

Text inputs, number fields and pickers.

Single and multi-line fields over `cui.TextBuffer`, number and money fields, sliders, selects, and the date, time, color, file and emoji pickers.

```titan signature
local inputs = import "cui.inputs"
```

This page is generated from CUI 1.5.0 (`gen/cui-api.json`, `gen/cui-abi.json`) by `tools/gen_cui_bindings.lua`. Every option is an optional named parameter; out-parameters come back as extra results after the C return value. Indexes are 1-based (0 = none) unless a parameter says otherwise.

Each function lists its *wrapper result allocations*: the Titan heap objects the binding creates for its results (returned arrays, strings and result records) and, for the functions without a `ui`, its temporary owned C arrays. They do not include CUI's own frame-arena and widget-state memory, the native storage of open scopes and callbacks, or what your callbacks allocate.

## Records

### `DateRange`

Date ranges. A zero start means nothing is chosen.

```titan signature
record DateRange
  start: cui.Date
  end_: cui.Date
end
```

C: `cui_date_range` (`include/cui/cui.h`)

## Functions

### `calendar`

CUI component.

```titan signature
function calendar(ui: cui.Context, id: string, value: cui.Date): boolean
```

- `value`: updated in place

C: `cui_calendar` (`cui.h`). Wrapper result allocations: none.

### `color_picker`

CUI component.

```titan signature
function color_picker(ui: cui.Context, id: string, value: cui.Color): (boolean, cui.Color)
```

- `value`: value in; the updated value is returned

Returns: the updated `value`.

C: `cui_color_picker` (`cui.h`). Wrapper result allocations: none.

### `date_from_days`

CUI component.

```titan signature
function date_from_days(days: integer, into: cui.Date?): cui.Date
```

- `into`: record to fill instead of a new one

Returns: what happened this frame (written into `into` when given).

C: `cui_date_from_days` (`cui.h`). Wrapper result allocations: its temporary owned C arrays, a result record unless `into` is given.

### `date_picker`

CUI component.

```titan signature
function date_picker(ui: cui.Context, id: string, value: cui.Date, label: string?, placeholder: string?,
                     width: cui.Size?): boolean
```

- `value`: updated in place
- `label`: A label shown above or beside the control.
- `placeholder`: Muted text shown while the field is empty.
- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.

C: `cui_date_picker_ex` (`cui.h`). Wrapper result allocations: none.

### `date_range_picker`

CUI component.

```titan signature
function date_range_picker(ui: cui.Context, id: string, range: DateRange, label: string?, placeholder: string?,
                           width: cui.Size?, no_presets: boolean): boolean
```

- `range`: updated in place
- `label`: A label shown above or beside the control.
- `placeholder`: Muted text shown while the field is empty.
- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `no_presets`: hides the list of preset ranges beside (or above) the calendar

C: `cui_date_range_picker_ex` (`cui.h`). Wrapper result allocations: none.

### `date_to_days`

days since 1970-01-01

```titan signature
function date_to_days(d: cui.Date): integer
```

C: `cui_date_to_days` (`cui.h`). Wrapper result allocations: its temporary owned C arrays.

### `date_today`

CUI component.

```titan signature
function date_today(into: cui.Date?): cui.Date
```

- `into`: record to fill instead of a new one

Returns: what happened this frame (written into `into` when given).

C: `cui_date_today` (`cui.h`). Wrapper result allocations: its temporary owned C arrays, a result record unless `into` is given.

### `dropped_file`

CUI component.

```titan signature
function dropped_file(ui: cui.Context, index: integer): string?
```

- `index`: 1-based, `0` for none

C: `cui_dropped_file` (`cui.h`). Wrapper result allocations: the returned string.

### `dropzone`

Dropzone: drop files from the OS, or click to browse.

```titan signature
function dropzone(ui: cui.Context, id: string, title: string?, description: string?, icon: string?, accept: string?,
                  height: float?, width: cui.Size?, compact: boolean): integer
```

- `title`: default "Drop files here"
- `description`: default "or click to browse"
- `icon`: An icon: a `icons.*` constant, or a string from another icon font.
- `accept`: extensions it takes, separated by semicolons, e.g. "png;jpg;pdf"; `nil` takes any file
- `height`: default 160
- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `compact`: one row instead of a tall area

C: `cui_dropzone_ex` (`cui.h`). Wrapper result allocations: none.

### `emoji`

one emoji as a component

```titan signature
function emoji(ui: cui.Context, utf8: string, size: float)
```

C: `cui_emoji` (`cui.h`). Wrapper result allocations: none.

### `emoji_font_load_file`

CUI component.

```titan signature
function emoji_font_load_file(ui: cui.Context, path: string): boolean
```

C: `cui_emoji_font_load_file` (`cui.h`). Wrapper result allocations: none.

### `emoji_font_load_system`

CUI component.

```titan signature
function emoji_font_load_system(ui: cui.Context): boolean
```

C: `cui_emoji_font_load_system` (`cui.h`). Wrapper result allocations: none.

### `emoji_picker`

Emoji picker: search, groups with tabs, recent emoji, skin tones and a preview with the name.

```titan signature
function emoji_picker(ui: cui.Context, id: string, width: cui.Size?, height: float?, size: float?,
                      recent: cui.TextBuffer?, tone: integer?, tone_cell: cui.Int?, placeholder: string?,
                      empty_text: string?, hint: string?, group_names: {string}?, no_search: boolean,
                      no_preview: boolean, no_tone: boolean): (string?, integer)
```

- `width`: default up to 360
- `height`: the grid; default 280
- `size`: emoji size; default 26
- `recent`: buffer for the recent emoji, read and updated here so the app can save it; omitting it keeps them in the picker; edited in place
- `tone`: skin tone, 0 (none) to 5 (dark), kept by the app; value form
- `tone_cell`: persistent `tone` (cell form)
- `placeholder`: "Search emoji"
- `empty_text`: "No emoji found"
- `hint`: the preview with nothing to show: "Pick an emoji"
- `group_names`: 10 names: recent, then Unicode's nine groups
- `no_search`: hides the search field
- `no_preview`: hides the row at the bottom that shows the hovered emoji and its name
- `no_tone`: hides the skin tone button

Returns: the updated `tone`; `0` when `tone` and `tone_cell` are omitted.

C: `cui_emoji_picker_ex` (`cui.h`). Wrapper result allocations: the returned string.

### `fader`

CUI component.

```titan signature
function fader(ui: cui.Context, id: string, min: float, max: float, value: float?, value_cell: cui.Float?,
               label: string?, format: string?, unit: string?, length: float?, horizontal: boolean, step: float?,
               reset: float?, ticks: {float}?, meter: {float}?, hide_value: boolean,
               disabled: boolean): (boolean, float)
```

- `value`: value form
- `value_cell`: persistent `value` (cell form)
- `label`: under a vertical fader, before a horizontal one; the id when `nil`
- `format`: default "%.1f"
- `unit`: A unit shown after the value.
- `length`: track length, default 160
- `horizontal`: the track runs left to right, with the label before it, instead of bottom to top
- `step`: The amount one step changes the value by.
- `reset`: double-click value, default 0 (clamped to the range)
- `ticks`: values to mark and label beside the track, e.g. dB marks; at most 32
- `meter`: linear sample peaks, one per channel, for a level meter beside the track; `nil` for none
- `hide_value`: Hides the value's text.
- `disabled`: Greyed out, and takes no input.

Returns: the updated `value`.

C: `cui_fader_ex` (`cui.h`). Wrapper result allocations: none.

### `histogram_slider`

Range slider over a histogram of the data it filters.

```titan signature
function histogram_slider(ui: cui.Context, label: string, bins: {float}, min: float, max: float, lo: float?,
                          lo_cell: cui.Float?, hi: float?, hi_cell: cui.Float?, height: float?,
                          format: string?): (boolean, float, float)
```

- `lo`: value form
- `lo_cell`: persistent `lo` (cell form)
- `hi`: value form
- `hi_cell`: persistent `hi` (cell form)
- `height`: Height in points; 0 uses the component's own.
- `format`: A printf format for the values, such as `"%.0f ms"`.

Returns: the updated `lo`; the updated `hi`.

C: `cui_histogram_slider_ex` (`cui.h`). Wrapper result allocations: none.

### `inline_edit`

Inline edit: text that turns into a field in place.

```titan signature
function inline_edit(ui: cui.Context, id: string, buffer: cui.TextBuffer, font: integer?, size: float?,
                     placeholder: string?, width: cui.Size?): integer
```

- `buffer`: edited in place
- `font`: font of the text and of the field, default `cui.FONT_MEDIUM`
- `size`: Size in points; 0 uses the component's own.
- `placeholder`: Muted text shown while the field is empty.
- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.

C: `cui_inline_edit_ex` (`cui.h`). Wrapper result allocations: none.

### `input`

Single line text field.

```titan signature
function input(ui: cui.Context, id: string, buffer: cui.TextBuffer, label: string?, placeholder: string?,
               icon: string?, hint: string?, error: string?, password: boolean, disabled: boolean, clearable: boolean,
               autofocus: boolean, read_only: boolean, size: cui.ControlSize?, width: cui.Size?, height: float?,
               prefix: string?, suffix: string?): integer
```

- `buffer`: edited in place
- `label`: label above the field
- `placeholder`: Muted text shown while the field is empty.
- `icon`: leading icon
- `hint`: helper text below
- `error`: error text below (red)
- `password`: shows dots instead of the text, with an eye button that reveals it (inactive when disabled)
- `disabled`: Greyed out, and takes no input.
- `clearable`: x button when not empty
- `autofocus`: Takes the keyboard focus when it first appears.
- `read_only`: Shows the value but does not let it be edited.
- `size`: One of `cui.SIZE_MD`, `cui.SIZE_SM` or `cui.SIZE_LG`.
- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `height`: textarea: height in points; negative fills the space
- `prefix`: muted text before the value, e.g. "$" or "https://"
- `suffix`: muted text after the value, e.g. "USD" or "kg"

C: `cui_input_ex` (`cui.h`). Wrapper result allocations: none.

### `input_file_drop`

CUI component.

```titan signature
function input_file_drop(ui: cui.Context, paths: {string}, x: float, y: float)
```

C: `cui_input_file_drop` (`cui.h`). Wrapper result allocations: none.

### `input_file_hover`

Files dragged from the OS: hover while a drag is over the window (where the platform reports it), then the drop itself.

```titan signature
function input_file_hover(ui: cui.Context, hovering: boolean, x: float, y: float)
```

C: `cui_input_file_hover` (`cui.h`). Wrapper result allocations: none.

### `key_name`

CUI component.

```titan signature
function key_name(key: cui.Key): string?
```

C: `cui_key_name` (`cui.h`). Wrapper result allocations: its temporary owned C arrays, the returned string.

### `knob`

Knob, fader and level meter: the controls of audio, synth and mixer panels.

```titan signature
function knob(ui: cui.Context, id: string, min: float, max: float, value: float?, value_cell: cui.Float?,
              label: string?, format: string?, unit: string?, size: float?, step: float?, reset: float?,
              bipolar: boolean, log_scale: boolean, hide_value: boolean, disabled: boolean,
              color: cui.Color?): (boolean, float)
```

- `value`: value form
- `value_cell`: persistent `value` (cell form)
- `label`: under the knob; the id when `nil`
- `format`: printf format for the value, default "%.0f"
- `unit`: after the value, e.g. "Hz" or "dB"
- `size`: diameter, default 48
- `step`: 0 = continuous (keys move 1% of the range)
- `reset`: double-click value, default 0 (clamped to the range)
- `bipolar`: the arc grows from the middle: pan, EQ gain
- `log_scale`: equal turns multiply the value: frequency, time (min > 0)
- `hide_value`: Hides the value's text.
- `disabled`: Greyed out, and takes no input.
- `color`: the value arc, default the control color

Returns: the updated `value`.

C: `cui_knob_ex` (`cui.h`). Wrapper result allocations: none.

### `level_meter`

Returns true when the clip light was clicked to clear it.

```titan signature
function level_meter(ui: cui.Context, id: string, levels: {float}, min_db: float?, max_db: float?, length: float?,
                     thickness: float?, horizontal: boolean, scale: boolean, segmented: boolean, hold: float?,
                     decay: float?): boolean
```

- `min_db`: default -60 and +6
- `max_db`: default -60 and +6
- `length`: default 160
- `thickness`: each channel's bar, default 6
- `horizontal`: bars run left to right instead of bottom to top
- `scale`: dB labels beside the bars
- `segmented`: LED segments instead of a solid bar
- `hold`: peak hold, seconds; default 1.5, < 0 none
- `decay`: fall rate, dB per second; default 20

C: `cui_level_meter_ex` (`cui.h`). Wrapper result allocations: none.

### `money_input`

Money field: shows the amount with thousands separators, edits as plain digits, keeps a fixed number of decimals.

```titan signature
function money_input(ui: cui.Context, id: string, value: float?, value_cell: cui.Double?, label: string?,
                     symbol: string?, code: string?, decimals: integer?, width: cui.Size?,
                     hint: string?): (boolean, float)
```

- `value`: value form
- `value_cell`: persistent `value` (cell form)
- `label`: A label shown above or beside the control.
- `symbol`: currency symbol before the amount, default "$"
- `code`: currency code after the amount, e.g. "USD"
- `decimals`: Digits after the decimal point.
- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `hint`: helper text below the field

Returns: the updated `value`.

C: `cui_money_input_ex` (`cui.h`). Wrapper result allocations: none.

### `multi_select`

Multi-select: a field with chips for the chosen items and a list with checkboxes (and search). selected[i] is true for chosen items.

```titan signature
function multi_select(ui: cui.Context, id: string, items: {string}, selected: {boolean}, label: string?,
                      placeholder: string?, icons: {string}?, searchable: boolean, max_chips: integer?,
                      width: cui.Size?): boolean
```

- `selected`: edited in place
- `label`: A label shown above or beside the control.
- `placeholder`: Muted text shown while the field is empty.
- `icons`: One icon per item, in the same order as the items.
- `searchable`: a search field at the top of the list that filters the items as you type
- `max_chips`: chips before "+N", default 3
- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.

C: `cui_multi_select_ex` (`cui.h`). Wrapper result allocations: none.

### `number`

A bounded number field.

```titan signature
function number(ui: cui.Context, id: string, min: float, max: float, value: float?, value_cell: cui.Double?,
                label: string?, step: float?, decimals: integer?, disabled: boolean, width: cui.Size?,
                suffix: string?): (boolean, float)
```

- `value`: value form
- `value_cell`: persistent `value` (cell form)
- `label`: A label shown above or beside the control.
- `step`: The amount one step changes the value by.
- `decimals`: Digits after the decimal point.
- `disabled`: Greyed out, and takes no input.
- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `suffix`: muted text after the value, before the - and + buttons, e.g. "kg"

Returns: the updated `value`.

C: `cui_number_ex` (`cui.h`). Wrapper result allocations: none.

### `otp_input`

One time code input: `length` boxes; code must hold length + 1 bytes.

```titan signature
function otp_input(ui: cui.Context, id: string, code: cui.TextBuffer, length: integer): boolean
```

- `code`: edited in place

C: `cui_otp_input` (`cui.h`). Wrapper result allocations: none.

### `password_strength`

Password strength meter (0 weak .. 4 strong).

```titan signature
function password_strength(ui: cui.Context, password: string): integer
```

C: `cui_password_strength` (`cui.h`). Wrapper result allocations: none.

### `path_has_extension`

CUI component.

```titan signature
function path_has_extension(path: string, accept: string): boolean
```

C: `cui_path_has_extension` (`cui.h`). Wrapper result allocations: its temporary owned C arrays.

### `range_calendar`

One or two months side by side; click a start and an end.

```titan signature
function range_calendar(ui: cui.Context, id: string, range: DateRange, months: integer): boolean
```

- `range`: updated in place

C: `cui_range_calendar` (`cui.h`). Wrapper result allocations: none.

### `ruler_slider`

Ruler slider: a tape measure that slides under a fixed marker, with momentum and snapping to step.

```titan signature
function ruler_slider(ui: cui.Context, label: string, min: float, max: float, value: float?, value_cell: cui.Float?,
                      step: float?, major_every: integer?, spacing: float?, format: string?, unit: string?,
                      width: cui.Size?): (boolean, float)
```

- `value`: value form
- `value_cell`: persistent `value` (cell form)
- `step`: The amount one step changes the value by.
- `major_every`: every Nth tick is long and labelled, default 10; Shift+arrows move this many steps
- `spacing`: points between two ticks (one `step` apart), default 9
- `format`: A printf format for the values, such as `"%.0f ms"`.
- `unit`: A unit shown after the value.
- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.

Returns: the updated `value`.

C: `cui_ruler_slider_ex` (`cui.h`). Wrapper result allocations: none.

### `scrub`

Scrub field: drag sideways anywhere on it to change the value (Shift for fine steps), or click to type a number.

```titan signature
function scrub(ui: cui.Context, label: string, min: float, max: float, value: float?, value_cell: cui.Float?,
               step: float?, format: string?, suffix: string?, icon: string?, width: cui.Size?): (boolean, float)
```

- `value`: value form
- `value_cell`: persistent `value` (cell form)
- `step`: default (max - min) / 100
- `format`: default "%.0f"
- `suffix`: e.g. "px" or "%"
- `icon`: shown instead of the label
- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.

Returns: the updated `value`.

C: `cui_scrub_ex` (`cui.h`). Wrapper result allocations: none.

### `search`

Search field with a search icon and a clear button.

```titan signature
function search(ui: cui.Context, id: string, buffer: cui.TextBuffer, label: string?, placeholder: string?,
                icon: string?, hint: string?, error: string?, password: boolean, disabled: boolean,
                clearable: boolean, autofocus: boolean, read_only: boolean, size: cui.ControlSize?, width: cui.Size?,
                height: float?, prefix: string?, suffix: string?): integer
```

- `buffer`: edited in place
- `label`: label above the field
- `placeholder`: Muted text shown while the field is empty.
- `icon`: leading icon
- `hint`: helper text below
- `error`: error text below (red)
- `password`: shows dots instead of the text, with an eye button that reveals it (inactive when disabled)
- `disabled`: Greyed out, and takes no input.
- `clearable`: x button when not empty
- `autofocus`: Takes the keyboard focus when it first appears.
- `read_only`: Shows the value but does not let it be edited.
- `size`: One of `cui.SIZE_MD`, `cui.SIZE_SM` or `cui.SIZE_LG`.
- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `height`: textarea: height in points; negative fills the space
- `prefix`: muted text before the value, e.g. "$" or "https://"
- `suffix`: muted text after the value, e.g. "USD" or "kg"

C: `cui_search_ex` (`cui.h`). Wrapper result allocations: none.

### `select`

Enter opens the list or picks the highlighted item.

```titan signature
function select(ui: cui.Context, id: string, items: {string}, index: integer?, label: string?, placeholder: string?,
                icons: {string}?, searchable: boolean, disabled: boolean, width: cui.Size?): (boolean, integer)
```

- `index`: 1-based, `0` for none
- `label`: A label shown above or beside the control.
- `placeholder`: Muted text shown while the field is empty.
- `icons`: One icon per item, in the same order as the items.
- `searchable`: combobox: filter options by typing
- `disabled`: Greyed out, and takes no input.
- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.

Returns: the updated `index` (1-based, `0` for none).

C: `cui_select_ex` (`cui.h`). Wrapper result allocations: none.

### `shortcut_label`

CUI component.

```titan signature
function shortcut_label(ui: cui.Context, combo: cui.KeyCombo): string?
```

C: `cui_shortcut_label` (`cui.h`). Wrapper result allocations: the returned string.

### `shortcut_recorder`

CUI component.

```titan signature
function shortcut_recorder(ui: cui.Context, id: string, combo: cui.KeyCombo, placeholder: string?,
                           width: cui.Size?): boolean
```

- `combo`: updated in place
- `placeholder`: Muted text shown while the field is empty.
- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.

C: `cui_shortcut_recorder_ex` (`cui.h`). Wrapper result allocations: none.

### `signature_clear`

CUI component.

```titan signature
function signature_clear(ui: cui.Context, id: string)
```

C: `cui_signature_clear` (`cui.h`). Wrapper result allocations: none.

### `signature_pad`

Signature pad: draw with the mouse or a pen.

```titan signature
function signature_pad(ui: cui.Context, id: string, width: cui.Size?, height: float?, placeholder: string?,
                       ink: cui.Color?): boolean
```

- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `height`: Height in points; 0 uses the component's own.
- `placeholder`: Muted text shown while the field is empty.
- `ink`: color of the strokes, default the foreground color

C: `cui_signature_pad_ex` (`cui.h`). Wrapper result allocations: none.

### `signature_points`

CUI component.

```titan signature
function signature_points(ui: cui.Context, id: string): (integer, {cui.Vec2}, {integer})
```

C: `cui_signature_points` (`cui.h`). Wrapper result allocations: the returned array, the returned array.

### `tag_input`

max_tags applies to every tag, including a batch separated by commas.

```titan signature
function tag_input(ui: cui.Context, id: string, buffer: cui.TextBuffer, label: string?, placeholder: string?,
                   max_tags: integer?, width: cui.Size?): boolean
```

- `buffer`: edited in place
- `label`: A label shown above or beside the control.
- `placeholder`: Muted text shown while the field is empty.
- `max_tags`: most tags the field holds; once reached it takes no more typing. 0 means no limit
- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.

C: `cui_tag_input_ex` (`cui.h`). Wrapper result allocations: none.

### `textarea`

Multi-line text area with word wrap.

```titan signature
function textarea(ui: cui.Context, id: string, buffer: cui.TextBuffer, label: string?, placeholder: string?,
                  icon: string?, hint: string?, error: string?, password: boolean, disabled: boolean,
                  clearable: boolean, autofocus: boolean, read_only: boolean, size: cui.ControlSize?,
                  width: cui.Size?, height: float?, prefix: string?, suffix: string?): integer
```

- `buffer`: edited in place
- `label`: label above the field
- `placeholder`: Muted text shown while the field is empty.
- `icon`: leading icon
- `hint`: helper text below
- `error`: error text below (red)
- `password`: shows dots instead of the text, with an eye button that reveals it (inactive when disabled)
- `disabled`: Greyed out, and takes no input.
- `clearable`: x button when not empty
- `autofocus`: Takes the keyboard focus when it first appears.
- `read_only`: Shows the value but does not let it be edited.
- `size`: One of `cui.SIZE_MD`, `cui.SIZE_SM` or `cui.SIZE_LG`.
- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `height`: textarea: height in points; negative fills the space
- `prefix`: muted text before the value, e.g. "$" or "https://"
- `suffix`: muted text after the value, e.g. "USD" or "kg"

C: `cui_textarea_ex` (`cui.h`). Wrapper result allocations: none.

### `time_dial`

Time dial: a clock face.

```titan signature
function time_dial(ui: cui.Context, id: string, size: float, hour: integer?, hour_cell: cui.Int?, minute: integer?,
                   minute_cell: cui.Int?): (boolean, integer, integer)
```

- `hour`: value form
- `hour_cell`: persistent `hour` (cell form)
- `minute`: value form
- `minute_cell`: persistent `minute` (cell form)

Returns: the updated `hour`; the updated `minute`.

C: `cui_time_dial` (`cui.h`). Wrapper result allocations: none.

### `time_picker`

Time picker: a field that opens hour and minute columns. hour is 0..23.

```titan signature
function time_picker(ui: cui.Context, id: string, hour: integer?, hour_cell: cui.Int?, minute: integer?,
                     minute_cell: cui.Int?, label: string?, twelve_hour: boolean, minute_step: integer?,
                     width: cui.Size?): (boolean, integer, integer)
```

- `hour`: value form
- `hour_cell`: persistent `hour` (cell form)
- `minute`: value form
- `minute_cell`: persistent `minute` (cell form)
- `label`: A label shown above or beside the control.
- `twelve_hour`: shows 1 to 12 with AM and PM (as in "2:30 PM"); `*hour` stays 0..23
- `minute_step`: minutes between the entries of the minute column, default 5
- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.

Returns: the updated `hour`; the updated `minute`.

C: `cui_time_picker_ex` (`cui.h`). Wrapper result allocations: none.

### `wheel_picker`

join_left / join_right square off the selection band so wheels placed side by side share one continuous band.

```titan signature
function wheel_picker(ui: cui.Context, id: string, items: {string}, index: integer?, rows: integer?, width: cui.Size?,
                      loop: boolean, join_left: boolean, join_right: boolean): (boolean, integer)
```

- `index`: 1-based, `0` for none
- `rows`: rows in view, made odd so the selected one sits in the middle; default 5
- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `loop`: the items wrap around: after the last comes the first again
- `join_left`: squares off the left end of the selection band, to join a wheel on that side
- `join_right`: squares off the right end of the selection band, to join a wheel on that side

Returns: the updated `index` (1-based, `0` for none).

C: `cui_wheel_picker_ex` (`cui.h`). Wrapper result allocations: none.
