# Persist with SQLite

`examples/todo-cui` stores its list in a SQLite file with `titan.sqlite3`. The pattern generalizes to any slow or fallible work an interface must not wait for.

## The rule: the frame body never waits

`titan.sqlite3` runs every statement on a worker thread and suspends the calling Task. A frame body that waits would stall the interface (and, in the browser, the page). So the view never touches the database: it updates its model at once and hands an immutable intent to a writer service.

## The writer service

`examples/todo-cui/writer.titan`:

```titan
union Op
  insert(id: integer, title: string)
  set_done(id: integer, done: boolean)
  remove(id: integer)
  remove_done()
end

function start(db: store.Store, max_pending: integer?): Writer
function Writer:submit(op: Op): boolean     -- never waits
function Writer:failure(): string?
function Writer:dropped(): integer
function Writer:stop(): async.TaskStatus<|integer, value|>
```

- `submit` appends to an in-memory queue and wakes the writer Task with a `ResumeToken` when it is parked. It never suspends, so it is safe inside a frame body.
- The writer Task applies intents in order. The first SQLite error is latched in `failure()`; later intents are skipped and later submissions refused, and the view shows an alert.
- A full queue is a different condition: `submit` returns `false` and `dropped()` counts the refusal, but intents already accepted still reach the disk.
- `stop()` waits for the writer with a terminal listener and `async.await_cleanup`, which is not interrupted by cancellation. Call it from a `defer`, so the database is closed only after the writer has retired, even when the owning Task is being cancelled.

## Wiring it into `main`

```titan
function main(args: {string}): integer
  const db = store.open(db_path(args))  -- main is a Task: waiting is fine here
  defer db:close()                      -- runs last
  const items = db:load()
  const out = writer.start(db)
  defer out:stop()                      -- every exit path, before db:close()
  const model = view.new_model(items, out)
  const window = app.create { title = "Todo", width = 520, height = 640 }
  defer window:close()
  window:run(function (ui: cui.Context) view.build(ui, model) end)
  ...
end
```

The writer holds no libuv handle while it waits, so an idle app sleeps; a submitted intent makes the writer ready and the next `frame()` lets it run (see [frame loop and async](../explanation/frame-loop-and-async.md)).

## Testing it

`examples/todo-cui/tests/` covers restart persistence (close and reopen the same file), edits typed into the UI reaching the disk, cancelling the owning Task while a write is in flight, queue pressure, and a database failure. All tests use real files from `fs.tmpname()`, never `:memory:`.
