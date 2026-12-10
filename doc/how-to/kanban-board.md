# Build a kanban board

Use `kanban.Board<|T|>` from [`cui.kanban`](../reference/cui-kanban.md) to manage columns (lanes) and draggable cards over your own Titan card type without tracking integer card ids or column indexes.

## Create a board, lanes, and cards

A `Board<|T|>` owns both its lanes and which lane holds each card. Add lanes with `Board:add_lane`—optionally passing a header dot color and a work-in-progress `limit`—and keep the returned `kanban.Lane<|T|>` handles to add or compare cards:

```titan module
local cui = import "cui"
local kanban = import "cui.kanban"

record Ticket
  const title: string
  const tag: string
end

record SprintBoard
  const board: kanban.Board<|Ticket|>
  const todo: kanban.Lane<|Ticket|>
  const doing: kanban.Lane<|Ticket|>
  const done: kanban.Lane<|Ticket|>
end

--- Initialize a three-lane kanban board with a WIP limit on the middle lane.
function make_board(): SprintBoard
  const b = kanban.Board<|Ticket|>()
  const todo = b:add_lane("To do", cui.COLOR_TEXT_MUTED)
  const doing = b:add_lane("In progress", cui.COLOR_ACCENT, 3)
  const done = b:add_lane("Done", cui.COLOR_SUCCESS)

  b:add(Ticket { title = "Ship 0.2.0 docs", tag = "docs" }, doing)
  b:add(Ticket { title = "Benchmark grid", tag = "perf" }, todo)
  b:add(Ticket { title = "Tag release", tag = "release" }, todo)
  return SprintBoard { board = b, todo = todo, doing = doing, done = done }
end
```

## Render cards and react to moves, clicks, and add buttons

Call `Board:show` with a card builder closure. Because the board is locked while `show` runs, note any removal or mutation requested by a button inside a card and apply it after `Board:show` returns. Drag-and-drop moves are already applied to the board before `Board:show` returns and reported in `ev.moved`:

```titan module
local cui = import "cui"
local controls = import "cui.controls"
local kanban = import "cui.kanban"
local layout = import "cui.layout"

record Ticket
  const title: string
  const tag: string
end

--- Render a board, handle inline archive clicks via note-then-apply, and log moves.
function draw_board(ui: cui.Context, board: kanban.Board<|Ticket|>): string
  local archive: Ticket? = nil
  const ev = board:show(ui, "sprint", function (u: cui.Context, ticket: Ticket)
    layout.column { ui = u, gap = 6.0, width = cui.FILL, body = function ()
      controls.text { ui = u, text = ticket.title }
      layout.row { ui = u, gap = 6.0, width = cui.FILL, body = function ()
        controls.badge { ui = u, text = ticket.tag, size = cui.SIZE_SM }
        if controls.button { ui = u, label = "Archive", size = cui.SIZE_SM } then
          archive = ticket
        end
      end }
    end }
  end, 180.0)

  if archive ~= nil then board:remove(archive) end

  const add_lane? = ev.add
  if add_lane ~= nil then
    board:add(Ticket { title = "New ticket", tag = "triage" }, add_lane)
  end

  const mv? = ev.moved
  if mv ~= nil then
    return mv.card.title .. " -> " .. mv.to.title .. " (#" .. mv.index .. ")"
  end
  const clicked? = ev.clicked
  if clicked ~= nil then
    return "Selected " .. clicked.title
  end
  return ""
end
```

## Inspect lanes and move cards programmatically

Read the lanes with `board:lanes()` and a lane's cards with `lane:cards()`—both return cached read-only snapshots (`const {T}`) that allocate nothing on unchanged frames. Look up a card's current lane with `board:lane_of(ticket)`, or move it with `board:move(ticket, target_lane, index)`. When moving within the same lane, `Board:move` removes the card first, so `index = 1` always puts it at the top. See [`cui.kanban` reference](../reference/cui-kanban.md) for all methods and error conditions.
