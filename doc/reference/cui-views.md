# `cui.views` reference

Typed models over [`cui.data`](cui-data.md): a managed `Tree`, plain tables and virtualized grids via `Table`, and stable-identity `List` views. Every model works with your own Titan values (`T`, compared with `==`) and is available on both native and browser targets.

For shared locking, identity, snapshot, and callback rules across all high-level modules, see [Model views](../explanation/model-views.md). For step-by-step usage, see [Build a managed tree](../how-to/managed-tree.md) and [Build a sortable table, data grid, and list](../how-to/tables-and-grids.md).

```titan signature
local views = import "cui.views"
```

## Columns

### `Column`

```titan signature
record Column<|T|>
  const title: string
  const text: (function (T): string)?
  const cell: (function (cui.Context, T))?
  const icon: (function (T): string)?
  const less: (function (T, T): boolean)?
  const width: float?
  const align: cui.TextAlign?
  const fixed: boolean
  const priority: integer?
  const descending_first: boolean
end
```

A column descriptor shared by `Table:show`, `Table:grid`, and `Tree:show`. A column is named by the record itself (`==` on records is identity): build columns once and keep them.

- `title`: Header text.
- `text`: Returns cell text for an item. Required on the first column of a `Tree`, where it supplies the display name and type-ahead label.
- `cell`: Builds custom cell components instead of `text` (`Table:show`, `Table:grid`, and columns `2..#columns` of `Tree:show`). When both `cell` and `text` are set, `cell` renders the cell.
- `icon`: Returns the icon string for the name cell in column 1 of a `Tree` (`""` for none).
- `less`: Strict ascending comparator (`less(a, b)` is true when `a` comes before `b`). Presence makes the column header sortable.
- `width`: Width in points (`Table:show`: fixed width, default fill; `Table:grid` and `Tree:show`: initial width, default `150.0`).
- `align`: One of `cui.TEXT_*` (`cui.TEXT_LEFT`, `cui.TEXT_CENTER`, `cui.TEXT_RIGHT`).
- `fixed`: Disables user resizing in `Table:grid` and `Tree:show`.
- `priority`: Hide priority when a grid or tree is too narrow (`nil` or `0` is always shown).
- `descending_first`: When `true`, the first header click sorts high to low.

## Tree

### `Drop`

```titan signature
union Drop<|T|>
  before(sibling: T)
  inside(parent: T)
  after(sibling: T)
end
```

A drop destination in a `Tree`, relative to one of its items.

- `before(sibling)`: Immediately before `sibling` in its sibling list.
- `inside(parent)`: Inside branch `parent`, as its last child.
- `after(sibling)`: Immediately after `sibling` in its sibling list.

### `Moved`

```titan signature
record Moved<|T|>
  const items: const {T}
  const to: Drop<|T|>
end
```

A drag-and-drop move completed by `Tree:show`.

- `items`: Topmost moved items in tree order (no moved item is a descendant of another), as a read-only Array. Each moved item carries its subtree.
- `to`: Destination where the items landed.

### `TreeEvents`

```titan signature
record TreeEvents<|T|>
  const clicked: T?
  const activated: T?
  const cursor_moved: T?
  const expanded: T?
  const collapsed: T?
  const selection_changed: boolean
  const moved: Moved<|T|>?
end
```

Events reported by one `Tree:show` call for the current frame.

- `clicked`: Item whose row was clicked without Shift or the primary modifier, including a click on the row that already holds the cursor and both clicks of a double click.
- `activated`: Item activated by Enter or a double click.
- `cursor_moved`: Item the user moved the keyboard cursor to (clicking another row, arrow keys, type-ahead, or right-click). Never set when code or item removal moved the cursor.
- `expanded`: First branch opened by the user this frame.
- `collapsed`: First branch closed by the user this frame.
- `selection_changed`: `true` when any item's selection state changed; read the selection with `Tree:selection`.
- `moved`: Drag-and-drop completed this frame. The tree has already moved the items and opened the destination before `Tree:show` returns.

### `Load`

```titan signature
record Load<|T|>
  const parent: T
end
```

An open lazy-loading request handed to a lazy tree's loader callback. Instances come only from `Tree:show` (there is no public constructor). Answer the request by returning an Array from the loader or by calling `finish` or `abort` later.

- `parent`: Branch whose children were requested.

### `Load:is_current`

```titan signature
function Load:is_current(): boolean
```

Whether this request is still the active request its branch is waiting on. Complexity: O(1).

Returns: `true` while the branch remains in the tree and holds this request.

### `Load:finish`

```titan signature
function Load:finish(children: const? {T}): boolean
```

Supply `children` for `self.parent`, applying the same validation, classification, and replacement rules as `Tree:set_children`.

- `children`: Replacement children in order (mutable Array, `const` Array, or literal).

Returns: `true` if this request was current and installed the children; `false` (changing nothing) if the request is stale because the branch was removed, unloaded, filled via `set_children`, or already completed/aborted.

If the request is stale, `finish` returns `false` immediately without checking the lock. For a current request, raises `cui.Error` (`views.Load:finish`) while the tree is being shown, walked, sorted, or classifying (including from inside the loader callback itself), or when `children` contains a hole, `nil`, `NaN`, duplicate, or item already elsewhere in the tree. On error, the tree is unchanged and the request stays current.

### `Load:abort`

```titan signature
function Load:abort(): boolean
```

Cancel a pending lazy load after failure. The branch closes and returns to the unloaded state so opening it later asks the loader again. Complexity: O(1).

Returns: `true` if this request was current and aborted; `false` if the request is stale.

If the request is stale, `abort` returns `false` immediately without checking the lock. For a current request, raises `cui.Error` (`views.Load:abort`) while the tree is being shown, walked, sorted, or classifying.

### `Tree`

```titan signature
record Tree<|T|>
end
```

A managed hierarchy of distinct items (`T`, compared with `==`; `nil` and `NaN` are rejected with `cui.Error` before mutating, while `false` and `0` are valid items). `Tree` owns parent/child topology, sibling order, open state, selection, keyboard cursor, and lazy-loading state.

While `Tree:show`, `Tree:sort`, or a lazy classifier runs, every mutating method raises `cui.Error`. While `Tree:walk` runs, reshaping mutators raise `cui.Error` while view-state methods (`select`, `clear_selection`, `set_open`, `reveal`, `set_cursor`) remain allowed. See [Model views](../explanation/model-views.md).

### `Tree.new`

```titan signature
function Tree.new(): Tree<|T|>
```

Create an empty eager tree populated with `add` and `add_branch`.

Returns: An empty `Tree<|T|>`.

### `tree_of`

```titan signature
function tree_of<|T|>(roots: const? {T}, children: function (T): {T}?): Tree<|T|>
```

Build an eager tree breadth-first from `roots` by calling `children(item)` once per item. Complexity: O(n) items, non-recursive.

- `roots`: Top-level items in order.
- `children`: Returns `nil` for a leaf, or an Array of children (possibly empty) for a branch. After `tree_of` returns, the `Tree` is the authority and does not call `children` again.

Returns: A populated `Tree<|T|>`.

Raises `cui.Error` (`views.tree_of`) on a hole, `nil`, `NaN`, or duplicate item. If `children` raises, the tree under construction is discarded.

### `lazy_tree`

```titan signature
function lazy_tree<|T|>(roots: const? {T}, is_branch: function (T): boolean,
                        load: (function (Load<|T|>): {T}?)?): Tree<|T|>
```

Create a lazy tree starting with `roots`.

- `roots`: Initial top-level items in order.
- `is_branch`: Classifier called for each added item (not added via `add_branch`). Returning `true` marks the item as an unloaded branch; returning `false` marks it as a leaf.
- `load`: Optional loader called at the end of `Tree:show` for each newly opened unloaded branch. Return `{T}` to finish synchronously, or `nil` to keep the branch pending and answer the `Load<|T|>` later via `finish` or `abort`. May also be attached later with `Tree:set_loader`.

Returns: A lazy `Tree<|T|>`.

Raises `cui.Error` (`views.lazy_tree`, `views.Tree:add`) on a hole, `nil`, `NaN`, or duplicate item.

### `Tree:add`

```titan signature
function Tree:add(item: T, parent: T?)
```

Append `item` as the last child of `parent` (`nil` for top level). In a lazy tree, `is_branch(item)` classifies `item` as a leaf or an unloaded branch while the tree is locked; in an eager tree, `item` is a leaf. Adding a child to a leaf turns that leaf into a loaded branch. Complexity: O(1).

- `item`: Distinct item not already in this tree.
- `parent`: Parent item in this tree, or `nil` for top level.

Raises `cui.Error` (`views.Tree:add`) if the tree is locked, `item` is `nil`, `NaN`, or already present, `parent` is absent, or `parent` is an unloaded/pending lazy branch. If `is_branch` or validation raises, the tree is unchanged.

### `Tree:add_branch`

```titan signature
function Tree:add_branch(item: T, parent: T?)
```

Append `item` as a loaded branch with zero children (for example, a newly created empty folder). Does not invoke the lazy classifier. Complexity: O(1).

- `item`: Distinct item not already in this tree.
- `parent`: Parent item in this tree, or `nil` for top level.

Raises `cui.Error` (`views.Tree:add_branch`) under the same lock, duplicate, and parent conditions as `Tree:add`.

### `Tree:remove`

```titan signature
function Tree:remove(item: T): boolean
```

Remove `item` and its entire subtree without recursion. If the keyboard cursor was on a removed item, the cursor moves to `item`'s next sibling, else its previous sibling, else its parent (or `nil` if the tree becomes empty). Any open lazy `Load` requests under `item` become stale. Removing the last remaining item resets CUI's transient presentation state as `Tree:clear` does. Complexity: O(siblings before `item` + removed items + depth).

- `item`: Item to remove.

Returns: `true` if `item` was present and removed; `false` if absent.

Raises `cui.Error` (`views.Tree:remove`) if the tree is locked.

### `Tree:clear`

```titan signature
function Tree:clear()
```

Remove every item from the tree. Clearing invalidates open lazy requests and resets CUI's transient presentation state (open context menu, Shift anchor, column widths, and scroll position) in every `Context` showing the tree, while handing keyboard focus over cleanly if the tree is refilled and shown again. Complexity: O(1).

Raises `cui.Error` (`views.Tree:clear`) if the tree is locked.

### `Tree:contains`

```titan signature
function Tree:contains(item: T): boolean
```

Whether `item` is currently in the tree. Complexity: O(1).

- `item`: Any value of type `T`.

Returns: `true` if present.

### `Tree:count`

```titan signature
function Tree:count(): integer
```

Number of items currently in the tree. Complexity: O(1).

Returns: Item count.

### `Tree:parent`

```titan signature
function Tree:parent(item: T): T?
```

Parent of `item`, or `nil` at the top level. Complexity: O(1).

- `item`: Item in this tree.

Returns: Parent item or `nil`.

Raises `cui.Error` (`views.Tree:parent`) if `item` is not in the tree.

### `Tree:children`

```titan signature
function Tree:children(parent: T?): {T}
```

Direct children of `parent` (`nil` for top-level items), in sibling order. Complexity: O(children).

- `parent`: Parent item in this tree, or `nil`.

Returns: A new mutable Array owned by the caller.

Raises `cui.Error` (`views.Tree:children`) if a non-nil `parent` is not in the tree.

### `Tree:is_branch`

```titan signature
function Tree:is_branch(item: T): boolean
```

Whether `item` is a branch (capable of being opened). Complexity: O(1).

- `item`: Item in this tree.

Returns: `true` for a branch, `false` for a leaf.

Raises `cui.Error` (`views.Tree:is_branch`) if `item` is not in the tree.

### `Tree:is_open`

```titan signature
function Tree:is_open(item: T): boolean
```

Whether `item` is an open branch. Complexity: O(1).

- `item`: Item in this tree.

Returns: `true` when open.

Raises `cui.Error` (`views.Tree:is_open`) if `item` is not in the tree.

### `Tree:is_loading`

```titan signature
function Tree:is_loading(item: T): boolean
```

Whether `item` is a lazy branch currently waiting on an open `Load` request. Complexity: O(1).

- `item`: Item in this tree.

Returns: `true` while pending.

Raises `cui.Error` (`views.Tree:is_loading`) if `item` is not in the tree.

### `Tree:is_selected`

```titan signature
function Tree:is_selected(item: T): boolean
```

Whether `item` is selected. Complexity: O(1).

- `item`: Item in this tree.

Returns: `true` when selected.

Raises `cui.Error` (`views.Tree:is_selected`) if `item` is not in the tree.

### `Tree:selection`

```titan signature
function Tree:selection(): {T}
```

Every selected item in pre-order (parents before children). Complexity: O(n) items.

Returns: A new mutable Array owned by the caller.

### `Tree:walk`

```titan signature
function Tree:walk(visit: function (T, integer))
```

Visit every item in pre-order (parents first), passing `(item, depth)` with `depth = 0` at the top level. While `visit` runs (including across overlapping async walks), structural mutators, `show`, `sort`, and `set_loader` raise `cui.Error`, while `select`, `clear_selection`, `set_open`, `reveal`, and `set_cursor` are permitted. Complexity: O(n) items, non-recursive.

- `visit`: Visitor callback receiving each item and its 0-based depth.

### `Tree:cursor`

```titan signature
function Tree:cursor(): T?
```

Item under the keyboard cursor. A non-empty tree always has a cursor (initially its first top-level item). Complexity: O(1).

Returns: Cursor item, or `nil` only when the tree is empty.

### `Tree:set_cursor`

```titan signature
function Tree:set_cursor(item: T)
```

Move the keyboard cursor to `item`; the next `Tree:show` scrolls it into view (without emitting `cursor_moved`). If `item` is inside a closed branch, `Tree:show` normalizes the cursor to its nearest visible ancestor without emitting `cursor_moved`. Allowed during `Tree:walk`. Complexity: O(1).

- `item`: Item in this tree.

Raises `cui.Error` (`views.Tree:set_cursor`) if `item` is absent or if the tree is being shown, sorted, or classifying.

### `Tree:set_open`

```titan signature
function Tree:set_open(item: T, open: boolean)
```

Open or close a branch; leaves are ignored. Opening an unloaded lazy branch queues a load request served at the end of the next `Tree:show`. Closing a branch that contains the cursor normalizes the cursor to the nearest visible ancestor on the next `Tree:show` without emitting `cursor_moved`. Allowed during `Tree:walk`. Complexity: O(1).

- `item`: Item in this tree.
- `open`: Target open state.

Raises `cui.Error` (`views.Tree:set_open`) if `item` is absent or if the tree is being shown, sorted, or classifying.

### `Tree:reveal`

```titan signature
function Tree:reveal(item: T)
```

Open every ancestor of `item` and move the keyboard cursor to `item`; the next `Tree:show` scrolls it into view, including when called before the first `Tree:show` or after `Tree:clear` (without emitting `cursor_moved`). Allowed during `Tree:walk`. Complexity: O(depth).

- `item`: Item in this tree.

Raises `cui.Error` (`views.Tree:reveal`) if `item` is absent or if the tree is being shown, sorted, or classifying.

### `Tree:select`

```titan signature
function Tree:select(item: T, selected: boolean)
```

Set whether `item` is selected. Allowed during `Tree:walk`. Complexity: O(1).

- `item`: Item in this tree.
- `selected`: Selection state.

Raises `cui.Error` (`views.Tree:select`) if `item` is absent or if the tree is being shown, sorted, or classifying.

### `Tree:clear_selection`

```titan signature
function Tree:clear_selection()
```

Deselect every item in the tree. Allowed during `Tree:walk`.

Raises `cui.Error` (`views.Tree:clear_selection`) if the tree is being shown, sorted, or classifying.

### `Tree:sort`

```titan signature
function Tree:sort(less: function (T, T): boolean, descending: boolean)
```

Stably sort every sibling list once using `less` (reversed when `descending` is `true`). Items added afterward still append at the end. Clears the header sort column (`sorted_by` returns `nil`). All-or-nothing: if `less` raises, the tree order is unchanged. Complexity: O(n log n) comparisons and O(n) temporary storage.

- `less`: Strict ascending comparator.
- `descending`: `true` for high-to-low order.

Raises `cui.Error` (`views.Tree:sort`) if the tree is locked.

### `Tree:sorted_by`

```titan signature
function Tree:sorted_by(): (Column<|T|>?, boolean)
```

The column whose header last sorted the tree (`nil` initially and after `Tree:sort`) and its direction. Complexity: O(1).

Returns: `(column, descending)`.

### `Tree:set_children`

```titan signature
function Tree:set_children(parent: T, children: const? {T})
```

Replace the direct children of `parent` with `children` in order. Existing children of `parent` that remain keep their subtrees, open state, and selection; removed children are retired (moving the cursor to `parent` if it was under one). Marks `parent` loaded and invalidates any open `Load` request for it. All-or-nothing: every child is validated and classified under the lock before any link changes. Complexity: O(old children + new children + removed items + depth * removed children).

- `parent`: Item in this tree (a leaf becomes a loaded branch).
- `children`: Replacement children (mutable Array, `const` Array, or literal).

Raises `cui.Error` (`views.Tree:set_children`) if the tree is locked, `parent` is absent, or `children` has a hole, `nil`, `NaN`, duplicate, or an item already elsewhere in the tree.

### `Tree:unload`

```titan signature
function Tree:unload(item: T)
```

Remove everything under branch `item` and close it; leaves are ignored. In a lazy tree, `item` returns to the unloaded state so the next open triggers the loader again (refresh). Any open `Load` request for `item` or its descendants becomes stale; a cursor inside the removed subtree moves to `item`. Complexity: O(removed items + depth * direct children).

- `item`: Item in this tree.

Raises `cui.Error` (`views.Tree:unload`) if the tree is locked or `item` is absent.

### `Tree:set_loader`

```titan signature
function Tree:set_loader(load: function (Load<|T|>): {T}?)
```

Set or replace the loader callback of a lazy tree, taking effect on the next `Tree:show`. Complexity: O(1).

- `load`: Loader receiving each branch's `Load<|T|>`; returns `{T}` synchronously or `nil` for async completion.

Raises `cui.Error` (`views.Tree:set_loader`) while the tree is being shown, walked, sorted, or classifying.

### `Tree:move`

```titan signature
function Tree:move(items: const? {T}, to: Drop<|T|>): boolean
```

Move `items` (each with its subtree, deduplicated to topmost items in tree order) to destination `to`, opening the destination parent. Complexity: O(n) items in the tree to order `items`, plus a scan of each moved item's source and destination sibling lists.

- `items`: Items in this tree to move.
- `to`: Target `Drop<|T|>` destination.

Returns: `true` if moved; `false` (changing nothing) when `items` is empty or `to` targets one of the moved items or a descendant of one.

Raises `cui.Error` (`views.Tree:move`) if the tree is locked, any item or target is absent, `items` has a hole, or `to` is `Drop.inside(branch)` on an unloaded/pending lazy branch.

### `Tree:show`

```titan signature
function Tree:show(ui: cui.Context, id: string, columns: const? {Column<|T|>}, width: cui.Size?,
                   height: cui.Size?, row_height: float?, guides: boolean, draggable: boolean,
                   can_drop: (function (Drop<|T|>): boolean)?,
                   menu: (function (cui.Context, T))?): TreeEvents<|T|>
```

Draw the tree as a CUI tree table (`data.tree_table`) and report this frame's events.

Column 1 must provide `text` (used for display names and type-ahead) and may provide `icon`. Columns `2..#columns` use `cell` or `text`. `columns` is validated (holes raise `cui.Error`) and snapshotted once for the duration of the call, and is not retained after `show` returns (other than the active sort column). After the table scope ends, `Tree:show` applies updates in order: (1) cursor, pending load markers, and any drop (calling no application code), (2) header sort if a sortable header was clicked, (3) lazy loaders for opened unloaded branches, (4) `menu` (via `data.tree_table_menu_with`) if open, and (5) returns `TreeEvents`.

While `show` runs, the tree is locked against mutation. `Tree:show` cannot be nested inside another open `Tree:show` or `Table:grid` (or low-level `data.tree_table` / `data.data_grid`) on the same `Context`; attempting to nest raises `cui.Error` without disturbing the outer view (plain `Table:show` and distinct `Context`s are allowed). If a builder, reader, comparator, or loader raises, every scope opened by `show` or the builder unwinds cleanly, the loading flags are reconciled without running user code during unwind, and the original error propagates.

Clearing a `Tree` (or removing its last item) discards all domain items and resets CUI's transient presentation state (open context menu, Shift anchor, column widths, and scroll position) in every `Context` showing the tree, while handing keyboard focus over cleanly to the refilled presentation. Internal compaction after many removals preserves `cursor`, `selection`, and `open` state: in a single presentation with no open context menu, scroll position, column widths, and keyboard focus stay intact; when multiple presentations have shown the tree since the last reset or a context menu is open, compaction resets transient CUI state across every `Context` and hands keyboard focus over cleanly. Compaction runs only at the start of a `show` after the primary mouse button has been up across two consecutive `show` calls; a compaction triggered while another presentation shows the tree may cancel an active drag without a drop. Show distinct `Tree` models mounted at the same UI location under distinct `id` strings.

- `ui`: Current frame's `cui.Context`.
- `id`: Widget id.
- `columns`: At least one `Column<|T|>`; column 1 must have `text`.
- `width`: Width (default fill).
- `height`: Height (default fill).
- `row_height`: Row height in points (`nil` for CUI default).
- `guides`: Draw tree indentation guide lines.
- `draggable`: Allow dragging rows to reorder or reparent.
- `can_drop`: Optional predicate called for candidate drops (drops inside unloaded/pending lazy branches are refused automatically before calling `can_drop`).
- `menu`: Optional context-menu builder called inside `data.tree_table_menu_with` when the item's context menu is open.

Returns: `TreeEvents<|T|>` for this frame.

Raises `cui.Error` (`views.Tree:show`) if the tree is already locked, `columns` is empty or contains a hole, `columns[1].text` is `nil`, or another `Tree:show` / `Table:grid` is already open on `ui`.

## Table

### `Table`

```titan signature
record Table<|T|>
end
```

A model of distinct rows (`T`, compared with `==`) with typed sorting, selection, keyboard cursor, and Shift anchor. Render small tables with `Table:show` or large datasets with virtualized `Table:grid`.

While `Table:show`, `Table:grid`, or a sort comparator runs, every mutating method raises `cui.Error`.

### `Table.new`

```titan signature
function Table.new(): Table<|T|>
```

Create an empty, unsorted table with nothing selected.

Returns: An empty `Table<|T|>`.

### `Table:set_rows`

```titan signature
function Table:set_rows(rows: const? {T})
```

Replace the table's rows with a copy of `rows`, sorted by the current sort column. Retained rows (matched by `==`) keep their selection; the cursor and Shift anchor stay with their rows—reuse the same row values across refreshes when you want selection and cursor to follow an entity. When the cursor's row leaves, the row now at that position becomes the cursor; when the anchor's row leaves, the anchor becomes the cursor. All-or-nothing: if validation or `less` raises, the table is unchanged. Call when data changes, not every frame. Complexity: O(n) plus O(n log n) comparisons when sorted.

- `rows`: Distinct values, no holes, no `nil`, no `NaN` (`false` and `0` are valid). Later edits to this Array do not affect the table.

Raises `cui.Error` (`views.Table:set_rows`) before mutating if locked, or for a hole, `nil`, `NaN`, or duplicate row.

### `Table:rows`

```titan signature
function Table:rows(): const {T}
```

The rows in displayed order as a cached read-only snapshot (`const {T}`). Returns the same Array until the rows or sort change, allocating nothing per frame, and cannot be cast back to a mutable `{T}`. Complexity: O(1) once cached.

Returns: Read-only snapshot of rows.

### `Table:count`

```titan signature
function Table:count(): integer
```

Number of rows. Complexity: O(1).

Returns: Row count.

### `Table:sort_by`

```titan signature
function Table:sort_by(column: Column<|T|>?, descending: boolean)
```

Stably sort the rows by `column.less`, or pass `nil` to restore the exact order passed to the last `set_rows`. All-or-nothing: if `less` raises, rows, order, selection, cursor, and sort state remain unchanged. Complexity: O(n log n) comparisons when `column ~= nil`, O(n) when `nil`.

- `column`: Column with `less`, or `nil` for the given order.
- `descending`: `true` for high-to-low order (ignored when `column == nil`).

Raises `cui.Error` (`views.Table:sort_by`) if locked or if `column ~= nil` has no `less`.

### `Table:sorted_by`

```titan signature
function Table:sorted_by(): (Column<|T|>?, boolean)
```

Current sort column (`nil` for the given order) and direction. Updates when the user clicks a sortable header in `Table:show` or `Table:grid`. Complexity: O(1).

Returns: `(column, descending)`.

### `Table:selection`

```titan signature
function Table:selection(): {T}
```

All selected rows in displayed order. Complexity: O(n).

Returns: A new mutable Array owned by the caller.

### `Table:selected`

```titan signature
function Table:selected(): T?
```

First selected row in displayed order, or `nil` if nothing is selected. Complexity: O(n) worst case.

Returns: First selected row or `nil`.

### `Table:is_selected`

```titan signature
function Table:is_selected(row: T): boolean
```

Whether `row` is selected. Complexity: O(1).

- `row`: Row in this table.

Returns: `true` when selected.

Raises `cui.Error` (`views.Table:is_selected`) if `row` is not in the table.

### `Table:select`

```titan signature
function Table:select(row: T, selected: boolean)
```

Select or deselect `row`. Complexity: O(1).

- `row`: Row in this table.
- `selected`: Selection state.

Raises `cui.Error` (`views.Table:select`) if locked or if `row` is not in the table.

### `Table:clear_selection`

```titan signature
function Table:clear_selection()
```

Deselect every row. Complexity: O(n).

Raises `cui.Error` (`views.Table:clear_selection`) if locked.

### `Table:cursor`

```titan signature
function Table:cursor(): T?
```

Row currently holding the keyboard cursor. A non-empty table always has a cursor (initially its first row). Complexity: O(1).

Returns: Cursor row, or `nil` when the table is empty.

### `Table:set_cursor`

```titan signature
function Table:set_cursor(row: T)
```

Move the keyboard cursor to `row`; the next `Table:grid` scrolls it into view, including when called before the first `Table:grid`. Complexity: O(1).

- `row`: Row in this table.

Raises `cui.Error` (`views.Table:set_cursor`) if locked or if `row` is not in the table.

### `Table:show`

```titan signature
function Table:show(ui: cui.Context, id: string, columns: const? {Column<|T|>}, height: cui.Size?,
                    striped: boolean, compact: boolean, selectable: boolean, plain: boolean): T?
```

Draw every row using `data.table` and return the row clicked this frame. `columns` is snapshotted once for the duration of the call and is not retained after `show` returns (other than the active sort column). With `selectable`, rows take focus and a click single-selects the clicked row while also setting the cursor and Shift anchor to that row (matching `Table:grid`). A sortable header click sorts after the table scope ends (all-or-nothing) and requests a redraw. Plain `Table:show` does not open a CUI data grid (use `Table:grid` for virtualized scrolling and `data.data_grid_edit`).

- `ui`: Current frame's `cui.Context`.
- `id`: Widget id.
- `columns`: Column descriptors read during this call.
- `height`: Fixed height (scrolls when set; `nil` sizes to content).
- `striped`: Alternate row shading.
- `compact`: Compact row height.
- `selectable`: Enable row focus and click selection.
- `plain`: Omit surface background, border, and rounded corners.

Returns: Clicked row this frame, or `nil`.

Raises `cui.Error` (`views.Table:show`) if locked or if `columns` contains a hole.

### `Table:grid`

```titan signature
function Table:grid(ui: cui.Context, id: string, columns: const? {Column<|T|>}, width: cui.Size?,
                    height: cui.Size?, row_height: float?, striped: boolean, selectable: boolean,
                    checkboxes: boolean): T?
```

Draw only the rows currently in view using a virtualized managed scope (`data.data_grid_with`) and return the row clicked this frame. `columns` is snapshotted once for the duration of the call and is not retained after `grid` returns (other than the active sort column). Cursor, Shift anchor, and selection are tracked by row identity across sorts and `set_rows`; when a sort, `set_rows`, or `set_cursor` (including before the first `grid`) moves the cursor's row, the grid scrolls it into view. With `selectable`, CUI's spreadsheet selection applies (click, Shift-click, Ctrl-click, Ctrl+A, Esc, Space, arrow keys). A sortable header click sorts after the scope ends (all-or-nothing) and requests a redraw. Inside a `Column.cell` callback of `Table:grid`, `Table:grid` has already opened the current cell with `data.data_grid_cell`, so edit the current cell inline with `data.data_grid_edit(ui, buffer)` (not `data.data_grid_cell_edit`, which opens a new cell and shifts later columns), and do not reshape or re-sort the table while an inline edit is active. `Table:grid` cannot be nested inside another open `Table:grid` or `Tree:show` on the same `Context` (raises `cui.Error` without disturbing the outer view; plain `Table:show` and distinct `Context`s are allowed).

- `ui`: Current frame's `cui.Context`.
- `id`: Widget id.
- `columns`: Column descriptors read during this call.
- `width`: Width (default fill).
- `height`: Height (default fill).
- `row_height`: Row height in points (default `40.0`).
- `striped`: Alternate row shading.
- `selectable`: Enable spreadsheet selection and keyboard navigation.
- `checkboxes`: With `selectable`, show a leading checkbox column.

Returns: Clicked row this frame, or `nil`.

Raises `cui.Error` (`views.Table:grid`) if locked, if `columns` contains a hole, or if another `Table:grid` / `Tree:show` is already open on `ui`.

## List

### `List`

```titan signature
record List<|T|>
end
```

An ordered list of distinct items (`T`, compared with `==`) whose rows preserve per-item widget state (focus, text cursors, animations) when other items are added, removed, or moved.

Each item receives a private id upon insertion; ids are never reused by a `List`, and `add` raises `cui.Error` before exceeding `2,147,483,647` ids given out over the list's lifetime. While `List:show` runs, `add`, `remove`, `move`, and `clear` raise `cui.Error`; `select` remains allowed so a row may choose its item.

### `List.new`

```titan signature
function List.new(items: (const? {T})?): List<|T|>
```

Create a list holding a copy of `items` in order (`nil` for an empty list).

- `items`: Optional initial items (distinct, no holes, no `nil`, no `NaN`; `false` and `0` are valid).

Returns: A `List<|T|>`.

Raises `cui.Error` (`views.List.new`) for a hole, `nil`, `NaN`, or duplicate item (before mutating).

### `List:items`

```titan signature
function List:items(): const {T}
```

The items in order as a cached read-only snapshot (`const {T}`). Allocates nothing per frame until the list changes and cannot be cast back to `{T}`. Complexity: O(1) once cached.

Returns: Read-only snapshot of items.

### `List:count`

```titan signature
function List:count(): integer
```

Number of items. Complexity: O(1).

Returns: Item count.

### `List:contains`

```titan signature
function List:contains(item: T): boolean
```

Whether `item` is in the list. Complexity: O(1).

- `item`: Any value of type `T`.

Returns: `true` if present.

### `List:add`

```titan signature
function List:add(item: T, at: integer?)
```

Insert `item` before 1-based position `at` (default after the last item; values `< 1` clamp to `1`, values `> count + 1` clamp to `count + 1`). Cancels any in-progress reorder drag on the next `show` without disturbing unaffected rows' widget state. Complexity: O(n).

- `item`: Distinct value not already in the list (not `nil` or `NaN`; `false` and `0` are valid).
- `at`: Optional 1-based insertion position.

Raises `cui.Error` (`views.List:add`) before mutating if showing, for `nil`, `NaN`, or duplicate `item`, or after `2,147,483,647` item ids have been handed out by this list.

### `List:remove`

```titan signature
function List:remove(item: T): boolean
```

Remove `item`. Clears `selected()` if `item` was selected. Cancels any in-progress reorder drag on the next `show` without disturbing remaining rows' focus or state. Complexity: O(n).

- `item`: Item to remove.

Returns: `true` if removed; `false` if absent.

Raises `cui.Error` (`views.List:remove`) if showing.

### `List:move`

```titan signature
function List:move(item: T, to: integer)
```

Move `item` to 1-based position `to` (clamped to `1..count`), keeping other items in order. If `item` is already at the clamped position, `move` is a no-op and does not cancel an in-progress reorder drag; otherwise, it cancels any in-progress reorder drag on the next `show`. Complexity: O(n).

- `item`: Item in this list.
- `to`: Target 1-based position.

Raises `cui.Error` (`views.List:move`) if showing or if `item` is not in the list.

### `List:clear`

```titan signature
function List:clear()
```

Remove every item and clear `selected()`. Cancels any in-progress reorder drag on the next `show`.

Raises `cui.Error` (`views.List:clear`) if showing.

### `List:selected`

```titan signature
function List:selected(): T?
```

The single chosen item, or `nil`. Complexity: O(1).

Returns: Chosen item or `nil`.

### `List:select`

```titan signature
function List:select(item: T?)
```

Set the chosen item (or `nil` to clear it). Allowed while `List:show` is running. Complexity: O(1).

- `item`: Item in this list, or `nil`.

Raises `cui.Error` (`views.List:select`) if a non-nil `item` is not in the list.

### `List:show`

```titan signature
function List:show(ui: cui.Context, id: string, row: function (cui.Context, T), gap: float?,
                   reorderable: boolean): boolean
```

Build `row(ui, item)` for each item in order inside a managed column or reorder scope. Each row runs inside an id scope derived from `id` and the item's private id, so focus and widget state stay with the item across edits and two lists with distinct `id`s never collide even when holding equal values.

When `reorderable` is `true`, the list uses `data.reorder`: rows gain drag handles, CUI's fixed 6-point spacing applies (`gap` applies to plain lists only), and up to 256 rows are reorderable (rows past 256 render as plain rows with preserved item ids). On the frame a drop commits, CUI moves the row before `body` completes, so rows between the old and new positions render in the old order for that single frame; `show` updates the list order, requests a redraw, and returns `true`. Any external `add`, `remove`, `move`, or `clear` between frames cancels an active press or drag so nothing drops onto a shifted row.

- `ui`: Current frame's `cui.Context`.
- `id`: Widget id for the list.
- `row`: Builder called once per item.
- `gap`: Spacing in points between rows of a plain list (default `6.0`; ignored when `reorderable` is `true`).
- `reorderable`: Enable drag-to-reorder.

Returns: `true` on the frame a drag drop reordered the list; `false` otherwise.

Raises `cui.Error` (`views.List:show`) if the list is already being shown.
