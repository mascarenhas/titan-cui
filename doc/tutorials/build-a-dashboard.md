# Build a dashboard

In this tutorial, you will build a telemetry dashboard based on `examples/async-dashboard`: a window with a sidebar, headline metrics, a live line chart, a sortable services table, an event log, and a command palette. Two background Tasks generate and decode samples on a timer and request redraws with `window:request_redraw()` only when they deliver samples. In embedded wake mode (Wayland, X11, and headless) a paused window stays idle; on Cocoa and Win32 the frame loop uses bounded waits.

The repository example splits this program into four modules (`telemetry`, `model`, `view`, `main`) so each part can be tested on its own. Append the blocks below to one `main.titan` file, then build and run it after adding `main` (natively and in the browser).

## 1. Import the modules and define the data

Start `main.titan` with the `cui.*` modules and the Titan standard library modules for Tasks, timers, JSON, and formatting. None of them needs `foreign import` or C headers:

```titan module name=dashboard
local async = import "async"
local cui = import "cui"
local app = import "cui.app"
local layout = import "cui.layout"
local controls = import "cui.controls"
local charts = import "cui.charts"
local data = import "cui.data"
local navigation = import "cui.navigation"
local overlay = import "cui.overlay"
local icons = import "cui.icons"
local json = import "json"
local math = import "math"
local reflect = import "reflect"
local strings = import "string"
local timer = import "timer"
```

Next, define the records that carry one tick of telemetry (`Sample` and `ServiceSample`), a deterministic seeded generator (`Source`) that stands in for a network stream, and a fixed-capacity ring buffer (`Model`) that holds the last 120 samples along with the selected sidebar section and table sort order:

```titan module name=dashboard
const SEED: integer = 2026
const INTERVAL_MS: integer = 500
const HISTORY: integer = 120

const COLUMN_NAME: integer = 1
const COLUMN_RPS: integer = 2
const COLUMN_P95: integer = 3
const COLUMN_ERRORS: integer = 4

const SECTION_OVERVIEW: integer = 1
const SECTION_SERVICES: integer = 2
const SECTION_EVENTS: integer = 3

local const MAX_EVENTS: integer = 50
local const SERVICES: {string} = { "gateway", "auth", "catalog", "orders", "search", "billing" }
local const BASE_RPS: {float} = { 1800.0, 900.0, 650.0, 240.0, 480.0, 90.0 }
local const BASE_P95: {float} = { 38.0, 22.0, 61.0, 120.0, 85.0, 140.0 }
local const SAMPLE_TYPE: reflect.Type = reflect.Type.is_named(reflect.NamedType("main.Sample"))

record ServiceSample
  const name: string
  const rps: integer
  const p95_ms: integer
  const errors: integer
end

record Sample
  const tick: integer
  const rps: integer
  const p95_ms: integer
  const error_bp: integer
  const cpu_pct: integer
  const services: {ServiceSample}
end

record Source
  local state: integer
  local tick: integer
end

function Source.new(seed: integer): Source
  return { state = seed ~= 0 and seed or 88172645463325252, tick = 0 }
end

local function Source:bits(): integer
  local x = self.state
  x = x ~ (x >> 12)
  x = x ~ (x << 25)
  x = x ~ (x >> 27)
  self.state = x
  return x * 0x2545F4914F6CDD1D
end

local function Source:uniform(): float
  return (self:bits() >> 11) * (1.0 / 9007199254740992.0)
end

local function round(v: float): integer
  return math.tointeger(math.floor(v + 0.5)) or 0
end

function Source:sample(): Sample
  self.tick = self.tick + 1
  const swell = 1.0 + 0.25 * math.sin(self.tick / 20.0)
  const burst = (self.tick % 37 == 0) and 1.8 or 1.0
  const services: {ServiceSample} = {}
  local rps, worst, failed = 0.0, 0.0, 0
  for i = 1, #SERVICES do
    const load = BASE_RPS[i] * swell * burst * (0.9 + 0.2 * self:uniform())
    const p95 = BASE_P95[i] * (0.85 + 0.3 * self:uniform()) * (burst > 1.0 and 1.6 or 1.0)
    const errors = math.tointeger(math.floor(load * 0.004 * self:uniform() * burst)) or 0
    services[i] = ServiceSample { name = SERVICES[i], rps = round(load), p95_ms = round(p95), errors = errors }
    rps = rps + load
    worst = math.max(worst, p95)
    failed = failed + errors
  end
  return Sample { tick = self.tick, rps = round(rps), p95_ms = round(worst), error_bp = round(10000.0 * failed / rps),
                  cpu_pct = round(35.0 * swell * burst + 10.0 * self:uniform()), services = services }
end

function Source:line(): string
  return json.encode(self:sample())
end

function decode_sample(line: string): Sample
  return json.decode(line, SAMPLE_TYPE)
end

record Kpis
  const rps: integer
  const p95_ms: integer
  const error_pct: float
  const cpu_pct: integer
  const rps_change: float
end

record Model
  const capacity: integer
  local const ring: {Sample}
  local head: integer
  local count: integer
  section: integer
  sort_column: integer
  sort_desc: boolean
  local const events: {string}
end

function Model.new(capacity: integer): Model
  return { capacity = capacity, ring = {}, head = 0, count = 0, section = SECTION_OVERVIEW,
           sort_column = COLUMN_RPS, sort_desc = true, events = {} }
end

function Model:size(): integer
  return self.count
end

function Model:at(i: integer): Sample
  const slot = (self.head - self.count + i - 1) % self.capacity + 1
  return self.ring[slot]
end

function Model:push(s: Sample)
  self.head = self.head % self.capacity + 1
  self.ring[self.head] = s
  if self.count < self.capacity then self.count = self.count + 1 end
  if self.count >= 2 and s.rps > 1.5 * self:at(self.count - 1).rps then
    local errors = 0
    for i = 1, #s.services do errors = errors + s.services[i].errors end
    const events = self.events
    if #events == MAX_EVENTS then
      for i = 1, MAX_EVENTS - 1 do events[i] = events[i + 1] end
      events[MAX_EVENTS] = nil
    end
    events[#events + 1] = "tick " .. s.tick .. ": traffic burst, " .. errors .. " failed requests"
  end
end

function Model:latest(): Sample?
  if self.count == 0 then return nil end
  return self.ring[self.head]
end

function Model:event_log(): const? { string }
  return self.events
end

function Model:kpis(): Kpis
  const s? = self:latest()
  if s == nil then return Kpis { rps = 0, p95_ms = 0, error_pct = 0.0, cpu_pct = 0, rps_change = 0.0 } end
  local change = 0.0
  if self.count >= 2 then
    const before = self:at(self.count - 1)
    change = 100.0 * (s.rps - before.rps) / before.rps
  end
  return Kpis { rps = s.rps, p95_ms = s.p95_ms, error_pct = s.error_bp / 100.0, cpu_pct = s.cpu_pct,
                rps_change = change }
end

function Model:rps_series(): {float}
  const out: {float} = {}
  for i = 1, self.count do out[i] = self:at(i).rps end
  return out
end

function Model:p95_series(): {float}
  const out: {float} = {}
  for i = 1, self.count do out[i] = self:at(i).p95_ms end
  return out
end

function Model:error_series(): {float}
  const out: {float} = {}
  for i = 1, self.count do out[i] = self:at(i).error_bp end
  return out
end

function Model:cpu_series(): {float}
  const out: {float} = {}
  for i = 1, self.count do out[i] = self:at(i).cpu_pct end
  return out
end

local function less(column: integer, a: ServiceSample, b: ServiceSample): boolean
  if column == COLUMN_NAME then return a.name < b.name end
  if column == COLUMN_P95 then return a.p95_ms < b.p95_ms end
  if column == COLUMN_ERRORS then
    if a.errors ~= b.errors then return a.errors < b.errors end
    return a.name < b.name
  end
  return a.rps < b.rps
end

function Model:rows(): {ServiceSample}
  const out: {ServiceSample} = {}
  const s? = self:latest()
  if s == nil then return out end
  for i = 1, #s.services do out[i] = s.services[i] end
  for i = 2, #out do
    const v = out[i]
    local j = i - 1
    while j >= 1 do
      local before = less(self.sort_column, v, out[j])
      if self.sort_desc then before = less(self.sort_column, out[j], v) end
      if not before then break end
      out[j + 1] = out[j]
      j = j - 1
    end
    out[j + 1] = v
  end
  return out
end
```

Notice that `Model` knows nothing about `cui`. `Model` logs a burst when requests/s rise by more than 50% from the previous sample; the seeded source generates a burst every 37 ticks, and `Model:rows()` sorts a copy of the latest tick's six services in memory.

## 2. Feed the model from background Tasks

A frame body must never wait on a timer or a channel (see [Frame loop and async](../explanation/frame-loop-and-async.md)). Instead, run a producer Task and a decoder Task joined by a bounded `async.channel`:

- The producer sleeps for `interval_ms`, encodes one JSON line, and sends it into the channel.
- The decoder receives each line, decodes it into a `Sample`, checks that its generation is still current, and calls `deliver(sample)`.
- `pause()` increments `generation`, cancels both Tasks, and closes the channel so unread lines are discarded at once. It never waits, so a button click inside a frame body can call it directly.
- `stop()` pauses and waits for every Task the feed started using `async.await_cleanup`, which finishes even if the owning Task is being cancelled.

```titan module name=dashboard
local type Job = async.Task<|integer, value|>

record Feed
  local const src: Source
  local const interval_ms: integer
  local const deliver: function (Sample)
  local generation: integer
  local running: boolean
  local close_channel: (function ())?
  local const tasks: {Job}
end

function Feed.new(src: Source, interval_ms: integer, deliver: function (Sample)): Feed
  return { src = src, interval_ms = interval_ms, deliver = deliver, generation = 0, running = false,
           close_channel = nil, tasks = {} }
end

function Feed:is_running(): boolean
  return self.running
end

local function Feed:prune()
  local kept = 0
  for i = 1, #self.tasks do
    const t = self.tasks[i]
    if not t:status():has_finished() then
      kept = kept + 1
      self.tasks[kept] = t
    end
  end
  for i = #self.tasks, kept + 1, -1 do self.tasks[i] = nil end
end

function Feed:start()
  if self.running then return end
  self:prune()
  self.generation = self.generation + 1
  self.running = true
  const gen = self.generation
  const send, receive, close = async.channel<|string|>(8)
  self.close_channel = close
  const src = self.src
  const ms = self.interval_ms
  self.tasks[#self.tasks + 1] = async.run<|integer, value|>(function (): integer
    while true do
      timer.sleep(ms)
      send(src:line())
    end
  end)
  self.tasks[#self.tasks + 1] = async.run<|integer, value|>(function (): integer
    while true do
      const sample = decode_sample(receive())
      if self.generation ~= gen then return 0 end
      self.deliver(sample)
    end
  end)
end

function Feed:pause()
  if not self.running then return end
  self.running = false
  self.generation = self.generation + 1
  for i = 1, #self.tasks do self.tasks[i]:cancel() end
  const close? = self.close_channel
  self.close_channel = nil
  if close ~= nil then close() end
end

local function settle(task: Job)
  if task:status():has_finished() then return end
  const _ = async.await_cleanup<|nil, nil|>(function (resolve: function (nil), _reject: function (nil),
                                                      _fatal: function (value, string))
    const remove = task:add_terminal_listener(function (_: async.TaskStatus<|integer, value|>) resolve(nil) end)
    if task:status():has_finished() then
      remove()
      resolve(nil)
    end
  end)
end

function Feed:stop()
  self:pause()
  for i = 1, #self.tasks do settle(self.tasks[i]) end
  self:prune()
end
```

The generation check rejects stale work and closing the channel discards unread lines. The next producer uses the same `Source`, so tick numbers continue from the last generated sample; discarded unread lines can leave a gap.

## 3. Lay out the window and add the command palette

Now describe one frame of the dashboard. The window has four regions built with `cui.layout`, `cui.navigation`, `cui.controls`, `cui.charts`, `cui.data`, and `cui.overlay`:

- A fixed-width sidebar (`cui.px(200.0)`) on the left with `navigation.nav_section` and `navigation.nav_item` (plus a badge showing the number of recorded bursts).
- A content column on the right showing a header with a `LIVE` / `PAUSED` badge and a **Pause** / **Resume** button, followed by the active section:
  - **Overview**: four `controls.metric` cards with inline sparklines and a `charts.line_chart` for requests per second.
  - **Services**: a `data.table` that updates a `data.TableSort` record; the view stores the new ordering and sorts a copy of the latest service rows.
  - **Events**: the recorded traffic bursts in monospace text.
- A bottom `navigation.status_bar` with the latest tick, buffer fill count, and feed state.
- An `overlay.command_palette` opened with `ui:shortcut(cui.MOD_PRIMARY, cui.KEY_K)` (Ctrl+K on Linux and Windows, Command+K on macOS).

```titan module name=dashboard
const THEME: cui.ThemeMode = cui.THEME_DARK
const ACCENT: cui.Accent = cui.ACCENT_GREEN

const COMMAND_OVERVIEW: integer = 1
const COMMAND_SERVICES: integer = 2
const COMMAND_EVENTS: integer = 3
const COMMAND_TOGGLE: integer = 4
const COMMAND_SORT_LATENCY: integer = 5

local const COMMANDS: {overlay.Command} = {
  overlay.Command { title = "Go to overview", icon = icons.LAYOUT_DASHBOARD, group = "Navigate" },
  overlay.Command { title = "Go to services", icon = icons.CHART_BAR, group = "Navigate" },
  overlay.Command { title = "Go to events", icon = icons.BELL, group = "Navigate" },
  overlay.Command { title = "Pause or resume telemetry", icon = icons.PAUSE, group = "Telemetry" },
  overlay.Command { title = "Sort services by latency", icon = icons.ARROW_DOWN, group = "Telemetry" },
}

local const COLUMNS: {data.TableColumn} = {
  data.TableColumn { title = "Service", sortable = true },
  data.TableColumn { title = "Requests/s", align = cui.TEXT_RIGHT, sortable = true, descending_first = true },
  data.TableColumn { title = "p95 (ms)", align = cui.TEXT_RIGHT, sortable = true, descending_first = true },
  data.TableColumn { title = "Errors", align = cui.TEXT_RIGHT, sortable = true, descending_first = true },
}

local const SECTIONS: {string} = { "Overview", "Services", "Events" }
local const SECTION_ICONS: {string} = { icons.LAYOUT_DASHBOARD, icons.CHART_BAR, icons.BELL }

record Screen
  const m: Model
  feed: Feed?
  palette_open: boolean
  const sort: data.TableSort
end

function Screen.new(m: Model, feed: Feed?): Screen
  return { m = m, feed = feed, palette_open = false,
           sort = data.TableSort { column = m.sort_column, descending = m.sort_desc } }
end

local function Screen:is_live(): boolean
  const f? = self.feed
  return f ~= nil and f:is_running()
end

local function Screen:toggle()
  const f? = self.feed
  if f == nil then return end
  if f:is_running() then f:pause() else f:start() end
end

local function Screen:sidebar(ui: cui.Context)
  const m = self.m
  const log = m:event_log()
  layout.column { ui = ui, width = cui.px(200.0), height = cui.FILL, pad = 12.0, gap = 2.0, bg = cui.COLOR_SURFACE,
    body = function ()
      navigation.nav_section(ui, "MONITOR")
      for i = 1, #SECTIONS do
        local badge: string? = nil
        if i == SECTION_EVENTS and #log > 0 then badge = strings.format("%d", #log) end
        if navigation.nav_item { ui = ui, label = SECTIONS[i], icon = SECTION_ICONS[i], badge = badge,
                                 selected = m.section == i } then
          m.section = i
        end
      end
    end }
end

local function Screen:header(ui: cui.Context, title: string)
  layout.row { ui = ui, width = cui.FILL, gap = 12.0, align = cui.ALIGN_CENTER, body = function ()
    controls.heading(ui, title, 2)
    if self:is_live() then
      controls.badge { ui = ui, text = "LIVE", tone = cui.TONE_SUCCESS, dot = true }
    else
      controls.badge { ui = ui, text = "PAUSED", tone = cui.TONE_NEUTRAL, dot = true }
    end
    layout.spacer(ui)
    controls.muted(ui, "Commands: Ctrl+K (Command+K on a Mac)")
    if self.feed ~= nil then
      const playing = self:is_live()
      if controls.button { ui = ui, label = playing and "Pause" or "Resume", icon = playing and icons.PAUSE or icons.PLAY,
                           variant = cui.BUTTON_SECONDARY } then
        self:toggle()
      end
    end
  end }
end

local function Screen:overview(ui: cui.Context)
  const m = self.m
  const k = m:kpis()
  const rps = m:rps_series()
  self:header(ui, "Overview")
  layout.row { ui = ui, width = cui.FILL, gap = 12.0, body = function ()
    controls.metric { ui = ui, label = "Requests/s", value = strings.format("%d", k.rps), delta = k.rps_change,
                      spark = rps, width = cui.FILL }
    controls.metric { ui = ui, label = "p95 latency", value = strings.format("%d ms", k.p95_ms),
                      spark = m:p95_series(), width = cui.FILL, lower_is_better = true }
    controls.metric { ui = ui, label = "Errors", value = strings.format("%.2f%%", k.error_pct),
                      spark = m:error_series(), width = cui.FILL, lower_is_better = true }
    controls.metric { ui = ui, label = "Fleet CPU", value = strings.format("%d%%", k.cpu_pct), spark = m:cpu_series(),
                      width = cui.FILL }
  end }
  charts.line_chart { ui = ui, id = "rps", series = { charts.Series { name = "Requests/s", values = rps } },
                      width = cui.FILL, height = 260.0, area = true, smooth = true, no_legend = true, format = "%.0f" }
end

local function Screen:services(ui: cui.Context)
  const m = self.m
  self:header(ui, "Services")
  data.table { ui = ui, id = "services", columns = COLUMNS, sort = self.sort, striped = true, body = function ()
    m.sort_column, m.sort_desc = self.sort.column, self.sort.descending
    const rows = m:rows()
    for i = 1, #rows do
      const r = rows[i]
      data.table_row(ui, false)
      data.table_cell_text(ui, r.name)
      data.table_cell_text(ui, strings.format("%d", r.rps))
      data.table_cell_text(ui, strings.format("%d", r.p95_ms))
      data.table_cell_text(ui, strings.format("%d", r.errors))
    end
  end }
end

local function Screen:events(ui: cui.Context)
  self:header(ui, "Events")
  const log = self.m:event_log()
  if #log == 0 then
    controls.muted(ui, "No bursts yet: they come every 37 ticks.")
  end
  for i = #log, 1, -1 do controls.text { ui = ui, text = log[i], font = cui.FONT_MONO, size = 13.0 } end
end

local function Screen:status(ui: cui.Context)
  const m = self.m
  const latest? = m:latest()
  navigation.status_bar { ui = ui, id = "status", body = function ()
    if latest ~= nil then
      navigation.status_bar_text { ui = ui, text = strings.format("tick %d", latest.tick), icon = icons.CLOCK }
    end
    navigation.status_bar_text { ui = ui, text = strings.format("%d of %d samples", m:size(), m.capacity) }
    navigation.status_bar_spacer(ui)
    const running = self:is_live()
    navigation.status_bar_text { ui = ui, text = running and "telemetry: live" or "telemetry: paused",
                                 tone = running and cui.TONE_SUCCESS or cui.TONE_NEUTRAL }
  end }
end

local function Screen:run_command(chosen: integer)
  const m = self.m
  if chosen == COMMAND_OVERVIEW then m.section = SECTION_OVERVIEW
  elseif chosen == COMMAND_SERVICES then m.section = SECTION_SERVICES
  elseif chosen == COMMAND_EVENTS then m.section = SECTION_EVENTS
  elseif chosen == COMMAND_TOGGLE then self:toggle()
  elseif chosen == COMMAND_SORT_LATENCY then
    m.section = SECTION_SERVICES
    m.sort_column, m.sort_desc = COLUMN_P95, true
    self.sort.column, self.sort.descending = COLUMN_P95, true
  end
end

function Screen:build(ui: cui.Context)
  const m = self.m
  if ui:shortcut(cui.MOD_PRIMARY, cui.KEY_K) then self.palette_open = true end
  layout.column { ui = ui, width = cui.FILL, height = cui.FILL, bg = cui.COLOR_BACKGROUND, body = function ()
    layout.row { ui = ui, width = cui.FILL, height = cui.FILL, body = function ()
      self:sidebar(ui)
      layout.column { ui = ui, width = cui.FILL, height = cui.FILL, pad = 20.0, gap = 16.0, body = function ()
        if m.section == SECTION_SERVICES then self:services(ui)
        elseif m.section == SECTION_EVENTS then self:events(ui)
        else self:overview(ui) end
      end }
    end }
    self:status(ui)
  end }
  const chosen, open = overlay.command_palette { ui = ui, commands = COMMANDS, open = self.palette_open }
  self.palette_open = open
  if chosen > 0 then self:run_command(chosen) end
end
```

Notice how `data.table` updates `s.sort` in place when a user clicks a column header, and `overlay.command_palette` returns `(chosen, open)` where `chosen` is a 1-based index into `COMMANDS` (`0` when nothing was picked).

## 4. Wire `main` and shut down in reverse order

In `main`, create the window first, register `defer window:close()`, create the feed whose callback pushes each sample and calls `window:request_redraw()`, and register `defer feed:stop()` after `defer window:close()`.

Because `defer` statements run in reverse order, `feed:stop()` always finishes cancelling and joining both Tasks before `window:close()` destroys the window. Supporting a `--snapshot` flag pre-fills 120 samples without starting Tasks, which is handy for deterministic screenshots:

```titan module name=dashboard
local function snapshot_model(): Model
  const m = Model(HISTORY)
  const src = Source(SEED)
  for _ = 1, HISTORY do m:push(src:sample()) end
  return m
end

local function has(args: {string}, flag: string): boolean
  for i = 1, #args do
    if args[i] == flag then return true end
  end
  return false
end

function main(args: {string}): integer
  const snapshot = has(args, "--snapshot")
  const m = snapshot and snapshot_model() or Model(HISTORY)
  const window = app.create { title = "Async dashboard", width = 1100, height = 720, theme = THEME, accent = ACCENT }
  defer window:close()
  if snapshot then
    const s = Screen(m, nil)
    window:run(function (ui: cui.Context) s:build(ui) end)
    return 0
  end
  const feed = Feed(Source(SEED), INTERVAL_MS, function (sample: Sample)
    m:push(sample)
    if not window:is_closed() then window:request_redraw() end
  end)
  defer feed:stop()
  feed:start()
  const s = Screen(m, feed)
  window:run(function (ui: cui.Context) s:build(ui) end)
  return 0
end
```

## 5. Build and run natively and in the browser

Build and run the native window:

```sh
titanc -o build --exe build/async-dashboard main
./build/async-dashboard
```

Watch the status bar tick every 500 ms and the **Requests/s** line chart fill in. Press **Ctrl+K** (or **Command+K** on macOS), type `latency`, and press **Enter** to jump to the **Services** table sorted by p95 latency. Click **Pause** to stop the feed; click **Resume** to pick up again.

To build the exact same sources for a web page (with `titan-cui-browser` installed; see [Build and host a browser app](../how-to/browser.md)):

```sh
titanc -T browser -o out --exe out/async-dashboard.mjs main
cp -r "$(titanc --print-root)/lib/titan-browser/0.6/cui" out/
cp examples/web/async-dashboard/index.html out/
```

Serve `out/` over HTTP(S) so the page's relative imports (`./async-dashboard.mjs` and `./cui/...`) resolve. Passing `?snapshot` in the URL forwards `--snapshot` to `main`.

## 6. Test the dashboard

`examples/async-dashboard/tests/` splits verification into five focused suites:

- `telemetry_test.titan` checks that seed `2026` produces identical JSON lines and round-trips through `decode`.
- `model_test.titan` checks ring wrap-around, burst logging, KPI deltas, and column sorting.
- `lifecycle_test.titan` checks pause/resume/stop with a full channel, an empty channel, and a cancelled owning Task.
- `view_test.titan` drives the view on `cui.Context.offscreen`, clicking the sidebar, clicking a sortable table header twice to flip direction, and opening the command palette with `cui.MOD_PRIMARY` + `cui.KEY_K`.
- `idle_test.titan` opens a hidden `app.App`, lets three frames settle, and checks that in `"embedded"` wake mode a paused dashboard takes zero frames over 2 s and a live dashboard draws at least once per sample without continuously rendering (on Cocoa and Win32 the frame loop uses bounded waits and reports counts instead).

Here is a smaller version of the example's command-palette test, using an offscreen context without opening a window:

```titan module
local cui = import "cui"
local overlay = import "cui.overlay"
local test = import "test"

function test_palette_shortcut(_: test.Context)
  const ui = cui.Context.offscreen(800, 480, 1.0, cui.THEME_DARK, cui.ACCENT_GREEN)
  defer ui:close()
  const commands: {overlay.Command} = {
    overlay.Command { title = "Sort services by latency", group = "Telemetry" },
  }
  local palette_open = false
  local picked = 0
  const body = function (u: cui.Context)
    if u:shortcut(cui.MOD_PRIMARY, cui.KEY_K) then palette_open = true end
    const chosen, open = overlay.command_palette { ui = u, commands = commands, open = palette_open }
    palette_open = open
    if chosen > 0 then picked = chosen end
  end
  for _ = 1, 2 do ui:frame(body, 1.0 / 60.0) end
  ui:input_key(cui.KEY_K, true, cui.MOD_PRIMARY)
  ui:frame(body, 1.0 / 60.0)
  ui:input_key(cui.KEY_K, false, cui.MOD_PRIMARY)
  ui:input_key(cui.KEY_NONE, false, 0)
  for _ = 1, 3 do ui:frame(body, 1.0 / 60.0) end
  test.assert(palette_open, "primary+K opened the palette")
  ui:input_text("latency")
  for _ = 1, 2 do ui:frame(body, 1.0 / 60.0) end
  ui:input_key(cui.KEY_ENTER, true)
  ui:frame(body, 1.0 / 60.0)
  ui:input_key(cui.KEY_ENTER, false)
  for _ = 1, 3 do ui:frame(body, 1.0 / 60.0) end
  test.assert(not palette_open and picked == 1, "typed command ran and closed the palette")
end
```

Send a `ui:input_key(cui.KEY_NONE, false, 0)` event after releasing `K` to model releasing the primary modifier without pressing another key, so `ui:input_text("latency")` arrives without the primary modifier held. See [Test offscreen](../how-to/test-offscreen.md) for running test executables natively and in the browser.
