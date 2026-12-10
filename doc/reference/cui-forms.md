# `cui.forms` reference

Typed choices, input flag predicates, and validated forms over [`cui.controls`](cui-controls.md), [`cui.inputs`](cui-inputs.md), and [`cui.layout`](cui-layout.md). Available on both native and browser targets.

For shared locking and ownership rules, see [Model views](../explanation/model-views.md). For usage recipes, see [Build validated forms, typed choices, and command palettes](../how-to/forms-and-palettes.md).

```titan signature
local forms = import "cui.forms"
```

## Input flags

### `submitted`

```titan signature
function submitted(flags: integer): boolean
```

Whether a result bitmask returned by `inputs.input`, `inputs.textarea`, or `inputs.search` has `cui.SUBMITTED` set (Enter pressed).

- `flags`: Bitmask returned by the input widget.

Returns: `true` on the frame the input was submitted.

### `changed`

```titan signature
function changed(flags: integer): boolean
```

Whether a result bitmask returned by `inputs.input`, `inputs.textarea`, or `inputs.search` has `cui.CHANGED` set.

- `flags`: Bitmask returned by the input widget.

Returns: `true` on a frame the text changed.

## Choice

### `Choice`

```titan signature
record Choice<|T|>
end
```

A single-selection model over a fixed set of distinct values (`T`, compared with `==`), each paired with a display label. Exactly one option is always selected. Options may be strings, records, unions, booleans (`false` is valid), numbers (`0` is valid), or functions; `nil` and `NaN` are rejected with `cui.Error` before mutating, and interface values must not be used.

### `Choice.new`

```titan signature
function Choice.new(options: const? {T}, labels: const? {string}, selected: T?): Choice<|T|>
```

Create a choice holding copies of `options` and `labels`.

- `options`: Non-empty Array of distinct options (mutable Array, `const` Array, or literal; no holes, no `NaN`).
- `labels`: One display label per option in the same order.
- `selected`: Optional initial option (defaults to `options[1]`).

Returns: A `Choice<|T|>`.

Raises `cui.Error` (`forms.Choice`, `forms.Choice:set`) before mutating if `options` is empty, `#labels ~= #options`, either Array has a hole, an option is `nil`, `NaN`, or duplicated, or `selected` is not in `options`.

### `Choice:get`

```titan signature
function Choice:get(): T
```

The currently chosen option. Complexity: O(1).

Returns: Chosen value of type `T`.

### `Choice:set`

```titan signature
function Choice:set(option: T)
```

Select `option`. Complexity: O(options).

- `option`: One of this choice's options.

Raises `cui.Error` (`forms.Choice:set`) if `option` is not one of this choice's options.

### `Choice:index`

```titan signature
function Choice:index(): integer
```

1-based position of the chosen option. Complexity: O(1).

Returns: 1-based index in `1..#options`.

### `Choice:labels`

```titan signature
function Choice:labels(): {string}
```

A fresh mutable copy of the option labels for low-level widgets that require `{string}` (such as `navigation.tabs`). Call once when initializing screen state and keep the Array; changes to the returned Array do not affect the choice. Complexity: O(options).

Returns: A new `{string}` owned by the caller.

### `Choice:pick`

```titan signature
function Choice:pick(changed: boolean, index: integer): boolean
```

Apply the `(changed, index)` pair returned by any index-based widget (such as `navigation.tabs`). Out-of-range indexes and no-op selections are ignored.

- `changed`: Whether the widget reported a change.
- `index`: 1-based index returned by the widget.

Returns: `true` if the choice changed to a different option.

### `Choice:segmented`

```titan signature
function Choice:segmented(ui: cui.Context, id: string, size: cui.ControlSize?, full_width: boolean,
                          icons: {string}?): boolean
```

Draw a `controls.segmented` control bound to this choice.

- `ui`: Current frame's `cui.Context`.
- `id`: Widget id.
- `size`: Optional `cui.SIZE_*`.
- `full_width`: Stretch segments to fill available width.
- `icons`: Optional parallel Array of icon strings (`#icons == #options`).

Returns: `true` if the choice changed this frame.

### `Choice:radio_group`

```titan signature
function Choice:radio_group(ui: cui.Context, id: string): boolean
```

Draw a `controls.radio_group` bound to this choice.

- `ui`: Current frame's `cui.Context`.
- `id`: Widget id.

Returns: `true` if the choice changed this frame.

### `Choice:select`

```titan signature
function Choice:select(ui: cui.Context, id: string, label: string?, searchable: boolean,
                       disabled: boolean, width: cui.Size?): boolean
```

Draw an `inputs.select` dropdown bound to this choice.

- `ui`: Current frame's `cui.Context`.
- `id`: Widget id.
- `label`: Optional label above the select.
- `searchable`: Include a search input inside the open dropdown.
- `disabled`: Render disabled.
- `width`: Optional width.

Returns: `true` if the choice changed this frame.

## Form

### `Form`

```titan signature
record Form
end
```

A vertical collection of fields with validation checks and optional submit button. Every field builder returns the live `cui` state object (`cui.TextBuffer`, `cui.Bool`, `cui.Double`, or `Choice<|T|>`) that stores the value directly—the form never copies values out. Each registered field and custom `row` is built inside its own private id scope, so fields with identical labels (for example, two `"Enabled"` switches with different descriptions) or custom rows sharing child widget ids stay independent. Validation messages stay hidden until the first submit attempt (`Form:show` submission or `Form:submit`), then update live until `Form:reset`.

While `Form:show`, a validation check, or `Form:reset` runs, adding fields or calling `reset` raises `cui.Error`. Calling `Form:is_valid` or `Form:submit` from inside a check or a `reset` hook raises `cui.Error`; calling `Form:submit` from a custom row's `build` callback is allowed.

### `Form.new`

```titan signature
function Form.new(): Form
```

Create an empty form with no fields.

Returns: An empty `Form`.

### `Form:text`

```titan signature
function Form:text(label: string, value: string?, placeholder: string?, required: boolean,
                   password: boolean, validate: (function (string): string?)?): cui.TextBuffer
```

Append a text input field (`inputs.input`) filling the form width. Pressing Enter inside the field triggers form submission.

- `label`: Field label.
- `value`: Initial text (default `""`); restored by `Form:reset`.
- `placeholder`: Optional placeholder when empty.
- `required`: When `true`, an empty buffer fails validation with `"<label> is required"`.
- `password`: Mask entered characters.
- `validate`: Optional validator returning an error message string, or `nil` when valid.

Returns: Live `cui.TextBuffer` holding the field's text.

Raises `cui.Error` (`forms.Form:text`) if the form is being shown, checked, or reset.

### `Form:toggle`

```titan signature
function Form:toggle(label: string, value: boolean, description: string?): cui.Bool
```

Append a switch (`controls.switch`).

- `label`: Switch label.
- `value`: Initial boolean value; restored by `Form:reset`.
- `description`: Optional secondary text under the label.

Returns: Live `cui.Bool` cell holding the toggle state.

Raises `cui.Error` (`forms.Form:toggle`) if the form is being shown, checked, or reset.

### `Form:number`

```titan signature
function Form:number(label: string, min: float, max: float, value: float?, step: float?,
                     decimals: integer?): cui.Double
```

Append a numeric stepper input (`inputs.number`) filling the form width.

- `label`: Field label.
- `min`: Minimum value.
- `max`: Maximum value.
- `value`: Initial value (defaults to `min`); restored by `Form:reset`.
- `step`: Optional button and arrow-key increment.
- `decimals`: Optional decimal places shown.

Returns: Live `cui.Double` cell holding the number.

Raises `cui.Error` (`forms.Form:number`) if the form is being shown, checked, or reset.

### `Form:choice`

```titan signature
function Form:choice<|T|>(label: string, choice: Choice<|T|>): Choice<|T|>
```

Append a select dropdown bound to `choice`, filling the form width. Captures `choice:get()` at registration time so `Form:reset` restores that value.

- `label`: Field label.
- `choice`: Existing `Choice<|T|>`.

Returns: The same `choice` passed in.

Raises `cui.Error` (`forms.Form:choice`) if the form is being shown, checked, or reset.

### `Form:row`

```titan signature
function Form:row(build: function (cui.Context), check: (function (): string?)?,
                  reset: (function ())?)
```

Append a custom row built by your own widgets.

- `build`: Builder called inside the form's column and id scope. May call `Form:submit()`.
- `check`: Optional validator returning an error string (rendered below the row in `cui.COLOR_DANGER` after the first submit attempt), or `nil`.
- `reset`: Optional hook called by `Form:reset` in field order (cannot call `reset`, `is_valid`, `submit`, or add fields).

Raises `cui.Error` (`forms.Form:row`) if the form is being shown, checked, or reset.

### `Form:is_valid`

```titan signature
function Form:is_valid(): boolean
```

Run field checks in registration order, stopping at the first failure, without enabling error display.

Returns: `true` if every check passes.

Raises `cui.Error` (`forms.Form:is_valid`) if a check or `Form:reset` is already running.

### `Form:submit`

```titan signature
function Form:submit(): boolean
```

Trigger a submit attempt from your own button (`if controls.button(ui, "Save") and form:submit() then ... end`), including from inside a custom `Form:row` builder. Marks the form as attempted so validation messages appear on subsequent frames until `Form:reset`.

Returns: `true` if every check passes.

Raises `cui.Error` (`forms.Form:submit`) if a check or `Form:reset` is already running.

### `Form:reset`

```titan signature
function Form:reset()
```

Restore every field to its initial value, invoke each custom row's `reset` hook in registration order, and hide validation messages. If a field reset raises (for instance, a `TextBuffer` currently leased to a callback-capable CUI widget raises `text_buffer.leased`), earlier fields remain reset and the error propagates.

Raises `cui.Error` (`forms.Form:reset`) if the form is being shown, checked, or already being reset (preventing recursive resets from custom `reset` hooks).

### `Form:show`

```titan signature
function Form:show(ui: cui.Context, id: string, submit: string?, gap: float?): boolean
```

Draw all registered fields inside a `layout.column` and `ui:id_scope(id, ...)`, followed by a primary submit button when `submit ~= nil`. Pressing Enter in a text field or clicking the submit button marks the form attempted and runs every check.

- `ui`: Current frame's `cui.Context`.
- `id`: Widget id scope for the form.
- `submit`: Optional label for a primary submit button (`nil` omits the button).
- `gap`: Vertical spacing between fields in points (default `12.0`).

Returns: `true` on the frame the form was submitted via its button or Enter and every check passed.

Raises `cui.Error` (`forms.Form:show`) if the form is already being shown, checked, or reset.
