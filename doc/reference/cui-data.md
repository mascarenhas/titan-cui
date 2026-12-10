# `cui.data`

Tables, data grids, tree tables, lists, code, logs, terminals and diffs.

Data display components. Large tables are virtualized: build only the rows in the visible range each begin call returns.

```titan signature
local data = import "cui.data"
```

This page is generated from CUI 1.5.0 (`gen/cui-api.json`, `gen/cui-abi.json`) by `tools/gen_cui_bindings.lua`. Every option is an optional named parameter; out-parameters come back as extra results after the C return value. Indexes are 1-based (0 = none) unless a parameter says otherwise.

Each function lists its *wrapper result allocations*: the Titan heap objects the binding creates for its results (returned arrays, strings and result records) and, for the functions without a `ui`, its temporary owned C arrays. They do not include CUI's own frame-arena and widget-state memory, the native storage of open scopes and callbacks, or what your callbacks allocate.

## Records

### `CodeEditorResult`

C struct `data.CodeEditorResult`.

```titan signature
record CodeEditorResult
  changed: boolean
  refused: boolean
  focused: boolean
  cursor: integer
  anchor: integer
  line: integer
  column: integer
  line_count: integer
  length: integer
  bracket: integer
  bracket_match: integer
  find_matches: integer
  find_index: integer
end
```

C: `cui_code_editor_result` (`include/cui/cui.h`)

### `CurveKey`

C struct `data.CurveKey`.

```titan signature
record CurveKey
  x: float
  y: float
  in_dx: float
  in_dy: float
  out_dx: float
  out_dy: float
  mode: integer
end
```

C: `cui_curve_key` (`include/cui/cui.h`)

### `CurveResult`

C struct `data.CurveResult`.

```titan signature
record CurveResult
  changed: boolean
  added: integer
  removed: integer
  selected: integer
  hovered: boolean
  hover_x: float
  hover_y: float
end
```

C: `cui_curve_result` (`include/cui/cui.h`)

### `DiffHunk`

A change between two texts, from `data.diff_compute`: old lines `old_start` to `old_start + old_count - 1` became new lines `new_start` to `new_start + new_count - 1`, numbered from 0 as in CUI (lines are coordinates, not list indexes); a pure insertion has `old_count` 0 and goes before old line `old_start`.

```titan signature
record DiffHunk
  old_start: integer
  old_count: integer
  new_start: integer
  new_count: integer
end
```

C: `cui_diff_hunk` (`include/cui/cui.h`)

### `DiffRange`

A word mark within one line, from `data.diff_words`: `length` bytes from byte offset `start` (0-based, as in CUI).

```titan signature
record DiffRange
  start: integer
  length: integer
end
```

C: `cui_diff_range` (`include/cui/cui.h`)

### `DiffResult`

C struct `data.DiffResult`.

```titan signature
record DiffResult
  added: integer
  removed: integer
  changes: integer
  current: integer
  current_changed: boolean
  mode: cui.DiffMode
  folds: integer
  hidden: integer
  recomputed: boolean
  approximate: boolean
end
```

C: `cui_diff_result` (`include/cui/cui.h`)

### `DiffRow`

C struct `data.DiffRow`.

```titan signature
record DiffRow
  kind: cui.DiffRowKind
  old_line: integer
  new_line: integer
  change: integer
  hidden: integer
end
```

C: `cui_diff_row` (`include/cui/cui.h`)

### `DiffStats`

C struct `data.DiffStats`.

```titan signature
record DiffStats
  added: integer
  removed: integer
  hunks: integer
  old_lines: integer
  new_lines: integer
  approximate: boolean
end
```

C: `cui_diff_stats` (`include/cui/cui.h`)

### `FileBrowserResult`

C struct `data.FileBrowserResult`.

```titan signature
record FileBrowserResult
  picked: string?
  selected: string?
  navigated: boolean
  error: boolean
end
```

C: `cui_file_browser_result` (`include/cui/cui.h`)

### `FilterField`

Filter bar: a search field, a chip per active filter (click it to pick values) and "+ Filter" to add one. selected[i] is a bit mask of the chosen options of fields[i]. Returns true when anything changed.

```titan signature
record FilterField
  name: string?
  icon: string?
  options: {string}?
end
```

C: `cui_filter_field` (`include/cui/cui.h`)

### `FlameResult`

C struct `data.FlameResult`.

```titan signature
record FlameResult
  selection_changed: boolean
  view_changed: boolean
  hovered: integer
  zoomed: integer
end
```

C: `cui_flame_result` (`include/cui/cui.h`)

### `FlameSpan`

Flame graph / profiler timeline: time runs left to right, call depth top to bottom (row d holds the spans at depth d). You own the spans, the view and the selection; the component pans and zooms `view` and writes `selected`.

```titan signature
record FlameSpan
  name: string?
  start: float
  end_: float
  depth: integer
  color_key: integer
end
```

C: `cui_flame_span` (`include/cui/cui.h`)

### `FlameView`

C struct `data.FlameView`.

```titan signature
record FlameView
  start: float
  end_: float
  scroll: float
end
```

C: `cui_flame_view` (`include/cui/cui.h`)

### `GradientResult`

C struct `data.GradientResult`.

```titan signature
record GradientResult
  changed: boolean
  added: integer
  removed: integer
  selected: integer
end
```

C: `cui_gradient_result` (`include/cui/cui.h`)

### `GridColumn`

A virtualized table for large data: sticky header, resizable and sortable columns, checkbox selection (click, Ctrl+click, Shift+click, Ctrl+A), keyboard navigation and editable cells. Build only the rows in [first, last):

```titan signature
record GridColumn
  title: string?
  width: float?
  align: cui.TextAlign?
  sortable: boolean
  fixed: boolean
  priority: integer?
  descending_first: boolean
end
```

C: `cui_grid_column` (`include/cui/cui.h`)

### `HexRange`

Hex viewer: offsets, bytes in hex and the same bytes as ASCII, in the code font, for binary tools, emulators and debuggers. You own the bytes (they are read during the call, never kept) and, optionally, the selection:

```titan signature
record HexRange
  offset: integer?
  length: integer?
  tone: cui.Tone?
  label: string?
end
```

C: `cui_hex_range` (`include/cui/cui.h`)

### `HexSelection`

The selected bytes. length 0 means nothing is selected; cursor is the byte the keys move from and is one end of a selection. Set it yourself to select from code.

```titan signature
record HexSelection
  start: integer
  length: integer
  cursor: integer
end
```

C: `cui_hex_selection` (`include/cui/cui.h`)

### `HexResult`

C struct `data.HexResult`.

```titan signature
record HexResult
  selection: HexSelection
  selection_changed: boolean
  edited: boolean
  edit_offset: integer
  edit_length: integer
  hovered: integer
  copied: boolean
end
```

C: `cui_hex_result` (`include/cui/cui.h`)

### `LogBuffer`

A ring of log lines in storage it owns (`data.log_view`); appending never allocates.

```titan signature
record LogBuffer
end
```

C: `cui_log_buffer` (`include/cui/cui.h`)

### `PathBarResult`

C struct `data.PathBarResult`.

```titan signature
record PathBarResult
  clicked: integer
  submitted: string?
  editing: boolean
end
```

C: `cui_path_bar_result` (`include/cui/cui.h`)

### `TableColumn`

Table: sortable headers and selectable rows show keyboard focus.

```titan signature
record TableColumn
  title: string?
  width: cui.Size?
  align: cui.TextAlign?
  sortable: boolean
  descending_first: boolean
end
```

C: `cui_table_column` (`include/cui/cui.h`)

### `TableSort`

C struct `data.TableSort`.

```titan signature
record TableSort
  column: integer
  descending: boolean
end
```

C: `cui_table_sort` (`include/cui/cui.h`)

### `TerminalBuffer`

Terminal output with ANSI colors in storage it owns (`data.terminal`); writing never allocates.

```titan signature
record TerminalBuffer
end
```

C: `cui_terminal_buffer` (`include/cui/cui.h`)

### `TerminalResult`

C struct `data.TerminalResult`.

```titan signature
record TerminalResult
  command: string?
  interrupt: boolean
end
```

C: `cui_terminal_result` (`include/cui/cui.h`)

### `TextMark`

a highlighted range of bytes: color 0 is the accent, 1 to 6 the series colors

```titan signature
record TextMark
  start: integer?
  end_: integer?
  color: integer?
end
```

C: `cui_text_mark` (`include/cui/cui.h`)

### `TimelineClip`

C struct `data.TimelineClip`.

```titan signature
record TimelineClip
  start: float
  end_: float
  offset: float
  name: string?
  selected: boolean
end
```

C: `cui_timeline_clip` (`include/cui/cui.h`)

### `TimelineEditorResult`

C struct `data.TimelineEditorResult`.

```titan signature
record TimelineEditorResult
  changed: boolean
  time_changed: boolean
  scrubbing: boolean
  play_toggled: boolean
  selection_changed: boolean
  view_changed: boolean
  keys_moved: boolean
  added_track: integer
  added_key: integer
  removed_keys: integer
  removed_clips: integer
  clip_track: integer
  clip: integer
  toggled: integer
  current_track: integer
  current_key: integer
  hovered_track: integer
  hovered_key: integer
end
```

C: `cui_timeline_editor_result` (`include/cui/cui.h`)

### `TimelineTrack`

C struct `data.TimelineTrack`.

```titan signature
record TimelineTrack
  name: string?
  icon: string?
  depth: integer
  collapsed: boolean
  muted: boolean
  locked: boolean
  color: integer
  keys: {CurveKey}
  key_capacity: integer
  key_selected: {boolean}
  clips: {TimelineClip}
end
```

C: `cui_timeline_track` (`include/cui/cui.h`)

### `TimelineView`

C struct `data.TimelineView`.

```titan signature
record TimelineView
  start: float
  end_: float
  scroll: float
end
```

C: `cui_timeline_view` (`include/cui/cui.h`)

### `TreeNode`

C struct `data.TreeNode`.

```titan signature
record TreeNode
  parent: integer
  first_child: integer
  next_sibling: integer
  flags: integer
end
```

C: `cui_tree_node` (`include/cui/cui.h`)

### `TreeTableEvents`

C struct `data.TreeTableEvents`.

```titan signature
record TreeTableEvents
  activated: integer
  expanded: integer
  collapsed: integer
  load: {integer}
  selection_changed: boolean
  sort_changed: boolean
  dropped: {integer}
  drop_target: integer
  drop_where: integer
end
```

C: `cui_tree_table_events` (`include/cui/cui.h`)

## Functions

### `begin_accordion`

Accordion / disclosure. Call `end_accordion` only when it returns true.

```titan signature
function begin_accordion(ui: cui.Context, title: string, open: boolean?, open_cell: cui.Bool?): (boolean, boolean)
```

- `open`: value form
- `open_cell`: persistent `open` (cell form)

Returns: the updated `open`.

C: `cui_accordion_begin` (`cui.h`). Wrapper result allocations: none.

### `end_accordion`

Ends the scope opened by `begin_accordion`.

```titan signature
function end_accordion(ui: cui.Context)
```

C: `cui_accordion_end` (`cui.h`). Wrapper result allocations: none.

### `accordion`

Accordion / disclosure. The closure form of `begin_accordion`/`end_accordion`: `body` runs only when the scope opens.

```titan signature
function accordion(ui: cui.Context, title: string, body: function(), open: boolean?,
                   open_cell: cui.Bool?): (boolean, boolean)
```

- `body`: builds the scope's content
- `open`: value form
- `open_cell`: persistent `open` (cell form)

Returns: the updated `open`.

C: `cui_accordion_begin` (`cui.h`). Wrapper result allocations: none.

### `code_block`

Code block with syntax highlighting (lang: "c", "cpp", "js", "ts", "python", "rust", "go", "json", "shell", "sql", "lua", "titan", or "text" for none), line numbers, a title bar and a copy button.

```titan signature
function code_block(ui: cui.Context, id: string, code: string, lang: string?, title: string?, line_numbers: boolean,
                    highlight_from: integer?, highlight_to: integer?, max_height: float?, size: float?,
                    no_header: boolean)
```

- `lang`: "c", "cpp", "js", "ts", "python", "rust", "go", "json", "shell", "sql", "lua", "titan" or "text" (no colors); shown in the title bar
- `title`: e.g. a file name
- `line_numbers`: a column of line numbers on the left
- `highlight_from`: 1 based line range to emphasize
- `highlight_to`: 1 based line range to emphasize
- `max_height`: scrolls beyond this, default none
- `size`: font size, default 13
- `no_header`: no title bar, even with a lang

C: `cui_code_block_ex` (`cui.h`). Wrapper result allocations: none.

### `code_editor`

CUI component.

```titan signature
function code_editor(ui: cui.Context, id: string, buffer: cui.TextBuffer, lang: string?, width: cui.Size?,
                     height: float?, size: float?, tab_size: integer?, use_tabs: boolean, read_only: boolean,
                     no_line_numbers: boolean, autofocus: boolean, placeholder: string?, marks: {TextMark}?,
                     into: CodeEditorResult?): CodeEditorResult
```

- `buffer`: edited in place
- `lang`: as data.code_block: "c", "cpp", "js", "ts", "python", "rust", "go", "json", "shell", "sql", "lua", "titan"; "text" for none
- `width`: default fill
- `height`: default 320; negative fills the space
- `size`: font size, default 13
- `tab_size`: columns per indentation level, default 4
- `use_tabs`: indent with tab characters instead of spaces
- `read_only`: Shows the value but does not let it be edited.
- `no_line_numbers`: hides the gutter of line numbers
- `autofocus`: Takes the keyboard focus when it first appears.
- `placeholder`: shown while the text is empty
- `marks`: ranges to highlight (search results, regex matches), sorted by start
- `into`: record to fill instead of a new one

Returns: what happened this frame (written into `into` when given).

C: `cui_code_editor_ex` (`cui.h`). Wrapper result allocations: a result record unless `into` is given.

### `code_editor_find`

Opens the find bar with `query` and selects the next match; `nil` closes the bar.

```titan signature
function code_editor_find(ui: cui.Context, id: string, query: string?)
```

C: `cui_code_editor_find` (`cui.h`). Wrapper result allocations: none.

### `code_editor_goto`

On the editor's next frame: put the caret at a line and column (1 based), focus the editor and scroll there.

```titan signature
function code_editor_goto(ui: cui.Context, id: string, line: integer, column: integer)
```

C: `cui_code_editor_goto` (`cui.h`). Wrapper result allocations: none.

### `code_editor_select`

On the next frame: select bytes anchor..cursor, focus and scroll there.

```titan signature
function code_editor_select(ui: cui.Context, id: string, anchor: integer, cursor: integer)
```

C: `cui_code_editor_select` (`cui.h`). Wrapper result allocations: none.

### `curve_editor`

CUI component.

```titan signature
function curve_editor(ui: cui.Context, id: string, keys: {CurveKey}, capacity: integer, x_min: float?, x_max: float?,
                      y_min: float?, y_max: float?, width: cui.Size?, height: float?, x_format: string?,
                      y_format: string?, x_label: string?, y_label: string?, selected: integer?, snap: boolean,
                      show_playhead: boolean, playhead: float?, into: CurveResult?): (CurveResult, integer)
```

- `keys`: edited in place, at most `capacity` entries
- `x_min`: plotted range; both 0 = 0..1. Keys stay inside it
- `x_max`: plotted range; both 0 = 0..1. Keys stay inside it
- `y_min`: both 0 = 0..1; leave room above and below for overshoot
- `y_max`: both 0 = 0..1; leave room above and below for overshoot
- `width`: default fill
- `height`: plot height, default 220
- `x_format`: printf formats for labels and readouts, default from the grid step
- `y_format`: printf formats for labels and readouts, default from the grid step
- `x_label`: readout names, default "X" and "Y" (e.g. "Time", "Value")
- `y_label`: readout names, default "X" and "Y" (e.g. "Time", "Value")
- `selected`: the selected key or 0, kept by you; omitting it keeps it in the editor; 1-based
- `snap`: drags always snap to the grid (otherwise hold Shift)
- `show_playhead`: a marker at x = playhead
- `playhead`: x of the playhead marker, drawn when `show_playhead` is set
- `into`: record to fill instead of a new one

Returns: what happened this frame (written into `into` when given); the updated `selected` (1-based, `0` for none); `0` when `selected` is omitted.

C: `cui_curve_editor_ex` (`cui.h`). Wrapper result allocations: a result record unless `into` is given.

### `curve_eval`

The curve's value at x: exactly what the editor draws. keys sorted by x.

```titan signature
function curve_eval(keys: {CurveKey}, x: float): float
```

C: `cui_curve_eval` (`cui.h`). Wrapper result allocations: its temporary owned C arrays.

### `begin_data_grid`

Returns a visible range for the current row count, even after the grid shrinks. Call `end_data_grid` only when it returns true.

```titan signature
function begin_data_grid(ui: cui.Context, id: string, columns: {GridColumn}, row_count: integer, width: cui.Size?,
                         height: cui.Size?, row_height: float?, selected: {boolean}?, sort: TableSort?,
                         striped: boolean, cursor: integer?, hide_checkboxes: boolean,
                         anchor: integer?): (boolean, integer, integer)
```

- `width`: default fill
- `height`: default fill
- `row_height`: default 40
- `selected`: one bool per row; adds a checkbox column; edited in place
- `sort`: optional; a click on a sortable header updates it and the header shows its arrow. Sort the rows yourself; updated in place
- `striped`: Shades every other row.
- `cursor`: the keyboard row, optional; setting it scrolls that row into view; 1-based, `0` for none
- `hide_checkboxes`: with selected: rows still select (click, Shift, Ctrl) but no checkbox column
- `anchor`: the row Shift ranges start from, optional (in and out like cursor); 1-based, `0` for none

Returns: `first` (1-based, `0` for none); `last`.

C: `cui_data_grid_begin_ex` (`cui.h`). Wrapper result allocations: none.

### `end_data_grid`

Ends the scope opened by `begin_data_grid`.

```titan signature
function end_data_grid(ui: cui.Context): (integer, integer)
```

Returns: `cursor` after the scope's end (1-based, `0` for none); `0` when `cursor` is omitted; `anchor` after the scope's end (1-based, `0` for none); `0` when `anchor` is omitted.

C: `cui_data_grid_end` (`cui.h`). Wrapper result allocations: none.

### `data_grid`

Returns a visible range for the current row count, even after the grid shrinks. The closure form of `begin_data_grid`/`end_data_grid`: `body` runs only when the scope opens.

```titan signature
function data_grid(ui: cui.Context, id: string, columns: {GridColumn}, row_count: integer, body: function(),
                   width: cui.Size?, height: cui.Size?, row_height: float?, selected: {boolean}?, sort: TableSort?,
                   striped: boolean, cursor: integer?, hide_checkboxes: boolean,
                   anchor: integer?): (boolean, integer, integer, integer, integer)
```

- `body`: builds the scope's content
- `width`: default fill
- `height`: default fill
- `row_height`: default 40
- `selected`: one bool per row; adds a checkbox column; edited in place
- `sort`: optional; a click on a sortable header updates it and the header shows its arrow. Sort the rows yourself; updated in place
- `striped`: Shades every other row.
- `cursor`: the keyboard row, optional; setting it scrolls that row into view; 1-based, `0` for none
- `hide_checkboxes`: with selected: rows still select (click, Shift, Ctrl) but no checkbox column
- `anchor`: the row Shift ranges start from, optional (in and out like cursor); 1-based, `0` for none

Returns: `first` (1-based, `0` for none); `last`; `cursor` after the scope's end (1-based, `0` for none); `0` when `cursor` is omitted; `anchor` after the scope's end (1-based, `0` for none); `0` when `anchor` is omitted.

C: `cui_data_grid_begin_ex` (`cui.h`). Wrapper result allocations: none.

### `data_grid_with`

A virtualized data grid as a managed scope: `body` builds the rows in view, from `first` to `last` (inclusive), with data.data_grid_row and the cell calls. The closure form of `begin_data_grid`/`end_data_grid`: `body` runs only when the scope opens. `body` receives what `begin_data_grid` returns after its admission, so a body can use them inside the managed scope.

```titan signature
function data_grid_with(ui: cui.Context, id: string, columns: {GridColumn}, row_count: integer,
                        body: function(integer, integer), width: cui.Size?, height: cui.Size?, row_height: float?,
                        selected: {boolean}?, sort: TableSort?, striped: boolean, cursor: integer?,
                        hide_checkboxes: boolean, anchor: integer?): (boolean, integer, integer, integer, integer)
```

- `body`: builds the scope's content; it receives `first` (1-based, `0` for none), then `last`
- `width`: default fill
- `height`: default fill
- `row_height`: default 40
- `selected`: one bool per row; adds a checkbox column; edited in place
- `sort`: optional; a click on a sortable header updates it and the header shows its arrow. Sort the rows yourself; updated in place
- `striped`: Shades every other row.
- `cursor`: the keyboard row, optional; setting it scrolls that row into view; 1-based, `0` for none
- `hide_checkboxes`: with selected: rows still select (click, Shift, Ctrl) but no checkbox column
- `anchor`: the row Shift ranges start from, optional (in and out like cursor); 1-based, `0` for none

Returns: `first` (1-based, `0` for none); `last`; `cursor` after the scope's end (1-based, `0` for none); `0` when `cursor` is omitted; `anchor` after the scope's end (1-based, `0` for none); `0` when `anchor` is omitted.

C: `cui_data_grid_begin_ex` (`cui.h`). Wrapper result allocations: none.

### `data_grid_cell`

next cell; put components inside

```titan signature
function data_grid_cell(ui: cui.Context)
```

C: `cui_data_grid_cell` (`cui.h`). Wrapper result allocations: none.

### `data_grid_cell_edit`

Editable text cell: double click (or Enter on the cursor row) to edit, Enter or clicking away commits, Esc reverts.

```titan signature
function data_grid_cell_edit(ui: cui.Context, buffer: cui.TextBuffer): boolean
```

- `buffer`: edited in place

C: `cui_data_grid_cell_edit` (`cui.h`). Wrapper result allocations: none.

### `data_grid_cell_text`

CUI component.

```titan signature
function data_grid_cell_text(ui: cui.Context, text: string)
```

C: `cui_data_grid_cell_text` (`cui.h`). Wrapper result allocations: none.

### `data_grid_edit`

The same editable text, inside the current cell (after an avatar, say).

```titan signature
function data_grid_edit(ui: cui.Context, buffer: cui.TextBuffer): boolean
```

- `buffer`: edited in place

C: `cui_data_grid_edit` (`cui.h`). Wrapper result allocations: none.

### `data_grid_row`

true when the row was clicked

```titan signature
function data_grid_row(ui: cui.Context, row: integer): boolean
```

- `row`: a row of the open grid, 1 to the `row_count` its begin was given; 1-based

C: `cui_data_grid_row` (`cui.h`). Wrapper result allocations: none.

### `diff_compute`

CUI component.

```titan signature
function diff_compute(old_text: string, new_text: string, flags: integer,
                      cap: integer): (integer, {DiffHunk}, DiffStats)
```

- `cap`: capacity of `hunks`

C: `cui_diff_compute` (`cui.h`). Wrapper result allocations: its temporary owned C arrays, the returned array.

### `diff_view`

CUI component.

```titan signature
function diff_view(ui: cui.Context, id: string, old_text: string, new_text: string, mode: cui.DiffMode?,
                   language: string?, old_title: string?, new_title: string?, current: integer?, context: integer?,
                   no_fold: boolean, ignore_eol: boolean, split_min_width: float?, width: cui.Size?, height: float?,
                   size: float?, into: DiffResult?): (DiffResult, integer)
```

- `mode`: One of `cui.DIFF_SPLIT` or `cui.DIFF_INLINE`.
- `language`: syntax colors, as data.code_block: "c", "js", "python", ...
- `old_title`: a header above the sides, e.g. file names, with the +/- summary
- `new_title`: a header above the sides, e.g. file names, with the +/- summary
- `current`: the selected change, read and written (may be omitted); set it to scroll to a change; 1-based, `0` for none
- `context`: unchanged lines kept beside each change, default 3
- `no_fold`: show every unchanged line
- `ignore_eol`: "\r\n" equals "\n", and a missing final newline does not count
- `split_min_width`: below this width split shows inline, default 560
- `width`: default fill
- `height`: default: the rows, up to 420; negative fills the space
- `size`: font size, default 12
- `into`: record to fill instead of a new one

Returns: what happened this frame (written into `into` when given); the updated `current` (1-based, `0` for none); `0` when `current` is omitted.

C: `cui_diff_view_ex` (`cui.h`). Wrapper result allocations: a result record unless `into` is given.

### `diff_view_rows`

CUI component.

```titan signature
function diff_view_rows(ui: cui.Context, id: string, cap: integer, first: integer): (integer, {DiffRow})
```

- `cap`: capacity of `rows`
- `first`: 1-based, `0` for none

C: `cui_diff_view_rows` (`cui.h`). Wrapper result allocations: the returned array.

### `diff_words`

CUI component.

```titan signature
function diff_words(old_line: string, new_line: string, cap: integer): (boolean, {DiffRange}, {DiffRange})
```

- `cap`: capacity of `old_ranges`

C: `cui_diff_words` (`cui.h`). Wrapper result allocations: its temporary owned C arrays, the returned array, the returned array.

### `file_browser`

path: the folder shown, yours; the browser writes it as you move around.

```titan signature
function file_browser(ui: cui.Context, id: string, path: cui.TextBuffer, width: cui.Size?, height: cui.Size?,
                      filter: string?, folders_only: boolean, hidden: boolean, no_places: boolean, places: {string}?,
                      list: (function(string, boolean): {cui.FileEntry})?, max_entries: integer?,
                      into: FileBrowserResult?): FileBrowserResult
```

- `path`: edited in place
- `width`: default fill and 380
- `height`: default fill and 380
- `filter`: patterns that files must match, e.g. "*.png;*.jpg"; folders always show
- `folders_only`: lists folders and leaves the files out
- `hidden`: show hidden files
- `no_places`: the sidebar of places
- `places`: full paths for the scrollable sidebar, each shown by its last part
- `list`: function that lists a folder; set it to browse something other than the local disk
- `max_entries`: default 20,000
- `into`: record to fill instead of a new one

Returns: what happened this frame (written into `into` when given).

C: `cui_file_browser_ex` (`cui.h`). Wrapper result allocations: a result record unless `into` is given.

### `file_picker`

True once, with the chosen path in out, when the dialog is confirmed; `open` turns false then, or on Cancel and Esc.

```titan signature
function file_picker(ui: cui.Context, id: string, out: cui.TextBuffer, open: boolean?, open_cell: cui.Bool?,
                     title: string?, save: boolean, folders: boolean, start: string?, name: string?, filter: string?,
                     filter_label: string?, list: (function(string, boolean): {cui.FileEntry})?): (boolean, boolean)
```

- `out`: edited in place
- `open`: value form
- `open_cell`: persistent `open` (cell form)
- `title`: default "Open", "Save" or "Choose a folder"
- `save`: a name field and Save
- `folders`: choose a folder
- `start`: the folder to start in, default the current directory
- `name`: save: the name to start with
- `filter`: e.g. "*.png;*.jpg"
- `filter_label`: e.g. "Images"
- `list`: function that lists a folder; omitted, the picker lists the local disk

Returns: the updated `open`.

C: `cui_file_picker_ex` (`cui.h`). Wrapper result allocations: none.

### `filter_bar`

CUI component.

```titan signature
function filter_bar(ui: cui.Context, id: string, fields: {FilterField}, search: cui.TextBuffer,
                    selected: integer?): (boolean, integer)
```

- `search`: edited in place

Returns: the updated `selected`.

C: `cui_filter_bar` (`cui.h`). Wrapper result allocations: none.

### `flame_graph`

Flame graph of `spans`. `selected` is the selected span (1-based, `0` for none) and comes back updated.

```titan signature
function flame_graph(ui: cui.Context, id: string, spans: {FlameSpan}, view: FlameView, selected: integer?,
                     width: cui.Size?, height: float?, row_height: float?, min_range: float?, colors: {cui.Color}?,
                     into: FlameResult?): (FlameResult, integer)
```

- `view`: updated in place
- `selected`: 1-based, `0` for none
- `width`: default fill
- `height`: default: fits the rows (up to 360)
- `row_height`: default 20
- `min_range`: deepest zoom in seconds, default 1e-8
- `colors`: span colors, theme tokens or RGBA, read during the call; omitted: the six series colors
- `into`: record to fill instead of a new one

Returns: what happened this frame (written into `into` when given); the updated `selected` (1-based, `0` for none).

C: `cui_flame_graph_ex` (`cui.h`). Wrapper result allocations: a result record unless `into` is given.

### `flame_sort`

Sorts spans into the order the graph needs: by depth, then start (longer first on ties).

```titan signature
function flame_sort(spans: {FlameSpan})
```

- `spans`: edited in place

C: `cui_flame_sort` (`cui.h`). Wrapper result allocations: its temporary owned C arrays.

### `flame_span_rect`

Where a span was drawn in the latest frame, in points (zero size when out of view). `flame` is the graph's id: `ui:last_id()` right after the call.

```titan signature
function flame_span_rect(ui: cui.Context, flame: integer, span: FlameSpan): cui.Rect
```

C: `cui_flame_span_rect` (`cui.h`). Wrapper result allocations: none.

### `gradient_editor`

CUI component.

```titan signature
function gradient_editor(ui: cui.Context, id: string, stops: {cui.GradientStop}, capacity: integer, width: cui.Size?,
                         height: float?, selected: integer?, into: GradientResult?): (GradientResult, integer)
```

- `stops`: edited in place, at most `capacity` entries
- `width`: default fill
- `height`: ramp height, default 28
- `selected`: the selected stop, kept by you; omitting it keeps it in the editor; 1-based, `0` for none
- `into`: record to fill instead of a new one

Returns: what happened this frame (written into `into` when given); the updated `selected` (1-based, `0` for none); `0` when `selected` is omitted.

C: `cui_gradient_editor_ex` (`cui.h`). Wrapper result allocations: a result record unless `into` is given.

### `gradient_eval`

The color at t: exactly what the ramp shows (each channel, alpha too, interpolated in sRGB between the stops on either side; the end colors continue past the first and last stop).

```titan signature
function gradient_eval(stops: {cui.GradientStop}, t: float): cui.Color
```

C: `cui_gradient_eval` (`cui.h`). Wrapper result allocations: its temporary owned C arrays.

### `hex_view`

Hex viewer over `data`. `sel` holds the selection and is updated in place.

```titan signature
function hex_view(ui: cui.Context, id: string, data: string, sel: HexSelection, width: cui.Size?, height: float?,
                  base: integer?, bytes_per_row: integer?, ranges: {HexRange}?, edit: integer?, no_ascii: boolean,
                  no_header: boolean, size: float?, into: HexResult?): (HexResult, integer)
```

- `sel`: updated in place
- `width`: default fill
- `height`: default: the rows, up to 320; negative fills the space
- `base`: address shown for byte 0 in the offset column
- `bytes_per_row`: 8, 16 (default) or 32
- `ranges`: byte ranges to highlight, each with a tone and a tooltip label
- `edit`: writable bytes to show and overwrite instead of data (usually the same memory), or `nil` for read only
- `no_ascii`: hide the ASCII column
- `no_header`: hide the column header (00 01 .. 0F)
- `size`: font size, default 12
- `into`: record to fill instead of a new one

Returns: what happened this frame (written into `into` when given); the updated `edit`; `0` when `edit` is omitted.

C: `cui_hex_view_ex` (`cui.h`). Wrapper result allocations: a result record unless `into` is given.

### `hex_view_goto`

Go to offset: on the view's next frame its cursor moves to offset, that byte becomes the selection and it scrolls into view (to the middle when it was out of sight).

```titan signature
function hex_view_goto(ui: cui.Context, id: string, offset: integer)
```

C: `cui_hex_view_goto` (`cui.h`). Wrapper result allocations: none.

### `begin_inspector`

Property inspector: labelled rows in folding groups, a label column on the left (drag the line between the columns to resize it) and an editor on the right. Call `end_inspector` only when it returns true.

```titan signature
function begin_inspector(ui: cui.Context, id: string, width: cui.Size?, label_width: float?): boolean
```

- `width`: default fill
- `label_width`: initial label column in points, default 38% of the width

C: `cui_inspector_begin_ex` (`cui.h`). Wrapper result allocations: none.

### `end_inspector`

Ends the scope opened by `begin_inspector`.

```titan signature
function end_inspector(ui: cui.Context)
```

C: `cui_inspector_end` (`cui.h`). Wrapper result allocations: none.

### `inspector`

Property inspector: labelled rows in folding groups, a label column on the left (drag the line between the columns to resize it) and an editor on the right. The closure form of `begin_inspector`/`end_inspector`: `body` runs only when the scope opens.

```titan signature
function inspector(ui: cui.Context, id: string, body: function(), width: cui.Size?, label_width: float?): boolean
```

- `body`: builds the scope's content
- `width`: default fill
- `label_width`: initial label column in points, default 38% of the width

C: `cui_inspector_begin_ex` (`cui.h`). Wrapper result allocations: none.

### `inspector_group`

A folding group header.

```titan signature
function inspector_group(ui: cui.Context, title: string, open: boolean?, open_cell: cui.Bool?): (boolean, boolean)
```

- `open`: value form
- `open_cell`: persistent `open` (cell form)

Returns: the updated `open`.

C: `cui_inspector_group` (`cui.h`). Wrapper result allocations: none.

### `json_view`

JSON viewer: a collapsible tree with typed colors and item counts.

```titan signature
function json_view(ui: cui.Context, id: string, json: string, expand_depth: integer?, max_height: float?,
                   max_nodes: integer?, plain: boolean): boolean
```

- `expand_depth`: levels of the tree that start open, default 2
- `max_height`: points; taller content scrolls. 0 shows everything
- `max_nodes`: the most values a document may hold before it shows as too large, default 4096
- `plain`: no background, border or rounded corners: the tree sits on what you draw behind it

C: `cui_json_view_ex` (`cui.h`). Wrapper result allocations: none.

### `json_view_selected_path`

The path of the node a click selected in the JSON viewer, or `nil` until one is.

```titan signature
function json_view_selected_path(ui: cui.Context, id: string): string?
```

C: `cui_json_view_selected_path` (`cui.h`). Wrapper result allocations: the returned string.

### `json_view_selected_value`

CUI component.

```titan signature
function json_view_selected_value(ui: cui.Context, id: string): string?
```

C: `cui_json_view_selected_value` (`cui.h`). Wrapper result allocations: the returned string.

### `list_item`

List item: a selectable row with optional icon, subtitle and trailing text.

```titan signature
function list_item(ui: cui.Context, title: string, icon: string?, subtitle: string?, trailing: string?,
                   selected: boolean, avatar: string?): boolean
```

- `icon`: An icon: a `icons.*` constant, or a string from another icon font.
- `subtitle`: second line under the title, smaller; makes the row taller
- `trailing`: muted text at the right edge, e.g. a time or a count
- `selected`: drawn with the active background
- `avatar`: a name: shows that person's avatar (initials) in place of the icon

C: `cui_list_item_ex` (`cui.h`). Wrapper result allocations: none.

### `log_view`

Toolbar: level filters, a search field that filters and highlights, Follow (keeps the newest line in view; scrolling up turns it off, reaching the bottom turns it back on), Copy (selected lines, or all shown) and Clear.

```titan signature
function log_view(ui: cui.Context, id: string, buf: LogBuffer, width: cui.Size?, height: float?, timestamps: boolean,
                  no_toolbar: boolean, size: float?)
```

- `width`: default fill
- `height`: default 320; negative fills the space
- `timestamps`: show each line's time as HH:MM:SS.mmm
- `no_toolbar`: just the lines
- `size`: font size, default 12

C: `cui_log_view_ex` (`cui.h`). Wrapper result allocations: none.

### `markdown`

Markdown view: renders your markdown text (UTF-8) as native content, every frame, without keeping a copy:

```titan signature
function markdown(ui: cui.Context, id: string, text: string, width: cui.Size?, fit_content: boolean, size: float?,
                  color: cui.Color?, streaming: boolean, compact: boolean,
                  into: cui.MarkdownResult?): cui.MarkdownResult
```

- `width`: default fill
- `fit_content`: as wide as the content needs, up to the space there is (chat bubbles)
- `size`: body text size, default theme text_body
- `color`: body text color, default foreground; links then take it too, underlined
- `streaming`: text is still arriving
- `compact`: smaller headings and tighter spacing, for chat bubbles
- `into`: record to fill instead of a new one

Returns: what happened this frame (written into `into` when given).

C: `cui_markdown_ex` (`cui.h`). Wrapper result allocations: a result record unless `into` is given.

### `markdown_apply_task`

Writes a reported task toggle into text ('x' or ' ' between the brackets).

```titan signature
function markdown_apply_task(text: cui.TextBuffer, result: cui.MarkdownResult): boolean
```

- `text`: edited in place

C: `cui_markdown_apply_task` (`cui.h`). Wrapper result allocations: its temporary owned C arrays.

### `path_bar`

Path bar: a breadcrumb for file and scene paths.

```titan signature
function path_bar(ui: cui.Context, id: string, segments: {string}, icon: string?, text: string?, placeholder: string?,
                  size: cui.ControlSize?, width: cui.Size?, menus: boolean, no_edit: boolean,
                  into: PathBarResult?): PathBarResult
```

- `icon`: before the first segment
- `text`: what editing starts with, default the segments joined by "/"
- `placeholder`: Muted text shown while the field is empty.
- `size`: One of `cui.SIZE_MD`, `cui.SIZE_SM` or `cui.SIZE_LG`.
- `width`: default fill
- `menus`: separators open a menu of the next segment's siblings
- `no_edit`: no text mode
- `into`: record to fill instead of a new one

Returns: what happened this frame (written into `into` when given).

C: `cui_path_bar_ex` (`cui.h`). Wrapper result allocations: a result record unless `into` is given.

### `begin_path_bar_menu`

True while the menu of separator `segment` is showing: build menu items for the children of that segment, then call data.end_path_bar_menu. Call `end_path_bar_menu` only when it returns true.

```titan signature
function begin_path_bar_menu(ui: cui.Context, id: string, segment: integer?): (boolean, integer)
```

- `segment`: 1-based, `0` for none

Returns: the updated `segment` (1-based, `0` for none).

C: `cui_path_bar_menu_begin` (`cui.h`). Wrapper result allocations: none.

### `end_path_bar_menu`

Ends the scope opened by `begin_path_bar_menu`.

```titan signature
function end_path_bar_menu(ui: cui.Context)
```

C: `cui_path_bar_menu_end` (`cui.h`). Wrapper result allocations: none.

### `path_bar_menu`

True while the menu of separator `segment` is showing: build menu items for the children of that segment, then call data.end_path_bar_menu. The closure form of `begin_path_bar_menu`/`end_path_bar_menu`: `body` runs only when the scope opens.

```titan signature
function path_bar_menu(ui: cui.Context, id: string, body: function(), segment: integer?): (boolean, integer)
```

- `body`: builds the scope's content
- `segment`: 1-based, `0` for none

Returns: the updated `segment` (1-based, `0` for none).

C: `cui_path_bar_menu_begin` (`cui.h`). Wrapper result allocations: none.

### `progress_ring`

Circular progress with the value in the middle.

```titan signature
function progress_ring(ui: cui.Context, label: string, value: float, size: float)
```

C: `cui_progress_ring` (`cui.h`). Wrapper result allocations: none.

### `prop_bool`

CUI component.

```titan signature
function prop_bool(ui: cui.Context, label: string, value: boolean?, value_cell: cui.Bool?, min: float?, max: float?,
                   step: float?, format: string?, suffix: string?, placeholder: string?, tooltip: string?,
                   disabled: boolean, checkbox: boolean): (boolean, boolean)
```

- `value`: value form
- `value_cell`: persistent `value` (cell form)
- `min`: number and vector rows; both 0 = unbounded
- `max`: number and vector rows; both 0 = unbounded
- `step`: drag and arrow step, default 1/100 of the range (0.1 unbounded)
- `format`: printf format, default from the step ("%.2f" for 0.01)
- `suffix`: unit after the value, e.g. "px" or "deg"
- `placeholder`: text rows
- `tooltip`: shown on the label
- `disabled`: Greyed out, and takes no input.
- `checkbox`: bool rows: a checkbox instead of a switch

Returns: the updated `value`.

C: `cui_prop_bool_ex` (`cui.h`). Wrapper result allocations: none.

### `prop_color`

A swatch and hex value that opens the color picker.

```titan signature
function prop_color(ui: cui.Context, label: string, value: cui.Color, min: float?, max: float?, step: float?,
                    format: string?, suffix: string?, placeholder: string?, tooltip: string?, disabled: boolean,
                    checkbox: boolean): (boolean, cui.Color)
```

- `value`: value in; the updated value is returned
- `min`: number and vector rows; both 0 = unbounded
- `max`: number and vector rows; both 0 = unbounded
- `step`: drag and arrow step, default 1/100 of the range (0.1 unbounded)
- `format`: printf format, default from the step ("%.2f" for 0.01)
- `suffix`: unit after the value, e.g. "px" or "deg"
- `placeholder`: text rows
- `tooltip`: shown on the label
- `disabled`: Greyed out, and takes no input.
- `checkbox`: bool rows: a checkbox instead of a switch

Returns: the updated `value`.

C: `cui_prop_color_ex` (`cui.h`). Wrapper result allocations: none.

### `prop_enum`

CUI component.

```titan signature
function prop_enum(ui: cui.Context, label: string, items: {string}, index: integer?, min: float?, max: float?,
                   step: float?, format: string?, suffix: string?, placeholder: string?, tooltip: string?,
                   disabled: boolean, checkbox: boolean): (boolean, integer)
```

- `index`: 1-based, `0` for none
- `min`: number and vector rows; both 0 = unbounded
- `max`: number and vector rows; both 0 = unbounded
- `step`: drag and arrow step, default 1/100 of the range (0.1 unbounded)
- `format`: printf format, default from the step ("%.2f" for 0.01)
- `suffix`: unit after the value, e.g. "px" or "deg"
- `placeholder`: text rows
- `tooltip`: shown on the label
- `disabled`: Greyed out, and takes no input.
- `checkbox`: bool rows: a checkbox instead of a switch

Returns: the updated `index` (1-based, `0` for none).

C: `cui_prop_enum_ex` (`cui.h`). Wrapper result allocations: none.

### `prop_float`

CUI component.

```titan signature
function prop_float(ui: cui.Context, label: string, value: float?, value_cell: cui.Float?, min: float?, max: float?,
                    step: float?, format: string?, suffix: string?, placeholder: string?, tooltip: string?,
                    disabled: boolean, checkbox: boolean): (boolean, float)
```

- `value`: value form
- `value_cell`: persistent `value` (cell form)
- `min`: number and vector rows; both 0 = unbounded
- `max`: number and vector rows; both 0 = unbounded
- `step`: drag and arrow step, default 1/100 of the range (0.1 unbounded)
- `format`: printf format, default from the step ("%.2f" for 0.01)
- `suffix`: unit after the value, e.g. "px" or "deg"
- `placeholder`: text rows
- `tooltip`: shown on the label
- `disabled`: Greyed out, and takes no input.
- `checkbox`: bool rows: a checkbox instead of a switch

Returns: the updated `value`.

C: `cui_prop_float_ex` (`cui.h`). Wrapper result allocations: none.

### `prop_int`

CUI component.

```titan signature
function prop_int(ui: cui.Context, label: string, value: integer?, value_cell: cui.Int?, min: float?, max: float?,
                  step: float?, format: string?, suffix: string?, placeholder: string?, tooltip: string?,
                  disabled: boolean, checkbox: boolean): (boolean, integer)
```

- `value`: value form
- `value_cell`: persistent `value` (cell form)
- `min`: number and vector rows; both 0 = unbounded
- `max`: number and vector rows; both 0 = unbounded
- `step`: drag and arrow step, default 1/100 of the range (0.1 unbounded)
- `format`: printf format, default from the step ("%.2f" for 0.01)
- `suffix`: unit after the value, e.g. "px" or "deg"
- `placeholder`: text rows
- `tooltip`: shown on the label
- `disabled`: Greyed out, and takes no input.
- `checkbox`: bool rows: a checkbox instead of a switch

Returns: the updated `value`.

C: `cui_prop_int_ex` (`cui.h`). Wrapper result allocations: none.

### `prop_text`

CUI component.

```titan signature
function prop_text(ui: cui.Context, label: string, buffer: cui.TextBuffer, min: float?, max: float?, step: float?,
                   format: string?, suffix: string?, placeholder: string?, tooltip: string?, disabled: boolean,
                   checkbox: boolean): boolean
```

- `buffer`: edited in place
- `min`: number and vector rows; both 0 = unbounded
- `max`: number and vector rows; both 0 = unbounded
- `step`: drag and arrow step, default 1/100 of the range (0.1 unbounded)
- `format`: printf format, default from the step ("%.2f" for 0.01)
- `suffix`: unit after the value, e.g. "px" or "deg"
- `placeholder`: text rows
- `tooltip`: shown on the label
- `disabled`: Greyed out, and takes no input.
- `checkbox`: bool rows: a checkbox instead of a switch

C: `cui_prop_text_ex` (`cui.h`). Wrapper result allocations: none.

### `prop_vec2`

Compact X, Y (Z, W) scrub fields side by side; value holds 2, 3 or 4 floats.

```titan signature
function prop_vec2(ui: cui.Context, label: string, value: {float}, min: float?, max: float?, step: float?,
                   format: string?, suffix: string?, placeholder: string?, tooltip: string?, disabled: boolean,
                   checkbox: boolean): boolean
```

- `value`: edited in place
- `min`: number and vector rows; both 0 = unbounded
- `max`: number and vector rows; both 0 = unbounded
- `step`: drag and arrow step, default 1/100 of the range (0.1 unbounded)
- `format`: printf format, default from the step ("%.2f" for 0.01)
- `suffix`: unit after the value, e.g. "px" or "deg"
- `placeholder`: text rows
- `tooltip`: shown on the label
- `disabled`: Greyed out, and takes no input.
- `checkbox`: bool rows: a checkbox instead of a switch

C: `cui_prop_vec_ex` (`cui.h`). Wrapper result allocations: none.

### `prop_vec3`

Compact X, Y (Z, W) scrub fields side by side; value holds 2, 3 or 4 floats.

```titan signature
function prop_vec3(ui: cui.Context, label: string, value: {float}, min: float?, max: float?, step: float?,
                   format: string?, suffix: string?, placeholder: string?, tooltip: string?, disabled: boolean,
                   checkbox: boolean): boolean
```

- `value`: edited in place
- `min`: number and vector rows; both 0 = unbounded
- `max`: number and vector rows; both 0 = unbounded
- `step`: drag and arrow step, default 1/100 of the range (0.1 unbounded)
- `format`: printf format, default from the step ("%.2f" for 0.01)
- `suffix`: unit after the value, e.g. "px" or "deg"
- `placeholder`: text rows
- `tooltip`: shown on the label
- `disabled`: Greyed out, and takes no input.
- `checkbox`: bool rows: a checkbox instead of a switch

C: `cui_prop_vec_ex` (`cui.h`). Wrapper result allocations: none.

### `prop_vec4`

Compact X, Y (Z, W) scrub fields side by side; value holds 2, 3 or 4 floats.

```titan signature
function prop_vec4(ui: cui.Context, label: string, value: {float}, min: float?, max: float?, step: float?,
                   format: string?, suffix: string?, placeholder: string?, tooltip: string?, disabled: boolean,
                   checkbox: boolean): boolean
```

- `value`: edited in place
- `min`: number and vector rows; both 0 = unbounded
- `max`: number and vector rows; both 0 = unbounded
- `step`: drag and arrow step, default 1/100 of the range (0.1 unbounded)
- `format`: printf format, default from the step ("%.2f" for 0.01)
- `suffix`: unit after the value, e.g. "px" or "deg"
- `placeholder`: text rows
- `tooltip`: shown on the label
- `disabled`: Greyed out, and takes no input.
- `checkbox`: bool rows: a checkbox instead of a switch

C: `cui_prop_vec_ex` (`cui.h`). Wrapper result allocations: none.

### `begin_reorder`

Reorderable list: drag rows to reorder. Always pair it with `end_reorder`.

```titan signature
function begin_reorder(ui: cui.Context, id: string, order: {integer})
```

- `order`: edited in place

C: `cui_reorder_begin` (`cui.h`). Wrapper result allocations: none.

### `end_reorder`

Ends the scope opened by `begin_reorder`.

```titan signature
function end_reorder(ui: cui.Context): boolean
```

C: `cui_reorder_end` (`cui.h`). Wrapper result allocations: none.

### `reorder`

Reorderable list: drag rows to reorder. The closure form of `begin_reorder`/`end_reorder`.

```titan signature
function reorder(ui: cui.Context, id: string, order: {integer}, body: function()): boolean
```

- `order`: edited in place
- `body`: builds the scope's content

C: `cui_reorder_begin` (`cui.h`). Wrapper result allocations: none.

### `begin_reorder_item`

Always pair it with `end_reorder_item`.

```titan signature
function begin_reorder_item(ui: cui.Context, position: integer)
```

- `position`: 1-based, `0` for none

C: `cui_reorder_item_begin` (`cui.h`). Wrapper result allocations: none.

### `end_reorder_item`

Ends the scope opened by `begin_reorder_item`.

```titan signature
function end_reorder_item(ui: cui.Context)
```

C: `cui_reorder_item_end` (`cui.h`). Wrapper result allocations: none.

### `reorder_item`

The closure form of `begin_reorder_item`/`end_reorder_item`.

```titan signature
function reorder_item(ui: cui.Context, position: integer, body: function())
```

- `position`: 1-based, `0` for none
- `body`: builds the scope's content

C: `cui_reorder_item_begin` (`cui.h`). Wrapper result allocations: none.

### `begin_table`

Call `end_table` only when it returns true.

```titan signature
function begin_table(ui: cui.Context, id: string, columns: {TableColumn}, sort: TableSort?, height: cui.Size?,
                     striped: boolean, compact: boolean, selectable: boolean, plain: boolean): boolean
```

- `sort`: optional, updated when a sortable header is clicked; updated in place
- `height`: scrolls when set
- `striped`: Shades every other row.
- `compact`: rows at least 36 points tall instead of 44
- `selectable`: rows take keyboard focus and show the hand cursor (pass the chosen row's state to `data.table_row`)
- `plain`: no surface, border or rounded corners: the table sits on what you draw behind it

C: `cui_table_begin_ex` (`cui.h`). Wrapper result allocations: none.

### `end_table`

Ends the scope opened by `begin_table`.

```titan signature
function end_table(ui: cui.Context)
```

C: `cui_table_end` (`cui.h`). Wrapper result allocations: none.

### `table`

The closure form of `begin_table`/`end_table`: `body` runs only when the scope opens.

```titan signature
function table(ui: cui.Context, id: string, columns: {TableColumn}, body: function(), sort: TableSort?,
               height: cui.Size?, striped: boolean, compact: boolean, selectable: boolean, plain: boolean): boolean
```

- `body`: builds the scope's content
- `sort`: optional, updated when a sortable header is clicked; updated in place
- `height`: scrolls when set
- `striped`: Shades every other row.
- `compact`: rows at least 36 points tall instead of 44
- `selectable`: rows take keyboard focus and show the hand cursor (pass the chosen row's state to `data.table_row`)
- `plain`: no surface, border or rounded corners: the table sits on what you draw behind it

C: `cui_table_begin_ex` (`cui.h`). Wrapper result allocations: none.

### `table_cell`

Next cell; put any components inside, or use data.table_cell_text.

```titan signature
function table_cell(ui: cui.Context)
```

C: `cui_table_cell` (`cui.h`). Wrapper result allocations: none.

### `table_cell_text`

CUI component.

```titan signature
function table_cell_text(ui: cui.Context, text: string)
```

C: `cui_table_cell_text` (`cui.h`). Wrapper result allocations: none.

### `table_reveal_row`

Inside a `data.table` scope: keeps row `row` (1 for the first `data.table_row` call) in view with the least movement, as `layout.scroll_reveal` does, from the latest layout.

```titan signature
function table_reveal_row(ui: cui.Context, row: integer)
```

- `row`: 1-based, `0` for none

C: `cui_table_reveal_row` (`cui.h`). Wrapper result allocations: none.

### `table_row`

Begin a row.

```titan signature
function table_row(ui: cui.Context, selected: boolean): boolean
```

C: `cui_table_row` (`cui.h`). Wrapper result allocations: none.

### `terminal`

CUI component.

```titan signature
function terminal(ui: cui.Context, id: string, t: TerminalBuffer, width: cui.Size?, height: float?, size: float?,
                  prompt: string?, no_input: boolean, into: TerminalResult?): TerminalResult
```

- `width`: default fill
- `height`: default 320; negative fills the space
- `size`: font size, default 13
- `prompt`: default "$ "
- `no_input`: output only
- `into`: record to fill instead of a new one

Returns: what happened this frame (written into `into` when given).

C: `cui_terminal_ex` (`cui.h`). Wrapper result allocations: a result record unless `into` is given.

### `timeline_editor`

Timeline editor. `time` (or `time_cell`) is the playhead in seconds and comes back updated.

```titan signature
function timeline_editor(ui: cui.Context, id: string, tracks: {TimelineTrack}, time: float?, time_cell: cui.Float?,
                         start: float?, end_: float?, fps: float?, ruler: integer?, view: TimelineView?, in_: float?,
                         in__cell: cui.Float?, out: float?, out_cell: cui.Float?, current_track: integer?,
                         current_key: integer?, width: cui.Size?, height: float?, row_height: float?,
                         track_width: float?, toggles: boolean, free_drag: boolean,
                         into: TimelineEditorResult?): (TimelineEditorResult, float, float, float, integer, integer)
```

- `tracks`: edited in place
- `time`: value form
- `time_cell`: persistent `time` (cell form)
- `start`: the sequence in seconds; both 0 = 0..10
- `end_`: the sequence in seconds; both 0 = 0..10
- `fps`: frames per second, default 30: snapping, stepping and frame labels
- `ruler`: a `cui.TimelineRuler`
- `view`: omitting it keeps it in the editor; updated in place
- `in_`: a play range: with both set, markers to drag in the ruler and shading outside; value form
- `in__cell`: persistent `in_` (cell form)
- `out`: a play range: with both set, markers to drag in the ruler and shading outside; value form
- `out_cell`: persistent `out` (cell form)
- `current_track`: the key last clicked or added, or 0; kept by you (omitted: in the editor); 1-based
- `current_key`: the key last clicked or added, or 0; kept by you (omitted: in the editor); 1-based
- `width`: default fill
- `height`: default: fits every track (up to 360)
- `row_height`: default 26
- `track_width`: track list, default 184; narrower (then icons only) on a narrow editor
- `toggles`: hide and lock buttons on every track
- `free_drag`: drags and scrubbing do not snap to frames
- `into`: record to fill instead of a new one

Returns: what happened this frame (written into `into` when given); the updated `time`; the updated `in_`; `0.0` when `in_` and `in__cell` are omitted; the updated `out`; `0.0` when `out` and `out_cell` are omitted; the updated `current_track` (1-based, `0` for none); `0` when `current_track` is omitted; the updated `current_key` (1-based, `0` for none); `0` when `current_key` is omitted.

C: `cui_timeline_editor_ex` (`cui.h`). Wrapper result allocations: a result record unless `into` is given.

### `timeline_item`

Activity timeline item.

```titan signature
function timeline_item(ui: cui.Context, title: string, time: string?, description: string?, icon: string?,
                       tone: cui.Tone?, last: boolean)
```

- `time`: muted text at the right of the title, e.g. "2h ago"
- `description`: A second line of smaller text.
- `icon`: An icon: a `icons.*` constant, or a string from another icon font.
- `tone`: One of `cui.TONE_NEUTRAL`, `cui.TONE_INFO`, `cui.TONE_SUCCESS`, `cui.TONE_WARNING`, `cui.TONE_DANGER`, `cui.TONE_VIOLET`, `cui.TONE_TEAL`, `cui.TONE_ROSE` or `cui.TONE_ACCENT`.
- `last`: the final item: no connector line below its dot and no space after it

C: `cui_timeline_item_ex` (`cui.h`). Wrapper result allocations: none.

### `begin_tree`

Tree view node. Call `end_tree` only when it returns true.

```titan signature
function begin_tree(ui: cui.Context, label: string, open: boolean?, open_cell: cui.Bool?, icon: string?,
                    leaf: boolean, selected: boolean): (boolean, boolean)
```

- `open`: value form
- `open_cell`: persistent `open` (cell form)
- `icon`: An icon: a `icons.*` constant, or a string from another icon font.
- `leaf`: a node without children: no chevron, a file icon, and `*open` is left alone
- `selected`: drawn with the active background and medium weight text

Returns: the updated `open`.

C: `cui_tree_begin` (`cui.h`). Wrapper result allocations: none.

### `end_tree`

Ends the scope opened by `begin_tree`.

```titan signature
function end_tree(ui: cui.Context)
```

C: `cui_tree_end` (`cui.h`). Wrapper result allocations: none.

### `tree`

Tree view node. The closure form of `begin_tree`/`end_tree`: `body` runs only when the scope opens.

```titan signature
function tree(ui: cui.Context, label: string, body: function(), open: boolean?, open_cell: cui.Bool?, icon: string?,
              leaf: boolean, selected: boolean): (boolean, boolean)
```

- `body`: builds the scope's content
- `open`: value form
- `open_cell`: persistent `open` (cell form)
- `icon`: An icon: a `icons.*` constant, or a string from another icon font.
- `leaf`: a node without children: no chevron, a file icon, and `*open` is left alone
- `selected`: drawn with the active background and medium weight text

Returns: the updated `open`.

C: `cui_tree_begin` (`cui.h`). Wrapper result allocations: none.

### `tree_cell`

Tree cell: indentation, a disclosure chevron and a label, for tree tables (use it in a table or grid cell).

```titan signature
function tree_cell(ui: cui.Context, label: string, depth: integer, has_children: boolean, icon: string,
                   open: boolean?, open_cell: cui.Bool?): (boolean, boolean)
```

- `open`: value form
- `open_cell`: persistent `open` (cell form)

Returns: the updated `open`.

C: `cui_tree_cell` (`cui.h`). Wrapper result allocations: none.

### `tree_clicked`

the node created by the last data.begin_tree was clicked

```titan signature
function tree_clicked(ui: cui.Context): boolean
```

C: `cui_tree_clicked` (`cui.h`). Wrapper result allocations: none.

### `tree_move`

Moves nodes, each with its subtree, before, into (after the last child) or after target, keeping their order, and relinks the nodes.

```titan signature
function tree_move(nodes: {TreeNode}, root: integer, move: {integer}, target: integer, where: integer): integer
```

- `nodes`: edited in place
- `root`: 1-based, `0` for none
- `move`: 1-based, `0` for none
- `target`: 1-based, `0` for none

Returns: the new first top-level node (1-based).

C: `cui_tree_move` (`cui.h`). Wrapper result allocations: its temporary owned C arrays.

### `tree_sort`

Sorts every sibling list (stable) by cmp, relinking the nodes.

```titan signature
function tree_sort(nodes: {TreeNode}, root: integer, cmp: function(integer, integer): integer): integer
```

- `nodes`: edited in place
- `root`: 1-based, `0` for none

Returns: the new first top-level node (1-based).

C: `cui_tree_sort` (`cui.h`). Wrapper result allocations: its temporary owned C arrays.

### `begin_tree_table`

Always pair it with `end_tree_table`.

```titan signature
function begin_tree_table(ui: cui.Context, id: string, columns: {GridColumn}, nodes: {TreeNode}, width: cui.Size?,
                          height: cui.Size?, row_height: float?, root: integer?, sort: TableSort?, cursor: integer?,
                          guides: boolean, label: (function(integer): string)?, draggable: boolean,
                          can_drop: (function(integer, integer): boolean)?)
```

- `nodes`: edited in place
- `width`: default fill
- `height`: default fill
- `row_height`: default 32
- `root`: the first top level node, default 0; 1-based
- `sort`: sortable headers set it; sort each level yourself (data.tree_sort); updated in place
- `cursor`: the keyboard node, optional (in and out); 1-based, `0` for none
- `guides`: quiet vertical lines for each indentation level
- `label`: names for type-ahead, optional
- `draggable`: rows drag to move nodes; the drop arrives in data.TreeTableEvents
- `can_drop`: optional: false refuses a drop of the dragged (selected) nodes there

C: `cui_tree_table_begin_ex` (`cui.h`). Wrapper result allocations: none.

### `end_tree_table`

Ends the scope opened by `begin_tree_table`.

```titan signature
function end_tree_table(ui: cui.Context, into: TreeTableEvents?): (TreeTableEvents, integer)
```

- `into`: record to fill instead of a new one

Returns: what happened this frame (written into `into` when given); `cursor` after the scope's end (1-based, `0` for none); `0` when `cursor` is omitted.

C: `cui_tree_table_end` (`cui.h`). Wrapper result allocations: a result record unless `into` is given.

### `tree_table`

The closure form of `begin_tree_table`/`end_tree_table`.

```titan signature
function tree_table(ui: cui.Context, id: string, columns: {GridColumn}, nodes: {TreeNode}, body: function(),
                    width: cui.Size?, height: cui.Size?, row_height: float?, root: integer?, sort: TableSort?,
                    cursor: integer?, guides: boolean, label: (function(integer): string)?, draggable: boolean,
                    can_drop: (function(integer, integer): boolean)?,
                    into: TreeTableEvents?): (TreeTableEvents, integer)
```

- `nodes`: edited in place
- `body`: builds the scope's content
- `width`: default fill
- `height`: default fill
- `row_height`: default 32
- `root`: the first top level node, default 0; 1-based
- `sort`: sortable headers set it; sort each level yourself (data.tree_sort); updated in place
- `cursor`: the keyboard node, optional (in and out); 1-based, `0` for none
- `guides`: quiet vertical lines for each indentation level
- `label`: names for type-ahead, optional
- `draggable`: rows drag to move nodes; the drop arrives in data.TreeTableEvents
- `can_drop`: optional: false refuses a drop of the dragged (selected) nodes there
- `into`: record to fill instead of a new one

Returns: what happened this frame (written into `into` when given); `cursor` after the scope's end (1-based, `0` for none); `0` when `cursor` is omitted.

C: `cui_tree_table_begin_ex` (`cui.h`). Wrapper result allocations: none.

### `tree_table_depth`

depth of the current row, 0 at the top

```titan signature
function tree_table_depth(ui: cui.Context): integer
```

C: `cui_tree_table_depth` (`cui.h`). Wrapper result allocations: none.

### `begin_tree_table_menu`

The context menu of table `id` (after data.end_tree_table): true while it is open, with the node it was opened for in `node`; fill it with overlay.menu_item and friends, then call data.end_tree_table_menu. Call `end_tree_table_menu` only when it returns true.

```titan signature
function begin_tree_table_menu(ui: cui.Context, id: string, node: integer?): (boolean, integer)
```

- `node`: 1-based, `0` for none

Returns: the updated `node` (1-based, `0` for none).

C: `cui_tree_table_menu_begin` (`cui.h`). Wrapper result allocations: none.

### `end_tree_table_menu`

Ends the scope opened by `begin_tree_table_menu`.

```titan signature
function end_tree_table_menu(ui: cui.Context)
```

C: `cui_tree_table_menu_end` (`cui.h`). Wrapper result allocations: none.

### `tree_table_menu`

The context menu of table `id` (after data.end_tree_table): true while it is open, with the node it was opened for in `node`; fill it with overlay.menu_item and friends, then call data.end_tree_table_menu. The closure form of `begin_tree_table_menu`/`end_tree_table_menu`: `body` runs only when the scope opens.

```titan signature
function tree_table_menu(ui: cui.Context, id: string, body: function(), node: integer?): (boolean, integer)
```

- `body`: builds the scope's content
- `node`: 1-based, `0` for none

Returns: the updated `node` (1-based, `0` for none).

C: `cui_tree_table_menu_begin` (`cui.h`). Wrapper result allocations: none.

### `tree_table_menu_with`

The context menu of table `id` (after data.end_tree_table) as a managed scope: `body` runs while the menu is open and receives the node it was opened for; fill it with overlay.menu_item and friends. The closure form of `begin_tree_table_menu`/`end_tree_table_menu`: `body` runs only when the scope opens. `body` receives what `begin_tree_table_menu` returns after its admission, so a body can use them inside the managed scope.

```titan signature
function tree_table_menu_with(ui: cui.Context, id: string, body: function(integer),
                              node: integer?): (boolean, integer)
```

- `body`: builds the scope's content; it receives the updated `node` (1-based, `0` for none)
- `node`: 1-based, `0` for none

Returns: the updated `node` (1-based, `0` for none).

C: `cui_tree_table_menu_begin` (`cui.h`). Wrapper result allocations: none.

### `tree_table_name`

The first cell: indentation, guides, the chevron, an icon and the name (cut short with a tooltip of the whole name when it does not fit).

```titan signature
function tree_table_name(ui: cui.Context, label: string, icon: string)
```

C: `cui_tree_table_name` (`cui.h`). Wrapper result allocations: none.

### `tree_table_row`

The next row in view: returns its node, or 0 when done.

```titan signature
function tree_table_row(ui: cui.Context): integer
```

Returns: the node of the next row in view (1-based), or `0` when there are no more.

C: `cui_tree_table_row` (`cui.h`). Wrapper result allocations: none.

### `tree_table_row_clicked`

the current row was clicked this frame, with or without modifier keys

```titan signature
function tree_table_row_clicked(ui: cui.Context): boolean
```

C: `cui_tree_table_row_clicked` (`cui.h`). Wrapper result allocations: none.
