# Callbacks

Some CUI functions call back into your program while they run: a `draw.canvas` paint function, an input hook installed with `Context:set_input_hook`, a route passed to `Context:dispatch_input`. In titan-cui these are ordinary Titan functions, closures included. This page explains when they run, what they may do, and how their errors reach you.

## When they run

A callback runs synchronously, inside the titan-cui call that triggers it:

| Callback | Runs inside |
|---|---|
| `draw.canvas` paint | the end of the frame: `Context:end_frame()` / `Context:frame()`, `app:frame()` (present), `app:screenshot()`, `Hud:end_frame()` |
| input hook | `Context:input_*`, and `app:frame()` while it delivers window input |
| `dispatch_input` route | `Context:dispatch_input` |
| component callbacks (axis labels, tree-table labels and drop checks, file lists) | the call that builds the component, its `end_*` call, or the end of the frame when CUI paints it |
| helper comparison (for example a tree sort's `cmp`) | the helper call itself |

Paint functions run after layout, so the `DrawList` and the size they receive describe the canvas's final rectangle in that same frame, including the first frame and the frame after a resize.

A callback never runs while a Task is suspended. In particular, while `app:frame()` waits for input inside the async scheduler, nothing calls back; input is delivered, and hooks run, after the wait ends.

## What they may do

Inside a callback you may read and change your own state, call queries (`ui:time()`, `ui:frame_count()`, sizes), call `request_redraw`, and use the `DrawList` you were given. You may not:

- build widgets, begin or end a frame, close the context, or create images on that context: these raise `callback.reentry`;
- deliver input (`input_*`): `input.reentry`;
- change the input hook from inside a hook or route: `input.hook`;
- call `app:frame()`, `app:screenshot()`, `app:close()` or `app:file_dialog()`: `callback.reentry`;
- suspend the Task: Titan raises, because a callback runs inside a C call that cannot be suspended.

Window methods that do not frame (`set_title`, `request_redraw`, `quit`) work inside callbacks.

A paint function may frame a *different* offscreen `Context` (for example to render a thumbnail); callbacks of that context go to that context, and callbacks of the outer one keep going to the outer one.

Callbacks that receive an index get it 1-based, for these node positions: a tree table's `label(node)` and `can_drop(target, where)`, and a tree sort's `cmp(a, b)`, see node 1 for C's node 0. Touch fingers are 1-based too.

## Helper callbacks

Helpers are CUI functions that take no `Context` (a tree sort, for example). Their callbacks are stricter, because no frame owns them: inside one, widget calls, frame transitions, and nested helper calls raise `callback.reentry`, and input delivery (`input_*`) raises `input.reentry`, on *any* `Context` the closure captured. Queries still work. The helper's C call completes, its results are copied back, then the first error is raised with its original value and traceback. `data.tree_sort` skips writing back its array if its length or element identities differ after the C call. A comparison error takes precedence over that borrow violation.

## Errors

If a callback raises, CUI's call still completes: the frame ends, the input is consumed or not, the window presents. The error is then raised from the titan-cui call that ran the callback, with its original value and traceback (`raise nil` arrives as `"<no error object>"`, `raise false` as `false`). After the first failure, later callbacks of the same call are refused with a neutral answer, so no more of your code runs before the error reaches you; the next call runs callbacks normally. A paint function that raises leaves what it drew before the error; any clip rectangles it pushed are popped.

For a scoped component (`begin_*`/`end_*`, or its closure form), a failed `begin_*` callback is re-raised by `begin_*`; titan-cui calls CUI's end itself only if CUI opened the scope: do not call `end_*` then. An `end_*` callback failure is raised after C end and eligible output write-back. It takes precedence over a changed borrow, but that array is not written back. With the closure form, an error from the body propagates unchanged: the scopes the body left open are ended without write-back, and callback errors of that cleanup are dropped.

## Refused callbacks

A callback can be refused instead of run: when the C library calls it at a time titan-cui did not expect (for example data kept from an earlier frame), or when Titan's limit of nested callbacks is exhausted. CUI then receives a neutral answer (an empty label, an unconsumed event, nothing drawn), and the titan-cui call raises `cui.Error` with operation `callback.refused`.

## Cost

Without an input hook, the wrapper allocates no `cui.InputEvent` record. With a hook, each event allocates one `cui.InputEvent` (its `text` is a copy that stays valid). A paint function costs one closure registration per canvas per frame.
