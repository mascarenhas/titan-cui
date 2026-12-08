# Ownership and lifetimes

## Close what you open

`App` and offscreen `Context` own native resources. Close them with `defer`:

```titan
const window = app.create { title = "Notes" }
defer window:close()
```

`close()` is idempotent. A garbage-collection finalizer is only a backstop for programs that forget; it goes through the same teardown as `close()`.

Only one `App` can be open at a time: `app.create` raises `app.active` until the previous window is closed. An `App` you drop without closing keeps its window, and blocks the next `create`, until the collector finalizes it, so always close windows explicitly. Offscreen contexts have no such limit.

## Borrowed contexts

`window:ui()` lends the window's `Context`. It keeps its `App` alive while you hold it, but you cannot close it or frame it yourself: `Context:close`, `begin_frame`, `end_frame`, `set_viewport` and `render_rgba` raise `context.borrowed` on a borrowed context. After `window:close()`, every use of the old context raises `context.closed`, and every `App` method except `close` and `is_closed` raises `app.closed`.

## Closure scopes

Closure containers (`layout.column { body = ... }`, `layout.split`, `ui:id_scope`, `overlay.dialog`, …) run your body between CUI's begin and end calls. While a body runs, the frame it belongs to cannot end or change: `frame()`, `screenshot()`, `close()`, `Context:end_frame()` and `Context:close()` raise `frame.scope`. This keeps every pointer CUI holds for the open container valid until its end call. With the `begin_*`/`end_*` pairs, keep each pair inside one frame yourself.

## Per-frame memory

Strings, item arrays and drawing commands you pass to CUI are copied into CUI's frame memory, which lives until the next frame begins. It covers CUI reading them at the end of the frame, during a screenshot, or while closing the window, so temporary strings such as `"Add " .. n` are safe everywhere.

## Cells and text buffers

`cui.Bool`, `cui.Int`, `cui.Float`, `cui.Double` and `cui.TextBuffer` hold C memory managed by the garbage collector: no `close`. A `TextBuffer` grows (up to its `max_capacity`) when text fills more than half of it; CUI copies the text during each call, so growing between frames is safe.

## Images

`draw.create_image` and `files.load_image` return an `Image` owned by one context's renderer. `image:close()` is deferred until nothing reads the frame that may draw it: the paint functions of the frame in which you close it still draw it, and its texture is destroyed when the next frame begins (`begin_frame`, or `app:frame()` after presenting), so repeated `render_rgba` calls still see it. `Context:close()` destroys pending images; closing a window discards them with its renderer. Drawing an image closed in an earlier frame raises `image.closed`; drawing an image of another context raises `image.context`.

## Drawing handles

The `DrawList` a paint function receives is valid only during that call. Keeping it and using it later, even during another paint, raises `draw.expired`. If a paint function raises, what it drew before the error stays, the clips it pushed are popped, and the error is raised from the call that ended the frame.

## Callbacks

Paint functions, input hooks and routes are kept only as long as CUI may call them: a paint function for the frame that registered it, an input hook until you replace it or close the context. CUI never receives a pointer into Titan memory that outlives the call it was given to; text passed to a callback (`InputEvent.text`) is a copy. See [callbacks](callbacks.md).
