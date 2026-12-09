# `cui.devtools`

Inspectors, request bars, query builders, regex testers, flame graphs and traces.

Developer-tool components. The helpers without a Context (`cron_next`, `query_text`, `regex_search`, ...) are plain functions that allocate their temporaries on the Titan heap.

```titan signature
local devtools = import "cui.devtools"
```

This page is generated from CUI 1.5.0 (`gen/cui-api.json`, `gen/cui-abi.json`) by `tools/gen_cui_bindings.lua`. Every option is an optional named parameter; out-parameters come back as extra results after the C return value. Indexes are 1-based (0 = none) unless a parameter says otherwise.

Each function lists its *wrapper result allocations*: the Titan heap objects the binding creates for its results (returned arrays, strings and result records) and, for the functions without a `ui`, its temporary owned C arrays. They do not include CUI's own frame-arena and widget-state memory, the native storage of open scopes and callbacks, or what your callbacks allocate.

## Records

### `ApiParam`

Endpoints grouped by tag, each with its method, its path (parameters marked) and its summary; deprecated ones are struck through. A click opens an endpoint's parameters and a Try it button. A field filters by path or summary. Up and Down move, Enter opens.

```titan signature
record ApiParam
  name: string?
  in_: string?
  type_: string?
  required: boolean
  description: string?
end
```

C: `cui_api_param` (`include/cui/cui.h`)

### `ApiEndpoint`

C struct `devtools.ApiEndpoint`.

```titan signature
record ApiEndpoint
  method: string?
  path: string?
  summary: string?
  tag: string?
  deprecated: boolean
  params: {ApiParam}?
end
```

C: `cui_api_endpoint` (`include/cui/cui.h`)

### `ApiExplorerResult`

C struct `devtools.ApiExplorerResult`.

```titan signature
record ApiExplorerResult
  selected: integer
  try_it: integer
end
```

C: `cui_api_explorer_result` (`include/cui/cui.h`)

### `BlameCommit`

Source with who last changed each line: lines from one commit share one gutter entry with its author, age and hash, and a bar at the edge shades newer changes stronger. Hover a gutter entry for the commit's summary and to mark its lines; click it to get the commit. Only the lines in view are built. On a phone the gutter keeps only the shade and initials.

```titan signature
record BlameCommit
  hash: string?
  author: string?
  summary: string?
  time: integer?
end
```

C: `cui_blame_commit` (`include/cui/cui.h`)

### `BlameResult`

C struct `devtools.BlameResult`.

```titan signature
record BlameResult
  clicked: integer
  hovered: integer
end
```

C: `cui_blame_result` (`include/cui/cui.h`)

### `Commit`

Version history: the branch lanes drawn beside each commit, newest first, with its message, branch and tag names, author, date and short hash. Each commit names its parents by row (parents come later in the array), so merges and branches draw as lines between lanes. Only the rows in view are built. Up and Down move the selection; Enter or a double-click activates.

```titan signature
record Commit
  hash: string?
  message: string?
  author: string?
  date: string?
  refs: string?
  parent: {integer}?
end
```

C: `cui_commit` (`include/cui/cui.h`)

### `CommitGraphResult`

C struct `devtools.CommitGraphResult`.

```titan signature
record CommitGraphResult
  clicked: integer
  activated: integer
  hovered: integer
end
```

C: `cui_commit_graph_result` (`include/cui/cui.h`)

### `CoverageFile`

Test coverage by folder and file: the files' paths make the tree, each folder sums up what it holds, and folders fold. Line coverage shows as a bar colored by thresholds, with branches and functions beside it. Click a column's title to sort. Enter or a double-click activates a file. Narrow panels show lines only.

```titan signature
record CoverageFile
  path: string?
  lines: integer?
  lines_hit: integer?
  branches: integer?
  branches_hit: integer?
  functions: integer?
  functions_hit: integer?
end
```

C: `cui_coverage_file` (`include/cui/cui.h`)

### `CoverageResult`

C struct `devtools.CoverageResult`.

```titan signature
record CoverageResult
  activated: integer
  lines: float
end
```

C: `cui_coverage_result` (`include/cui/cui.h`)

### `Diagnostic`

C struct `devtools.Diagnostic`.

```titan signature
record Diagnostic
  severity: cui.Severity?
  message: string?
  file: string?
  line: integer?
  column: integer?
  source: string?
  code: string?
end
```

C: `cui_diagnostic` (`include/cui/cui.h`)

### `FeatureFlag`

C struct `devtools.FeatureFlag`.

```titan signature
record FeatureFlag
  key: string?
  description: string?
  on: {boolean}
  rollout: {integer}
end
```

C: `cui_feature_flag` (`include/cui/cui.h`)

### `FeatureFlagsResult`

C struct `devtools.FeatureFlagsResult`.

```titan signature
record FeatureFlagsResult
  flag: integer
  env: integer
end
```

C: `cui_feature_flags_result` (`include/cui/cui.h`)

### `GraphEdge`

C struct `devtools.GraphEdge`.

```titan signature
record GraphEdge
  from: integer
  to: integer
end
```

C: `cui_graph_edge` (`include/cui/cui.h`)

### `GraphNode`

Nodes and directed edges laid out in layers (each edge points to a later layer, cycles are broken), for build targets, packages, services or call graphs. The layout is computed when the graph changes. Wheel zooms, drag pans, click selects; hovering a node lights up what it depends on and what depends on it. F fits the graph.

```titan signature
record GraphNode
  label: string?
  detail: string?
  tone: cui.Tone?
end
```

C: `cui_graph_node` (`include/cui/cui.h`)

### `GraphResult`

C struct `devtools.GraphResult`.

```titan signature
record GraphResult
  clicked: integer
  activated: integer
  hovered: integer
end
```

C: `cui_graph_result` (`include/cui/cui.h`)

### `HistogramSeries`

Event counts over time, stacked by series (log levels, status classes), as above a log search. Drag across it to select a time range, click to clear. Hover a bar for its time and counts. Times are Unix seconds.

```titan signature
record HistogramSeries
  name: string?
  counts: {float}?
  tone: cui.Tone?
end
```

C: `cui_histogram_series` (`include/cui/cui.h`)

### `KeymapBinding`

A keyboard with your shortcuts on it: each bound key shows its action and the color of its category, for the modifiers chosen above it. Keys bound twice are marked as conflicts. Hover a key for every binding on it; click it to get the key (to rebind it). The keyboard keeps its own layout in a right-to-left interface and scales to the width it gets.

```titan signature
record KeymapBinding
  combo: cui.KeyCombo?
  action: string?
  category: integer
end
```

C: `cui_keymap_binding` (`include/cui/cui.h`)

### `KeymapResult`

C struct `devtools.KeymapResult`.

```titan signature
record KeymapResult
  clicked: cui.Key
  conflicts: integer
end
```

C: `cui_keymap_result` (`include/cui/cui.h`)

### `KvPair`

Rows of key = value pairs: HTTP headers, query parameters, environment variables. You own the array and it is edited in place. The checkbox turns a pair on or off, typing in the empty row at the end adds a pair, the x removes one. Secret values show as dots with an eye to reveal them. A key used twice, or one with a space, is marked. On a phone each key sits above its value. Returns true when anything changed.

```titan signature
record KvPair
  key: string
  value: string
  enabled: boolean
  secret: boolean
end
```

C: `cui_kv_pair` (`include/cui/cui.h`)

### `NetRequest`

HTTP requests as a table with a timing bar each: queued, DNS, connect, TLS, waiting for the first byte and downloading, on one time scale with the page's DOMContentLoaded and load lines. Hover a bar for the breakdown. Narrow panels drop the type and size columns. Only the rows in view are built. Up and Down move the selection.

```titan signature
record NetRequest
  name: string?
  method: string?
  status: integer?
  type_: string?
  size: float?
  start: float?
  timing: {float}?
end
```

C: `cui_net_request` (`include/cui/cui.h`)

### `PipelineJob`

C struct `devtools.PipelineJob`.

```titan signature
record PipelineJob
  name: string?
  stage: integer
  status: cui.JobStatus?
  duration: float?
  allow_failure: boolean
end
```

C: `cui_pipeline_job` (`include/cui/cui.h`)

### `PipelineResult`

C struct `devtools.PipelineResult`.

```titan signature
record PipelineResult
  clicked: integer
  hovered: integer
end
```

C: `cui_pipeline_result` (`include/cui/cui.h`)

### `ProblemsResult`

C struct `devtools.ProblemsResult`.

```titan signature
record ProblemsResult
  selected: integer
  activated: integer
  shown: integer
end
```

C: `cui_problems_result` (`include/cui/cui.h`)

### `QueryField`

C struct `devtools.QueryField`.

```titan signature
record QueryField
  name: string?
  type_: cui.QueryType?
  choices: {string}?
end
```

C: `cui_query_field` (`include/cui/cui.h`)

### `QueryNode`

C struct `devtools.QueryNode`.

```titan signature
record QueryNode
  depth: integer
  group: boolean
  any: boolean
  field: integer
  op_: integer
  value: string
end
```

C: `cui_query_node` (`include/cui/cui.h`)

### `RegexMatch`

C struct `devtools.RegexMatch`.

```titan signature
record RegexMatch
  start: integer
  end_: integer
  groups: integer
  group_start: {integer}
  group_end: {integer}
  group_name: {string}
end
```

C: `cui_regex_match` (`include/cui/cui.h`)

### `RegexTesterResult`

C struct `devtools.RegexTesterResult`.

```titan signature
record RegexTesterResult
  valid: boolean
  matches: integer
  error: string?
end
```

C: `cui_regex_tester_result` (`include/cui/cui.h`)

### `RequestBarResult`

C struct `devtools.RequestBarResult`.

```titan signature
record RequestBarResult
  send: boolean
  cancel: boolean
  changed: boolean
end
```

C: `cui_request_bar_result` (`include/cui/cui.h`)

### `ScheduleResult`

C struct `devtools.ScheduleResult`.

```titan signature
record ScheduleResult
  changed: boolean
  valid: boolean
  next: integer
end
```

C: `cui_schedule_result` (`include/cui/cui.h`)

### `StackFrame`

An exception and its call stack: the error's type and message, then each frame's function and position. Runs of library frames fold into one row. A frame with source opens to show the lines around it, the failing line marked; the first frame of your own code starts open. A button copies the whole trace as text.

```titan signature
record StackFrame
  function_: string?
  file: string?
  line: integer?
  column: integer?
  external: boolean
  source: {string}?
  source_first: integer?
end
```

C: `cui_stack_frame` (`include/cui/cui.h`)

### `StackTraceResult`

C struct `devtools.StackTraceResult`.

```titan signature
record StackTraceResult
  clicked: integer
end
```

C: `cui_stack_trace_result` (`include/cui/cui.h`)

### `TestExplorerResult`

C struct `devtools.TestExplorerResult`.

```titan signature
record TestExplorerResult
  selected: integer
  activated: integer
  run: integer
  run_all: boolean
  passed: integer
  failed: integer
  skipped: integer
  total: integer
end
```

C: `cui_test_explorer_result` (`include/cui/cui.h`)

### `TestItem`

Test results as a tree: suites fold, each test shows its status and time, and a failure shows its message under it. A suite's status sums up its tests. The toolbar runs everything, counts results and filters by status and by name. Hover a row for its run button. Only the rows in view are built. Up and Down move, Left and Right fold, Enter activates. Items are in tree order with their depth; the statuses are the pipeline's.

```titan signature
record TestItem
  name: string?
  depth: integer?
  status: cui.JobStatus?
  duration: float?
  message: string?
end
```

C: `cui_test_item` (`include/cui/cui.h`)

### `TimeHistogramResult`

C struct `devtools.TimeHistogramResult`.

```titan signature
record TimeHistogramResult
  selection_changed: boolean
  hovered: integer
end
```

C: `cui_time_histogram_result` (`include/cui/cui.h`)

### `TraceLink`

C struct `devtools.TraceLink`.

```titan signature
record TraceLink
  from: integer
  to: integer
  tone: cui.Tone?
  width: float?
  dashed: boolean
end
```

C: `cui_trace_link` (`include/cui/cui.h`)

### `TraceMarker`

C struct `devtools.TraceMarker`.

```titan signature
record TraceMarker
  name: string?
  time: float?
  tone: cui.Tone?
end
```

C: `cui_trace_marker` (`include/cui/cui.h`)

### `TraceResult`

C struct `devtools.TraceResult`.

```titan signature
record TraceResult
  selection_changed: boolean
  view_changed: boolean
  hovered: integer
  hovered_link: integer
end
```

C: `cui_trace_result` (`include/cui/cui.h`)

### `TraceSpan`

C struct `devtools.TraceSpan`.

```titan signature
record TraceSpan
  name: string?
  start: float
  end_: float
  track: integer
  depth: integer
  color_key: integer
end
```

C: `cui_trace_span` (`include/cui/cui.h`)

### `TraceTrack`

A tracing timeline: one lane per thread, process or service, each with its nested spans, on one time ruler, with markers (frames, GC pauses, deploys) drawn across every lane. Wheel scrolls the gutter or overflowing rows; the ruler, marker strip and a plot whose rows fit zoom at the pointer. Ctrl/Cmd plus vertical wheel zooms anywhere. Shift+wheel or sideways scroll pans time. Drag pans, click selects a span, Shift+drag measures a time range. A lane's name folds it. Keys: Left and Right step through the selected span's lane, + and - zoom, F fits, Esc clears. Spans must be sorted by track, depth and start (devtools.trace_sort), with no overlap within a depth of a track. Like the flame graph, only what is in view is visited.

```titan signature
record TraceTrack
  name: string?
  collapsed: boolean
end
```

C: `cui_trace_track` (`include/cui/cui.h`)

### `TraceView`

C struct `devtools.TraceView`.

```titan signature
record TraceView
  start: float
  end_: float
  scroll: float
  mark_start: float
  mark_end: float
end
```

C: `cui_trace_view` (`include/cui/cui.h`)

### `UptimeResult`

C struct `devtools.UptimeResult`.

```titan signature
record UptimeResult
  service: integer
  day: integer
end
```

C: `cui_uptime_result` (`include/cui/cui.h`)

### `UptimeService`

A status page: each service with its current state, its uptime over the period, and one bar per day colored by availability (gray without data). Hover a bar for its day and uptime. On a narrow panel only the most recent days that fit are shown.

```titan signature
record UptimeService
  name: string?
  days: {float}?
end
```

C: `cui_uptime_service` (`include/cui/cui.h`)

### `WaterfallResult`

C struct `devtools.WaterfallResult`.

```titan signature
record WaterfallResult
  clicked: integer
  activated: integer
  hovered: integer
end
```

C: `cui_waterfall_result` (`include/cui/cui.h`)

## Functions

### `api_explorer`

CUI component.

```titan signature
function api_explorer(ui: cui.Context, id: string, endpoints: {ApiEndpoint}, width: cui.Size?, height: float?,
                      selected: integer?, into: ApiExplorerResult?): (ApiExplorerResult, integer)
```

- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `height`: Height in points; 0 uses the component's own.
- `selected`: the selected endpoint or 0, kept by you; omitting it keeps it in the component; 1-based
- `into`: record to fill instead of a new one

Returns: what happened this frame (written into `into` when given); the updated `selected` (1-based, `0` for none); `0` when `selected` is omitted.

C: `cui_api_explorer_ex` (`cui.h`). Wrapper result allocations: a result record unless `into` is given.

### `blame`

CUI component.

```titan signature
function blame(ui: cui.Context, id: string, lines: {string}, line_commit: {integer}, commits: {BlameCommit},
               width: cui.Size?, height: float?, lang: string?, now: integer?, first_line: integer?,
               into: BlameResult?): BlameResult
```

- `line_commit`: 1-based, `0` for none
- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `height`: default 360
- `lang`: highlights the code, as the code block
- `now`: ages are counted to here; 0: the clock
- `first_line`: number of the first line, default 1
- `into`: record to fill instead of a new one

Returns: what happened this frame (written into `into` when given).

C: `cui_blame_ex` (`cui.h`). Wrapper result allocations: a result record unless `into` is given.

### `commit_graph`

CUI component.

```titan signature
function commit_graph(ui: cui.Context, id: string, commits: {Commit}, width: cui.Size?, height: float?,
                      selected: integer?, into: CommitGraphResult?): (CommitGraphResult, integer)
```

- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `height`: Height in points; 0 uses the component's own.
- `selected`: the selected row or 0, kept by you; omitting it keeps it in the component; 1-based
- `into`: record to fill instead of a new one

Returns: what happened this frame (written into `into` when given); the updated `selected` (1-based, `0` for none); `0` when `selected` is omitted.

C: `cui_commit_graph_ex` (`cui.h`). Wrapper result allocations: a result record unless `into` is given.

### `coverage`

CUI component.

```titan signature
function coverage(ui: cui.Context, id: string, files: {CoverageFile}, width: cui.Size?, height: float?, low: float?,
                  high: float?, plain: boolean, into: CoverageResult?): CoverageResult
```

- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `height`: Height in points; 0 uses the component's own.
- `low`: percent; default 50 and 80
- `high`: percent; default 50 and 80
- `plain`: no surface, border or rounded corners: the tree sits on what you draw behind it
- `into`: record to fill instead of a new one

Returns: what happened this frame (written into `into` when given).

C: `cui_coverage_ex` (`cui.h`). Wrapper result allocations: a result record unless `into` is given.

### `cron_describe`

Describes a cron expression in words, such as "Every weekday at 09:30".

```titan signature
function cron_describe(ui: cui.Context, cron: string): string?
```

Returns: an owned string, or `nil` if the expression is invalid.

C: `cui_cron_describe` (`cui.h`). Wrapper result allocations: the returned string.

### `cron_next`

The first time after `after` (Unix seconds) the expression matches, in the time zone that is utc_offset minutes east of UTC.

```titan signature
function cron_next(cron: string, after: integer, utc_offset: integer): integer?
```

Returns: `next`; nil on failure.

C: `cui_cron_next` (`cui.h`). Wrapper result allocations: its temporary owned C arrays.

### `feature_flags`

CUI component.

```titan signature
function feature_flags(ui: cui.Context, id: string, flags: {FeatureFlag}, envs: {string}, width: cui.Size?,
                       height: float?, into: FeatureFlagsResult?): FeatureFlagsResult
```

- `flags`: edited in place
- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `height`: default fits the flags
- `into`: record to fill instead of a new one

Returns: what happened this frame (written into `into` when given).

C: `cui_feature_flags_ex` (`cui.h`). Wrapper result allocations: a result record unless `into` is given.

### `graph_view`

CUI component.

```titan signature
function graph_view(ui: cui.Context, id: string, nodes: {GraphNode}, edges: {GraphEdge}, width: cui.Size?,
                    height: float?, top_down: boolean, selected: integer?, plain: boolean,
                    into: GraphResult?): (GraphResult, integer)
```

- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `height`: Height in points; 0 uses the component's own.
- `top_down`: layers stack from top to bottom instead of running side by side
- `selected`: the selected node or 0, kept by you; omitting it keeps it in the component; 1-based
- `plain`: no background or border: the graph sits on what you draw behind it
- `into`: record to fill instead of a new one

Returns: what happened this frame (written into `into` when given); the updated `selected` (1-based, `0` for none); `0` when `selected` is omitted.

C: `cui_graph_view_ex` (`cui.h`). Wrapper result allocations: a result record unless `into` is given.

### `http_method_name`

CUI component.

```titan signature
function http_method_name(method: integer): string?
```

C: `cui_http_method_name` (`cui.h`). Wrapper result allocations: its temporary owned C arrays, the returned string.

### `http_reason`

"Not Found"; "" when unknown

```titan signature
function http_reason(status: integer): string?
```

C: `cui_http_reason` (`cui.h`). Wrapper result allocations: its temporary owned C arrays, the returned string.

### `keymap`

CUI component.

```titan signature
function keymap(ui: cui.Context, id: string, bindings: {KeymapBinding}, width: cui.Size?, categories: {string}?,
                mods: integer?, mods_cell: cui.Int?, no_function_row: boolean,
                into: KeymapResult?): (KeymapResult, integer)
```

- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `categories`: names for the legend
- `mods`: the modifiers shown; omitted: kept for you; value form
- `mods_cell`: persistent `mods` (cell form)
- `no_function_row`: leaves out the row of function keys
- `into`: record to fill instead of a new one

Returns: what happened this frame (written into `into` when given); the updated `mods`; `0` when `mods` and `mods_cell` are omitted.

C: `cui_keymap_ex` (`cui.h`). Wrapper result allocations: a result record unless `into` is given.

### `kv_editor`

CUI component.

```titan signature
function kv_editor(ui: cui.Context, id: string, pairs: {KvPair}, capacity: integer, key_placeholder: string?,
                   value_placeholder: string?, no_toggles: boolean, no_secrets: boolean, read_only: boolean,
                   width: cui.Size?): boolean
```

- `pairs`: edited in place, at most `capacity` entries
- `key_placeholder`: default "Key"
- `value_placeholder`: default "Value"
- `no_toggles`: no checkboxes: every pair is on
- `no_secrets`: no eye button
- `read_only`: Shows the value but does not let it be edited.
- `width`: default fill

C: `cui_kv_editor_ex` (`cui.h`). Wrapper result allocations: none.

### `pipeline`

CUI component.

```titan signature
function pipeline(ui: cui.Context, id: string, stages: {string}, jobs: {PipelineJob}, width: cui.Size?,
                  selected: integer?, into: PipelineResult?): (PipelineResult, integer)
```

- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `selected`: job shown selected, set on a click; 1-based, `0` for none
- `into`: record to fill instead of a new one

Returns: what happened this frame (written into `into` when given); the updated `selected` (1-based, `0` for none); `0` when `selected` is omitted.

C: `cui_pipeline_ex` (`cui.h`). Wrapper result allocations: a result record unless `into` is given.

### `problems`

CUI component.

```titan signature
function problems(ui: cui.Context, id: string, diags: {Diagnostic}, width: cui.Size?, height: float?,
                  no_toolbar: boolean, into: ProblemsResult?): ProblemsResult
```

- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `height`: Height in points; 0 uses the component's own.
- `no_toolbar`: hides the severity toggles and the filter field above the list
- `into`: record to fill instead of a new one

Returns: what happened this frame (written into `into` when given).

C: `cui_problems_ex` (`cui.h`). Wrapper result allocations: a result record unless `into` is given.

### `query_builder`

Read-only and disabled builders preserve the input rules and count.

```titan signature
function query_builder(ui: cui.Context, id: string, fields: {QueryField}, nodes: {QueryNode}, capacity: integer,
                       width: cui.Size?, max_depth: integer?, read_only: boolean): boolean
```

- `nodes`: edited in place, at most `capacity` entries
- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `max_depth`: how deep groups may nest, default 3
- `read_only`: Shows the value but does not let it be edited.

C: `cui_query_builder_ex` (`cui.h`). Wrapper result allocations: none.

### `query_match`

values[i] is the record's value for field i, as text ("1", "true", "open").

```titan signature
function query_match(fields: {QueryField}, nodes: {QueryNode}, values: {string}): boolean
```

C: `cui_query_match` (`cui.h`). Wrapper result allocations: its temporary owned C arrays.

### `query_op_name`

the operators of a type: text "is", "is not", "contains", "does not contain", "starts with", "ends with"; number "=", "!=", ">", ">=", "<", "<="; choice "is", "is not"; bool "is true", "is false".

```titan signature
function query_op_name(type_: cui.QueryType, op_: integer): string?
```

C: `cui_query_op_name` (`cui.h`). Wrapper result allocations: its temporary owned C arrays, the returned string.

### `query_text`

CUI component.

```titan signature
function query_text(fields: {QueryField}, nodes: {QueryNode}, out: cui.TextBuffer): integer
```

- `out`: edited in place

C: `cui_query_text` (`cui.h`). Wrapper result allocations: its temporary owned C arrays.

### `regex_search`

CUI component.

```titan signature
function regex_search(pattern: string, flags: integer, text: string, from: integer): (integer, RegexMatch, string?)
```

C: `cui_regex_search` (`cui.h`). Wrapper result allocations: its temporary owned C arrays, the returned string.

### `regex_tester`

A pattern field with flags over a test text: every match is highlighted in the text and its groups in their own colors, and the list below shows each match with its groups.

```titan signature
function regex_tester(ui: cui.Context, id: string, pattern: cui.TextBuffer, text: cui.TextBuffer, width: cui.Size?,
                      height: float?, flags: integer?, flags_cell: cui.Int?,
                      into: RegexTesterResult?): (RegexTesterResult, integer)
```

- `pattern`: edited in place
- `text`: edited in place
- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `height`: of the test text, default 180
- `flags`: cui.REGEX_*; omitted: kept for you; value form
- `flags_cell`: persistent `flags` (cell form)
- `into`: record to fill instead of a new one

Returns: what happened this frame (written into `into` when given); the updated `flags`; `0` when `flags` and `flags_cell` are omitted.

C: `cui_regex_tester_ex` (`cui.h`). Wrapper result allocations: a result record unless `into` is given.

### `request_bar`

CUI component.

```titan signature
function request_bar(ui: cui.Context, id: string, url: cui.TextBuffer, method: integer?, method_cell: cui.Int?,
                     width: cui.Size?, loading: boolean, placeholder: string?,
                     into: RequestBarResult?): (RequestBarResult, integer)
```

- `url`: edited in place
- `method`: value form
- `method_cell`: persistent `method` (cell form)
- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `loading`: a request is in flight: the button reads Cancel and Enter does not send
- `placeholder`: Muted text shown while the field is empty.
- `into`: record to fill instead of a new one

Returns: what happened this frame (written into `into` when given); the updated `method`.

C: `cui_request_bar_ex` (`cui.h`). Wrapper result allocations: a result record unless `into` is given.

### `response_status`

CUI component.

```titan signature
function response_status(ui: cui.Context, status: integer, seconds: float, bytes: float)
```

C: `cui_response_status` (`cui.h`). Wrapper result allocations: none.

### `schedule_picker`

A cron schedule edited the friendly way: every N minutes, hourly at a minute, daily at a time, weekly on chosen days, monthly on a day, or a custom expression.

```titan signature
function schedule_picker(ui: cui.Context, id: string, cron: cui.TextBuffer, width: cui.Size?, now: integer?,
                         utc: boolean, next_count: integer?, into: ScheduleResult?): ScheduleResult
```

- `cron`: edited in place
- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `now`: the next runs are counted from here, Unix seconds; 0: the clock
- `utc`: times in UTC instead of local time
- `next_count`: runs listed, default 3, 0 hides them
- `into`: record to fill instead of a new one

Returns: what happened this frame (written into `into` when given).

C: `cui_schedule_picker_ex` (`cui.h`). Wrapper result allocations: a result record unless `into` is given.

### `stack_trace`

CUI component.

```titan signature
function stack_trace(ui: cui.Context, id: string, frames: {StackFrame}, width: cui.Size?, title: string?,
                     message: string?, lang: string?, into: StackTraceResult?): StackTraceResult
```

- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `title`: "TypeError"
- `message`: "Cannot read properties of undefined"
- `lang`: highlights the source, as the code block
- `into`: record to fill instead of a new one

Returns: what happened this frame (written into `into` when given).

C: `cui_stack_trace_ex` (`cui.h`). Wrapper result allocations: a result record unless `into` is given.

### `test_explorer`

CUI component.

```titan signature
function test_explorer(ui: cui.Context, id: string, items: {TestItem}, width: cui.Size?, height: float?,
                       into: TestExplorerResult?): TestExplorerResult
```

- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `height`: default 320
- `into`: record to fill instead of a new one

Returns: what happened this frame (written into `into` when given).

C: `cui_test_explorer_ex` (`cui.h`). Wrapper result allocations: a result record unless `into` is given.

### `time_histogram`

CUI component.

```titan signature
function time_histogram(ui: cui.Context, id: string, start: float, bucket_seconds: float, buckets: integer,
                        series: {HistogramSeries}, sel_start: float?, sel_start_cell: cui.Double?, sel_end: float?,
                        sel_end_cell: cui.Double?, width: cui.Size?, height: float?, utc: boolean,
                        into: TimeHistogramResult?): (TimeHistogramResult, float, float)
```

- `sel_start`: value form
- `sel_start_cell`: persistent `sel_start` (cell form)
- `sel_end`: value form
- `sel_end_cell`: persistent `sel_end` (cell form)
- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `height`: default 140
- `utc`: label times in UTC instead of local time
- `into`: record to fill instead of a new one

Returns: what happened this frame (written into `into` when given); the updated `sel_start`; the updated `sel_end`.

C: `cui_time_histogram_ex` (`cui.h`). Wrapper result allocations: a result record unless `into` is given.

### `trace_sort`

CUI component.

```titan signature
function trace_sort(spans: {TraceSpan})
```

- `spans`: edited in place

C: `cui_trace_sort` (`cui.h`). Wrapper result allocations: its temporary owned C arrays.

### `trace_span_rect`

Where a span was drawn in the latest frame, in points (zero size when out of view). `trace` is the view's id: `ui:last_id()` right after the call.

```titan signature
function trace_span_rect(ui: cui.Context, trace: integer, span: TraceSpan): cui.Rect
```

C: `cui_trace_span_rect` (`cui.h`). Wrapper result allocations: none.

### `trace_view`

CUI component.

```titan signature
function trace_view(ui: cui.Context, id: string, tracks: {TraceTrack}, spans: {TraceSpan}, view: TraceView,
                    selected: integer?, width: cui.Size?, height: float?, row_height: float?, markers: {TraceMarker}?,
                    links: {TraceLink}?, colors: {cui.Color}?, into: TraceResult?): (TraceResult, integer)
```

- `tracks`: edited in place
- `view`: updated in place
- `selected`: 1-based, `0` for none
- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `height`: default 320
- `row_height`: default 20
- `markers`: moments drawn as lines across every lane, named in a strip under the ruler
- `links`: dependencies drawn as curves between spans
- `colors`: span colors, as in `data.flame_graph`; omitted: the six series colors
- `into`: record to fill instead of a new one

Returns: what happened this frame (written into `into` when given); the updated `selected` (1-based, `0` for none).

C: `cui_trace_view_ex` (`cui.h`). Wrapper result allocations: a result record unless `into` is given.

### `uptime`

CUI component.

```titan signature
function uptime(ui: cui.Context, id: string, services: {UptimeService}, width: cui.Size?, last_day: cui.Date?,
                into: UptimeResult?): UptimeResult
```

- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `last_day`: the date of the last value, for the tooltips
- `into`: record to fill instead of a new one

Returns: what happened this frame (written into `into` when given).

C: `cui_uptime_ex` (`cui.h`). Wrapper result allocations: a result record unless `into` is given.

### `url_params`

returns the pairs written

```titan signature
function url_params(url: string, cap: integer): (integer, {KvPair})
```

- `cap`: capacity of `pairs`

C: `cui_url_params` (`cui.h`). Wrapper result allocations: its temporary owned C arrays, the returned array.

### `url_set_params`

enabled pairs; false when it did not fit

```titan signature
function url_set_params(url: cui.TextBuffer, pairs: {KvPair}): boolean
```

- `url`: edited in place

C: `cui_url_set_params` (`cui.h`). Wrapper result allocations: its temporary owned C arrays.

### `waterfall`

CUI component.

```titan signature
function waterfall(ui: cui.Context, id: string, requests: {NetRequest}, width: cui.Size?, height: float?,
                   selected: integer?, dom_loaded: float?, loaded: float?,
                   into: WaterfallResult?): (WaterfallResult, integer)
```

- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `height`: Height in points; 0 uses the component's own.
- `selected`: the selected request or 0, kept by you; omitting it keeps it in the component; 1-based
- `dom_loaded`: seconds; 0: no line
- `loaded`: seconds; 0: no line
- `into`: record to fill instead of a new one

Returns: what happened this frame (written into `into` when given); the updated `selected` (1-based, `0` for none); `0` when `selected` is omitted.

C: `cui_waterfall_ex` (`cui.h`). Wrapper result allocations: a result record unless `into` is given.
