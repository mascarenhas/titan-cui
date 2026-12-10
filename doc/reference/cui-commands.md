# `cui.commands` reference

A searchable command palette over [`cui.overlay`](cui-overlay.md) where each command carries its own Titan action closure instead of an integer command id. Available on both native and browser targets.

For shared callback and locking rules, see [Model views](../explanation/model-views.md). For usage examples, see [Build validated forms, typed choices, and command palettes](../how-to/forms-and-palettes.md).

```titan signature
local commands = import "cui.commands"
```

## Declarations

### `Palette`

```titan signature
record Palette
end
```

A command palette holding an ordered list of commands and their closures, plus its open/closed state.

### `Palette.new`

```titan signature
function Palette.new(): Palette
```

Create an empty, closed palette.

Returns: A `Palette`.

### `Palette:add`

```titan signature
function Palette:add(title: string, run: function (), icon: string?, group: string?,
                     shortcut: string?)
```

Append a command to the palette. The palette keeps a strong reference to `run` until `Palette:clear` or until the palette is collected.

- `title`: Command title matched by the palette's search box.
- `run`: Action invoked when the user chooses the command, after the palette has closed.
- `icon`: Optional icon string shown before `title`.
- `group`: Optional group heading under which the command appears.
- `shortcut`: Optional display string shown on the right (such as `"Ctrl+S"`). Informational only; does not register a global shortcut.

### `Palette:clear`

```titan signature
function Palette:clear()
```

Remove every registered command and release its closure.

### `Palette:open`

```titan signature
function Palette:open()
```

Mark the palette open so the next `Palette:show` draws it.

### `Palette:close`

```titan signature
function Palette:close()
```

Mark the palette closed and reset its search query and highlight for the next `Palette:open`.

### `Palette:is_open`

```titan signature
function Palette:is_open(): boolean
```

Whether the palette is currently open.

Returns: `true` while open.

### `Palette:show`

```titan signature
function Palette:show(ui: cui.Context, id: string, mods: integer?, key: cui.Key?): boolean
```

Open the palette when the shortcut `mods` + `key` is pressed (when both are provided), and draw it via `overlay.command_palette` inside `ui:id_scope(id, ...)` while open. Because CUI stores palette state under a fixed internal name within the active id scope, two distinct palettes must pass distinct `id` strings. Closing the palette programmatically via `Palette:close` resets its search query and highlight before the next session opens.

When the user chooses a command, `Palette:show` closes the palette first and then calls the command's `run` closure. Inside `run`, calling `add`, `clear`, `open`, or `close` is allowed (for example, to reopen a sub-menu palette on the next frame), while calling `show` recursively raises `cui.Error`.

- `ui`: Current frame's `cui.Context`.
- `id`: Widget id scope for this palette.
- `mods`: Optional `cui.MOD_*` bitmask for the opening shortcut.
- `key`: Optional `cui.KEY_*` key for the opening shortcut.

Returns: `true` on the frame a command ran; `false` otherwise.

Raises `cui.Error` (`commands.Palette:show`) if this palette is already inside `show` (for instance, called recursively from a command's `run` closure).
