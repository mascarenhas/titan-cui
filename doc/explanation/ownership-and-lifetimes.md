# Ownership and lifetimes

## Close what you open

`App` and offscreen `Context` own native resources. Close them with `defer`:

```titan fragment
const window = app.create { title = "Notes" }
defer window:close()
```

`close()` is idempotent. Finalization is a backstop with target-specific limits (for example, a browser `Hud` finalizer does not issue GL delete calls); always close explicitly with `close()`.

Only one `App` can be open at a time: `app.create` raises `app.active` until the previous window is closed. An `App` you drop without closing keeps its window, and blocks the next `create`, until the collector finalizes it, so always close windows explicitly. Offscreen contexts have no such limit.

## Borrowed contexts

`window:ui()` lends the window's `Context`. It keeps its `App` alive while you hold it, but borrowed Contexts cannot be closed or framed directly: `Context:close`, `begin_frame`, `end_frame`, `set_viewport`, and `render_rgba` raise `context.borrowed` while live (use the `App` or `Hud` methods instead). After `window:close()`, `Context:is_closed()` stays callable, while live queries and widget calls raise `context.closed`, and every `App` method except `close` and `is_closed` raises `app.closed`.

## Closure scopes

Closure containers (`layout.column { body = ... }`, `layout.split`, `ui:id_scope`, `overlay.dialog`, …) run your body between CUI's begin and end calls. While a body runs, the frame it belongs to cannot end or change: `frame()`, `screenshot()`, `close()`, `Context:end_frame()`, and `Context:close()` raise `frame.scope` once state and ownership prerequisites pass (a borrowed Context reports `context.borrowed` first). This keeps every pointer CUI holds for the open container valid until its end call. With the `begin_*`/`end_*` pairs, keep each pair inside one frame yourself.

## Scope stack

Each `Context` keeps a stack of its open `begin_*` scopes. An `end_*` that does not match the innermost open scope (or comes with no scope open) raises `scope.mismatch` and changes nothing; `Context:end_frame()`, `Context:close()` and the App's frame transitions raise `scope.unbalanced` while a pair scope is still open; more than 64 nested scopes raise `scope.depth`. A conditional scope whose `begin_*` returned false is not on the stack: skip its body and its `end_*`. Scopes whose `begin_*` returns false but stay open (a node or a kanban card that is not hovered, for example) always need their `end_*`. A `begin_*` that raises before CUI's begin ran pushes nothing and releases its pending scope's retained arguments.

A closure form owns exactly the scope it opened: an `end_*` call cannot end it (`scope.mismatch`). When the body returns with `begin_*` scopes of its own still open, the closure ends them, innermost first, then its own scope, then reports `scope.unbalanced` unless closing those scopes raised another error (such as a forced-end callback failure). When the body raises, the closure ends the same scopes without writing anything back, and the body's error propagates unchanged; errors of callbacks during that cleanup are dropped. `Context:frame` does the same for the scopes open when its body finishes, then ends the frame; if an unwinder fails before C finishes, the Context is marked broken (`context.broken`) and stays closable.

A scope that takes an array CUI writes back into at `end_*` (a tree table's nodes, for example) borrows that array until its end: the same array cannot be borrowed by another open scope of that Context, and if your body replaces an element or changes the array's length, `end_*` skips the write-back and raises. Change fields of the elements instead; they are overwritten by what CUI holds when the scope ends. When a callback of that `end_*` also failed, the callback's error is the one raised.

`data.tree_sort` snapshots its writable array while calling its comparator: it writes its results back only if the array's length and element identities are unchanged after the C call; otherwise it raises after the call (the comparison's own error comes first). The file browser and file picker instead hold a write lease on their `TextBuffer`: while lent to such a callback-capable CUI edit, `set`, `clear`, and another CUI edit of this buffer (a widget of another Context, for example) raise `text_buffer.leased` until the call returns.

## Per-frame memory

Generated NUL-terminated string parameters marshaled through `cstr` reject embedded NUL; counted byte strings can preserve it. Frame-scoped arguments (strings, item arrays, and drawing commands that need to outlive a call) are copied into CUI's per-frame memory, which lives until the next frame begins; retained cells, buffers, and native descriptor strings are rooted for the lifetime their C pointer needs.

## Cells and text buffers

`cui.Bool`, `cui.Int`, `cui.Float`, `cui.Double`, and `cui.TextBuffer` hold C memory managed by the garbage collector: no `close`. CUI can write directly into a `TextBuffer`'s C storage during calls; editing normally reuses the buffer, growing (up to its `max_capacity`) when an edit fills more than half of it.

## Images

`draw.create_image` and `files.load_image` return an `Image` owned by one context's renderer. `image:close()` is deferred until nothing reads the frame that may draw it: the paint functions of the frame in which you close it still draw it, and its texture is destroyed when the next frame begins (`begin_frame`, or `app:frame()` after presenting), so repeated `render_rgba` calls still see it. `Context:close()` destroys pending images; closing a window discards them with its renderer. Drawing an image closed in an earlier frame raises `image.closed`; drawing an image of another context raises `image.context`.

## Drawing handles

The `DrawList` a paint function receives is valid only during that call. Keeping it and using it later, even during another paint, raises `draw.expired`. If a paint function raises, what it drew before the error stays, the clips it pushed are popped, and the error is raised from the call that ended the frame.

## Callbacks

Paint functions, input hooks, and routes are kept only as long as CUI may call them: a paint function for the frame that registered it, an input hook until you replace it or close the context. Retained cells, buffers, and native descriptor strings are rooted for the lifetime their C pointer needs; text passed to a callback (`InputEvent.text`) is a copy. See [callbacks](callbacks.md).
