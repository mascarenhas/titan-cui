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

`draw.create_image` and `files.load_image` return an `Image` owned by one context's renderer. `image:close()` is deferred until nothing reads the frame that may draw it: for an offscreen context, until the next `begin_frame`, so repeated `render_rgba` calls still see it; for a window, until the frame has been presented. Closing the context or window discards pending images with it. Drawing a closed image raises `image.closed`; drawing an image in another context raises `image.context`.

## Drawing handles

The `DrawList` a paint function receives is valid only during that call. Keeping it and using it later, even during another paint, raises `draw.expired`. If a paint function raises, that canvas draws nothing for the frame and the error propagates.
