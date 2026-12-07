# `cui.inputs` reference

Text fields backed by `cui.TextBuffer`, number fields, and select lists (Phase 1 slice). Indexes are 1-based; `0` means no selection.

```titan
local inputs = import "cui.inputs"
```

## Declarations

### `input`

```titan
function input(ui: cui.Context, id: string, buffer: cui.TextBuffer, label: string?, placeholder: string?,
               icon: string?, hint: string?, error: string?, password: boolean, disabled: boolean,
               clearable: boolean, autofocus: boolean, read_only: boolean, size: cui.ControlSize?,
               width: cui.Size?, height: float?, prefix: string?, suffix: string?): integer
```

Single-line text field.

- `id`: Identity.
- `buffer`: Text storage, edited in place.
- `label`: Label above the field.
- `placeholder`: Shown while empty.
- `icon`: Leading icon.
- `hint`: Helper text below.
- `error`: Error text below (red).
- `password`: Show dots, with an eye button that reveals the text.
- `disabled`: Greyed out, takes no input.
- `clearable`: Clear button when not empty.
- `autofocus`: Take keyboard focus when first shown.
- `read_only`: Selectable but not editable.
- `size`: Control size.
- `width`: Field width.
- `height`: Text area height in points (negative fills the space).
- `prefix`: Muted text before the value.
- `suffix`: Muted text after the value.

Returns: `cui.CHANGED`/`cui.SUBMITTED`/`cui.FOCUSED`/`cui.BLURRED` bits.

### `textarea`

```titan
function textarea(ui: cui.Context, id: string, buffer: cui.TextBuffer, label: string?, placeholder: string?,
                  icon: string?, hint: string?, error: string?, password: boolean, disabled: boolean,
                  clearable: boolean, autofocus: boolean, read_only: boolean, size: cui.ControlSize?,
                  width: cui.Size?, height: float?, prefix: string?, suffix: string?): integer
```

Multi-line text area with word wrap.

Returns: `cui.CHANGED`/`cui.SUBMITTED`/`cui.FOCUSED`/`cui.BLURRED` bits.

### `search`

```titan
function search(ui: cui.Context, id: string, buffer: cui.TextBuffer, label: string?, placeholder: string?,
                icon: string?, hint: string?, error: string?, password: boolean, disabled: boolean,
                clearable: boolean, autofocus: boolean, read_only: boolean, size: cui.ControlSize?,
                width: cui.Size?, height: float?, prefix: string?, suffix: string?): integer
```

Search field with a search icon and a clear button.

Returns: `cui.CHANGED`/`cui.SUBMITTED`/`cui.FOCUSED`/`cui.BLURRED` bits.

### `number`

```titan
function number(ui: cui.Context, id: string, min: float, max: float, value: float?, value_cell: cui.Double?,
                label: string?, step: float?, decimals: integer?, disabled: boolean, width: cui.Size?,
                suffix: string?): (boolean, float)
```

Bounded number field; only complete finite drafts update the value.

- `id`: Identity.
- `min`: Minimum.
- `max`: Maximum.
- `value`: Current value (value form).
- `value_cell`: Persistent value (cell form).
- `label`: Label above the field.
- `step`: Increment of the - and + buttons.
- `decimals`: Digits shown after the decimal point.
- `disabled`: Greyed out, takes no input.
- `width`: Field width.
- `suffix`: Muted text after the value, e.g. "kg".

Returns: Changed, and the value after this frame.

### `select`

```titan
function select(ui: cui.Context, id: string, items: {string}, index: integer?, label: string?, placeholder: string?,
                icons: {string}?, searchable: boolean, disabled: boolean, width: cui.Size?): (boolean, integer)
```

Select (or searchable combobox) over string items.

- `id`: Identity.
- `items`: Option labels (empty labels stay valid strings).
- `index`: Selected option, 1-based (0 = none, shows the placeholder).
- `label`: Label above the field.
- `placeholder`: Shown while nothing is selected.
- `icons`: One icon per item (`""` for none).
- `searchable`: Filter options by typing.
- `disabled`: Greyed out, takes no input.
- `width`: Field width.

Returns: Changed, and the selected index (1-based, 0 = none).

