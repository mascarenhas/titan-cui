# `cui.kanban` reference

A typed kanban board over [`cui.planning`](cui-planning.md). The `Board<|T|>` is the single owner of its lanes and cards (`T`, compared with `==`); no card id or column index appears in application code. Available on both native and browser targets.

For shared locking, identity, and snapshot rules, see [Model views](../explanation/model-views.md). For a walkthrough, see [Build a kanban board](../how-to/kanban-board.md).

```titan signature
local kanban = import "cui.kanban"
```

## Declarations

### `Lane`

```titan signature
record Lane<|T|>
  const title: string
  const dot: cui.Color?
  const limit: integer?
end
```

One column of a `Board<|T|>`. Instances are created only by `Board:add_lane` (there is no public constructor); cards in a lane change only through `Board` methods.

- `title`: Lane header title.
- `dot`: Optional color dot shown before `title`.
- `limit`: Optional work-in-progress limit (the count displays as `"3 / 5"` and turns red above the limit).

### `Lane:cards`

```titan signature
function Lane:cards(): const {T}
```

The lane's cards, top first, as a cached read-only snapshot (`const {T}`). Returns the same Array until the lane changes, allocating nothing per frame, and cannot be cast back to `{T}`. Complexity: O(1) once cached.

Returns: Read-only snapshot of cards.

### `Lane:count`

```titan signature
function Lane:count(): integer
```

Number of cards in this lane. Complexity: O(1).

Returns: Card count.

### `Move`

```titan signature
record Move<|T|>
  const card: T
  const from: Lane<|T|>
  const to: Lane<|T|>
  const index: integer
end
```

A drag-and-drop move completed by `Board:show`.

- `card`: Card that moved.
- `from`: Lane it left.
- `to`: Lane it now occupies (equal to `from` for a same-lane reorder).
- `index`: 1-based position in `to` after the move.

### `BoardEvents`

```titan signature
record BoardEvents<|T|>
  const moved: Move<|T|>?
  const clicked: T?
  const add: Lane<|T|>?
end
```

Events reported by one `Board:show` call for the current frame.

- `moved`: Card dropped this frame, including within its own lane. The board has already relocated the card before `Board:show` returns.
- `clicked`: Card clicked this frame.
- `add`: Lane whose `+` button was clicked this frame.

### `Board`

```titan signature
record Board<|T|>
end
```

A kanban board owning its lanes (in the order added) and cards (each distinct card belongs to at most one lane). While `Board:show` runs, every mutating method raises `cui.Error`.

### `Board.new`

```titan signature
function Board.new(): Board<|T|>
```

Create an empty board with no lanes.

Returns: An empty `Board<|T|>`.

### `Board:add_lane`

```titan signature
function Board:add_lane(title: string, dot: cui.Color?, limit: integer?): Lane<|T|>
```

Append a new lane to the board.

- `title`: Lane title.
- `dot`: Optional color dot shown before `title`.
- `limit`: Optional work-in-progress limit.

Returns: The new `Lane<|T|>` handle for `add`, `move`, and comparing against `Move` and `BoardEvents`.

Raises `cui.Error` (`kanban.Board:add_lane`) while the board is being shown.

### `Board:lanes`

```titan signature
function Board:lanes(): const {Lane<|T|>}
```

The board's lanes in order, as a cached read-only snapshot (`const {Lane<|T|>}`). Returns the same Array until another lane is added and cannot be cast back to `{Lane<|T|>}`. Complexity: O(1) once cached.

Returns: Read-only snapshot of lanes.

### `Board:add`

```titan signature
function Board:add(card: T, lane: Lane<|T|>, index: integer?)
```

Insert a new card into `lane` at 1-based position `index` (default at the end; values clamp to `1..lane:count() + 1`). Card ids are never reused over a board's lifetime, so a card added later can never inherit an in-flight drag from a removed card; `add` raises `cui.Error` before exceeding CUI's 32-bit signed id range (`2,147,483,648` total cards added to one board). Complexity: O(cards in lane).

- `card`: Distinct value not already on this board (not `nil` or `NaN`; `false` and `0` are valid).
- `lane`: Lane belonging to this board.
- `index`: Optional 1-based position.

Raises `cui.Error` (`kanban.Board:add`) before mutating if showing, if `lane` belongs to another board, if `card` is `nil`, `NaN`, or already on the board, or when the board's card id space is exhausted.

### `Board:remove`

```titan signature
function Board:remove(card: T): boolean
```

Remove `card` from its lane and forget its id immediately (if a drag of `card` was in progress, its drop is ignored). Complexity: O(cards in lane).

- `card`: Card to remove.

Returns: `true` if removed; `false` if `card` was not on this board.

Raises `cui.Error` (`kanban.Board:remove`) while the board is being shown.

### `Board:lane_of`

```titan signature
function Board:lane_of(card: T): Lane<|T|>?
```

The lane currently holding `card`, or `nil` if `card` is not on this board. Complexity: O(1).

- `card`: Card to look up.

Returns: Owning `Lane<|T|>` or `nil`.

### `Board:move`

```titan signature
function Board:move(card: T, to: Lane<|T|>, index: integer?): boolean
```

Move `card` to 1-based position `index` of lane `to` (default at the end). `card` is removed from its current lane first, so `index` counts `to` without `card` even when moving within the same lane, then clamps to `1..#to + 1`. Complexity: O(cards in `from` + cards in `to`).

- `card`: Card on this board.
- `to`: Destination lane belonging to this board.
- `index`: Optional 1-based destination position.

Returns: `true` if moved; `false` if `card` was not on this board.

Raises `cui.Error` (`kanban.Board:move`) if showing or if `to` belongs to another board.

### `Board:show`

```titan signature
function Board:show(ui: cui.Context, id: string, card: function (cui.Context, T), width: float?): BoardEvents<|T|>
```

Draw the board via `planning.kanban` and report this frame's events. Every lane and card is built inside managed closure scopes with the board locked; drops are decoded after the scope ends, relocating the dropped card before `show` returns and reporting it in `moved`. Drops naming a card removed before the drop are ignored.

- `ui`: Current frame's `cui.Context`.
- `id`: Widget id for the board.
- `card`: Builder called for every card on the board.
- `width`: Width of each lane in points (`nil` for CUI's default).

Returns: `BoardEvents<|T|>` for this frame.

Raises `cui.Error` (`kanban.Board:show`) if the board is already being shown.
