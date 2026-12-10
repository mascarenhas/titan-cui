# Model views

Four pure-Titan modules—[`cui.views`](../reference/cui-views.md), [`cui.kanban`](../reference/cui-kanban.md), [`cui.forms`](../reference/cui-forms.md), and [`cui.commands`](../reference/cui-commands.md)—sit above the low-level CUI bindings. They contain no `foreign` declarations, no C code, and no cross-imports between one another, so importing `cui.forms` pulls in neither `cui.views` nor `cui.kanban`, and every type runs identically on native and browser targets.

## Why models exist above immediate-mode widgets

Low-level CUI bindings map CUI's C API directly: `data.tree_table` expects a flat `{data.TreeNode}` linked by 1-based slot numbers, `planning.kanban` reports integer card ids and column numbers, and `overlay.command_palette` returns an integer index into an options Array. That directness keeps the binding layer predictable and allocation-free when you want full control.

When an application holds domain values—files, tasks, telemetry rows, or commands—maintaining parallel index Arrays, translating drops, keeping selection aligned across sorts, and guarding against stale widget state adds boilerplate and subtle bugs. Each model module owns that bookkeeping for one family of widgets while leaving rendering inside your normal frame loop.

## What `show` returns

Immediate-mode models do not fire callbacks to notify you of user actions during rendering. Instead, `show` (or `Table:grid`) renders the widget inside a managed CUI scope, finishes any internal update such as a drop or header sort after the scope ends, unlocks the model, and returns typed values describing what happened on that frame:

- `Tree:show` returns `TreeEvents<|T|>` (`clicked`, `activated`, `cursor_moved`, `expanded`, `collapsed`, `selection_changed`, `moved`).
- `Table:show` and `Table:grid` return the clicked row `T?`.
- `List:show` returns `true` on the frame a drag drop reordered the list.
- `Board:show` returns `BoardEvents<|T|>` (`moved`, `clicked`, `add`).
- `Form:show` returns `true` on the frame the form was submitted and every check passed.
- `Palette:show` returns `true` on the frame a command ran.

Because events arrive after `show` returns, the model is idle again when you react to them: you can open files, remove items, reorder rows, or trigger background work immediately.

## The lock and note-then-apply

While a model is actively calling into application code, changing its structure underneath an open widget scope or an in-progress sort would corrupt traversal or invalidate CUI's write-back. Every model therefore enforces a lock while busy, raising `cui.Error` whose `operation` names the rejected method:

| Model | Refused while showing | Refused while reading (walk, sort, classify, check, reset) |
| --- | --- | --- |
| `Tree` | Every mutator (and `set_loader` / nested `show`) | During `walk`: structural mutators and `set_loader` raise; view-state methods (`select`, `clear_selection`, `set_open`, `reveal`, `set_cursor`) work. During `sort` or lazy classification: every mutator and `set_loader` raise. |
| `Table` | Every mutator (and nested `show`/`grid`) | During `sort_by`, `set_rows`, or header sort: every mutator raises. |
| `List` | `add`, `remove`, `move`, `clear`, nested `show` (`select` works) | — |
| `Board` | Every mutator (and nested `show`) | — |
| `Form` | Adding fields, `reset`, nested `show` (`submit` works) | During checks or `reset`: adding fields, `reset`, `show`, `is_valid`, and `submit` raise. |
| `Palette` | Nested `show` from a command action (`add`, `clear`, `open`, `close` work) | — |

Locks are always released by `defer`, so an error inside a builder, comparator, classifier, or loader never leaves a model stuck locked.

When a button inside a row needs to mutate its owning model—such as a Delete button inside a `List` row or a `Tree` context menu—record the target in a local variable during `show` and apply the change immediately after `show` returns:

```titan module
local cui = import "cui"
local controls = import "cui.controls"
local layout = import "cui.layout"
local views = import "cui.views"

record Task
  const title: string
end

--- Draw a list with a delete button per row using note-then-apply.
function draw_tasks(ui: cui.Context, tasks: views.List<|Task|>)
  local doomed: Task? = nil
  tasks:show(ui, "tasks", function (u: cui.Context, task: Task)
    layout.row { ui = u, gap = 8.0, width = cui.FILL, body = function ()
      controls.text { ui = u, text = task.title, width = cui.FILL }
      if controls.button(u, "Delete") then doomed = task end
    end }
  end)
  if doomed ~= nil then tasks:remove(doomed) end
end
```

## Six kinds of callbacks

Model APIs invoke six distinct categories of Titan closures, each with clear rules:

1. **Builders** (`Column.cell`, `List:show` `row`, `Board:show` `card`, `Tree:show` `menu`, `Form:row` `build`): run inside the widget's CUI scope to emit components on the `ui` they receive. The model is locked; raising unwinds every scope cleanly.
2. **Readers** (`Column.text`, `Column.icon`, `Tree:show` `can_drop`, `Form` `validate` and `check`): read application state and return a value. Never build widgets, manage frames, inject input, or suspend—type-ahead labels and drop predicates run synchronously inside CUI C calls (see [Callbacks](callbacks.md)).
3. **Comparators and classifiers** (`Column.less`, `Tree:sort` `less`, `tree_of` `children`, `lazy_tree` `is_branch`): run in Titan outside CUI's C calls. Every sort and child replacement is **all-or-nothing**: links and row orders are committed only after all comparisons or classifications succeed, so a raised error leaves the model untouched.
4. **Visitors** (`Tree:walk` `visit`): traverse items in pre-order. Reshaping the tree is refused; updating selection, open state, or cursor is allowed.
5. **Loaders** (`lazy_tree` `load`, `Tree:set_loader`): run at the end of `Tree:show` after the table scope closes. Return `{T}` to install children immediately, or `nil` to keep the branch pending and call `Load:finish` or `Load:abort` later. Because `Tree:show` is still active when `load` runs, calling `Load:finish` synchronously inside `load` raises `cui.Error`—return the Array directly instead.
6. **Actions** (`Palette:add` `run`): run at the end of `Palette:show`, after the palette has already closed. Actions may mutate or reopen the palette, but must not call `Palette:show` recursively or suspend the UI Task.

## Identity, snapshots, and what CUI keeps by position

Every model identifies items with Titan `==` and stores them as Map keys. Records, unions, strings, integers, booleans (`false` is valid), numbers (`0` is valid), and functions all work when distinct values represent distinct items. Interface values create distinct wrappers on conversion and must not be used as `T`; `nil` and `NaN` are rejected with `cui.Error` before mutating any model (including `value`-typed models), and duplicates raise `cui.Error` before changing model state. Because `Table:set_rows` matches retained rows with `==`, passing freshly constructed record instances on every refresh starts selection and cursor over—reuse the same row values across refreshes when you want selection and cursor to follow an entity.

Array ownership follows three consistent rules:

- **Parameters (`const? {T}`):** accept mutable Arrays, `const` Arrays, or literals. Models validate and copy inputs during the call; later caller mutations never reach the model. `columns` passed to `Tree:show`, `Table:show`, and `Table:grid` is snapshotted once for the duration of the call and is not retained after exit (other than the active sort column).
- **Read-only snapshots (`const {T}`):** `Table:rows`, `List:items`, `Board:lanes`, and `Lane:cards` return a cached `const` Array that allocates nothing across unchanged frames and cannot be cast back to a mutable `{T}`.
- **Fresh owned Arrays (`{T}`):** `Tree:children`, `Tree:selection`, `Table:selection`, and `Choice:labels` allocate a new mutable Array owned by the caller.

Because CUI stores some transient interaction state per `(Context, widget id)` by internal row or node position, each model explicitly separates what it owns by identity from what CUI retains transiently:

| State | Owner | User-observable guarantee |
| --- | --- | --- |
| `Tree` cursor, open state, selection, topology, lazy state | `Tree` | Always bound to item identity. Removing the cursor's item moves it to the next sibling, else previous sibling, else parent. Programmatic `set_open` or `set_cursor` normalizes a hidden cursor to its nearest visible ancestor without emitting `cursor_moved`; `Tree:reveal` scrolls the target into view even before the first `show`. |
| `Tree:clear` (and removing the last item) | `Tree` + CUI | Discards all domain items and state, invalidates open lazy requests, and resets CUI's transient presentation state (open context menu, Shift anchor, column widths, scroll) in **every** `Context` showing the tree, while handing keyboard focus over cleanly if the tree is refilled. |
| `Tree` internal compaction after removals | `Tree` + CUI | Preserves domain `cursor`, `selection`, and `open` state. When only one presentation has shown the tree since the last reset and no context menu is open, scroll position, column widths, and keyboard focus stay intact. When multiple presentations have shown the tree or a context menu is open, compaction resets transient CUI state across every `Context` and hands keyboard focus over cleanly. Compaction waits until the primary mouse button has been up across two consecutive `show` calls; a compaction triggered while another presentation shows the tree may cancel an active drag without a drop. Show distinct `Tree` models at one UI location under distinct widget `id`s. |
| `Tree` Shift-click range anchor | CUI | After the anchor's item is removed, hidden inside a closed branch, or reset by `clear`/compaction, a Shift-click extends from CUI's retained row until a plain click or arrow key resets it. Selection itself always belongs to the right items. |
| `Table:grid` cursor, Shift anchor, selection | `Table` | All three follow their row values across sorts and `set_rows`, and `Table:set_cursor` scrolls the target into view even before the first `Table:grid`. When the cursor's row leaves, the row now at that position becomes the cursor; when the anchor's row leaves, the anchor becomes the cursor. Inside `Column.cell` of `Table:grid`, edit the current cell with `data.data_grid_edit(ui, buffer)` (plain `Table:show` has no open data grid); do not reshape or re-sort a `Table` while an inline edit is active. |
| `List` row widget state and reorder drags | `List` | Each item keeps a stable private id under the list's `id`, so text focus and widget state survive insertions and deletions in both plain and `reorderable` modes (and across distinct lists holding equal values). External `add`, `remove`, `clear`, or a position-changing `move` cancels an in-progress drag on the next `show` without disturbing unaffected rows' focus. Reorderable lists drag up to 256 rows (rows past 256 render as plain rows with preserved item ids), use CUI's fixed 6-point spacing, and render rows between old and new positions in the old order on the single drop frame. |
| `List` and `Board` item/card id lifetimes | `List` / `Board` | Ids are never recycled over one model's lifetime, preventing a newly added item or card from inheriting a removed item's drag or focus; `add` raises `cui.Error` cleanly before reaching CUI's 32-bit signed id ceiling (`2,147,483,647`). |

## Lazy loading lifecycle

A branch in a `views.lazy_tree` moves through three states:

- **Unloaded:** displays a disclosure chevron; refuses `add` and `move(..., Drop.inside(branch))` with `cui.Error`, and refuses user drops inside it before `can_drop` runs. Opening the branch (by the user or via `Tree:set_open`) triggers the loader at the end of the next `Tree:show`. If no loader is attached yet, the loading indicator stays until `Tree:set_loader` supplies one.
- **Pending:** waiting on one open `Load<|T|>` request (`Tree:is_loading` is `true`). Closing and reopening does not start a duplicate request. Calling `request:finish(children)` transitions to loaded; calling `request:abort()` closes the branch and returns to unloaded.
- **Loaded:** children are known (possibly empty). Emptying a loaded branch by drag or removal never puts it back into a loading state. Call `Tree:unload(branch)` to clear its children, close it, and return it to unloaded for a fresh load on the next open.

Every `Load<|T|>` request is tied to its specific load cycle. Removing the branch, calling `Tree:unload`, calling `Tree:set_children`, or finishing/aborting the request marks it stale (`request:is_current()` returns `false`), and later `finish` or `abort` calls return `false` without changing the tree.

## Scopes and error recovery

Every model view opens CUI containers exclusively through managed closure forms (`data.tree_table`, `data.tree_table_menu_with`, `data.table`, `data.data_grid_with`, `layout.column`, `data.reorder`, `planning.kanban`). If a builder raises—or leaves a `begin_*` pair open—the enclosing closure unwinds cleanly before propagating the error, so catching an error around `show` inside a hand-written `begin_frame`/`end_frame` leaves the frame balanced (see [Ownership and lifetimes](ownership-and-lifetimes.md#scope-stack)). In `Tree:show`, an exceptional exit also reconciles loading markers without running application code during unwind, leaving no branch stuck showing a spinner. Because CUI tracks one active data grid / tree table build per `Context`, nesting `Tree:show` or `Table:grid` inside another open `Tree:show` or `Table:grid` on the same `Context` raises `cui.Error` without disturbing the outer view (plain `Table:show` inside a cell and nested views on distinct `Context`s are allowed).
