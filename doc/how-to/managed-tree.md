# Build a managed tree with drag-and-drop and lazy loading

Use `views.Tree<|T|>` from [`cui.views`](../reference/cui-views.md) when you need a tree table over your own Titan values with drag-and-drop, sorting, context menus, or on-demand loading. You never manage node indexes, flat `TreeNode` arrays, or loading bitmasks.

## Build a tree from your own values

Create an empty tree with `views.Tree<|T|>()` and populate it with `add` and `add_branch`, or import an existing hierarchy in one pass with `views.tree_of`. Define typed `views.Column<|T|>` descriptors once and reuse them every frame; column 1 must provide `text` for item labels and type-ahead search:

```titan module
local cui = import "cui"
local icons = import "cui.icons"
local views = import "cui.views"

union Entry
  folder(name: string)
  file(name: string, bytes: integer)
end

local function entry_name(e: Entry): string
  case e
  when folder(name) then return name
  when file(name, _) then return name
  end
end

local function entry_size(e: Entry): string
  case e
  when folder(_) then return ""
  when file(_, bytes) then return bytes .. " B"
  end
end

--- Build a small project tree and its column descriptors.
function make_project_tree(): (views.Tree<|Entry|>, {views.Column<|Entry|>})
  const tree = views.Tree<|Entry|>()
  const src = Entry.folder("src")
  tree:add(Entry.file("README.md", 420))
  tree:add_branch(src)
  tree:add(Entry.file("main.titan", 1840), src)
  tree:set_open(src, true)

  const name_col = views.Column<|Entry|> {
    title = "Name",
    width = 220.0,
    text = entry_name,
    icon = function (e: Entry): string
      if not tree:is_branch(e) then return icons.FILE end
      return tree:is_open(e) and icons.FOLDER_OPEN or icons.FOLDER
    end,
    less = function (a: Entry, b: Entry): boolean
      return entry_name(a) < entry_name(b)
    end,
  }
  const size_col = views.Column<|Entry|> {
    title = "Size",
    width = 96.0,
    align = cui.TEXT_RIGHT,
    text = entry_size,
  }
  return tree, { name_col, size_col }
end
```

## Handle clicks, drops, and context menus

Call `Tree:show` inside your frame body and inspect the returned `TreeEvents<|T|>` after it returns. Always test optional event fields against `nil` before `case`, and add an `else` arm when matching `views.Drop<|T|>` from the compiled provider.

To filter drops, pass `can_drop`; to delete or modify items from a right-click `menu`, note the target in a local variable and mutate the tree after `Tree:show` returns (the tree is locked while `show` runs):

```titan module
local cui = import "cui"
local overlay = import "cui.overlay"
local views = import "cui.views"

record Node
  const name: string
  const is_dir: boolean
end

--- Draw a draggable tree with a drop filter and a context menu.
function show_tree(ui: cui.Context, tree: views.Tree<|Node|>, cols: const? {views.Column<|Node|>}): (Node?, string)
  local to_remove: Node? = nil
  const ev = tree:show {
    ui = ui,
    id = "files",
    columns = cols,
    height = cui.FILL,
    guides = true,
    draggable = true,
    can_drop = function (place: views.Drop<|Node|>): boolean
      case place
      when inside(target) then return target.is_dir
      when before(_) then return true
      when after(_) then return true
      else return false
      end
    end,
    menu = function (u: cui.Context, item: Node)
      if overlay.menu_item(u, "Remove " .. item.name) then
        to_remove = item
      end
    end,
  }
  if to_remove ~= nil then tree:remove(to_remove) end

  local note = ""
  const moved? = ev.moved
  if moved ~= nil then
    note = "Moved " .. #moved.items .. " item(s)"
  end
  const picked? = ev.activated or ev.clicked or ev.cursor_moved
  return picked, note
end
```

`ev.clicked` fires even when the user clicks the row that already holds the keyboard cursor, while `ev.cursor_moved` fires only when user input moves the cursor to a different item (programmatic `set_open` and `set_cursor` never emit `cursor_moved`, and `reveal` scrolls the target into view even before the first `show`). Drops already update the tree and open the destination branch before `Tree:show` returns.

## Load branches lazily

Construct a lazy tree with `views.lazy_tree(roots, is_branch, load)`. When the user or `Tree:set_open` opens an unloaded branch, `Tree:show` calls `load(request)` after the table scope ends.

- **Synchronous loading:** return `{T}` directly from `load` (do not call `request:finish` inside `load`, because the tree is locked until `show` returns).
- **Asynchronous loading:** return `nil` from `load`, keep the `views.Load<|T|>` handle, and call `request:finish(children)` (or `request:abort()` on failure) from a later frame or background Task callback, then call `window:request_redraw()`.

```titan module
local cui = import "cui"
local views = import "cui.views"

record DirItem
  const path: string
  const folder: boolean
end

record AsyncState
  const tree: views.Tree<|DirItem|>
  const pending: {views.Load<|DirItem|>}
end

--- Create a lazy tree that queues load requests for an external worker.
function make_lazy(roots: const? {DirItem}): AsyncState
  const pending: {views.Load<|DirItem|>} = {}
  const tree = views.lazy_tree<|DirItem|>(
    roots,
    function (item: DirItem): boolean return item.folder end,
    function (req: views.Load<|DirItem|>): {DirItem}?
      pending[#pending + 1] = req
      return nil
    end
  )
  return AsyncState { tree = tree, pending = pending }
end

--- Finish or abort queued requests once background I/O completes.
function deliver(req: views.Load<|DirItem|>, kids: {DirItem}?)
  if not req:is_current() then return end
  if kids ~= nil then
    req:finish(kids)
  else
    req:abort()
  end
end

--- Force a branch to reload the next time the user opens it.
function refresh_branch(ui: cui.Context, tree: views.Tree<|DirItem|>, branch: DirItem)
  tree:unload(branch)
  tree:set_open(branch, true)
  ui:request_redraw()
end
```

If a branch is removed, unloaded, or populated via `Tree:set_children` while a request is in flight, `req:is_current()` becomes `false` and `req:finish` / `req:abort` safely return `false` without changing the tree. See [`cui.views` reference](../reference/cui-views.md) for full details and [Model views](../explanation/model-views.md) for the lazy state transition rules.
