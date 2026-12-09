# `cui.ai`

Chat messages, composers, reasoning traces, tool calls and model pickers.

Components for AI interfaces.

```titan signature
local ai = import "cui.ai"
```

This page is generated from CUI 1.5.0 (`gen/cui-api.json`, `gen/cui-abi.json`) by `tools/gen_cui_bindings.lua`. Every option is an optional named parameter; out-parameters come back as extra results after the C return value. Indexes are 1-based (0 = none) unless a parameter says otherwise.

Each function lists its *wrapper result allocations*: the Titan heap objects the binding creates for its results (returned arrays, strings and result records) and, for the functions without a `ui`, its temporary owned C arrays. They do not include CUI's own frame-arena and widget-state memory, the native storage of open scopes and callbacks, or what your callbacks allocate.

## Records

### `Model`

Model picker: the current model on a button; a list with details opens.

```titan signature
record Model
  name: string?
  detail: string?
  badge: string?
  icon: string?
end
```

C: `cui_model` (`include/cui/cui.h`)

### `PlanStep`

Agent plan: steps with their status on a connected rail, and progress. Reduced motion holds the running glyph still, including in tool calls.

```titan signature
record PlanStep
  title: string?
  detail: string?
  status: cui.TaskStatus?
end
```

C: `cui_plan_step` (`include/cui/cui.h`)

### `PromptSuggestion`

Prompt suggestions: cards to start a conversation with.

```titan signature
record PromptSuggestion
  icon: string?
  title: string?
  detail: string?
end
```

C: `cui_prompt_suggestion` (`include/cui/cui.h`)

### `Source`

Sources: cards for the documents an answer used, and inline citations that show a card on hover. Both return true / the index when clicked.

```titan signature
record Source
  title: string?
  url: string?
  snippet: string?
end
```

C: `cui_source` (`include/cui/cui.h`)

### `VoiceNote`

Voice note: a recorded message in a bubble, with play and pause, its voice waveform as the seek bar (click or drag; the arrow keys step), the time played and the length, and a speed chip that cycles 1x, 1.5x and 2x. It plays nothing itself: you play the audio and pass the position on every frame. Returns cui.PLAYER_TOGGLE, cui.PLAYER_SEEK and cui.PLAYER_SPEED.

```titan signature
record VoiceNote
  levels: {float}
  position: float
  duration: float
  speed: float
  playing: boolean
end
```

C: `cui_voice_note` (`include/cui/cui.h`)

## Functions

### `agent_plan`

CUI component.

```titan signature
function agent_plan(ui: cui.Context, id: string, steps: {PlanStep}, title: string?): integer
```

- `title`: heading of the plan, default "Plan"

Returns: the clicked step (1-based), or `0`.

C: `cui_agent_plan_ex` (`cui.h`). Wrapper result allocations: none.

### `agent_status`

Agent status pill: what the agent is doing right now and for how long.

```titan signature
function agent_status(ui: cui.Context, text: string, status: cui.TaskStatus?, seconds: float?, icon: string?)
```

- `status`: One of `cui.TASK_PENDING`, `cui.TASK_RUNNING`, `cui.TASK_DONE`, `cui.TASK_FAILED` or `cui.TASK_SKIPPED`.
- `seconds`: elapsed time shown after the text, as 42s or 1m 05s; 0 hides it
- `icon`: An icon: a `icons.*` constant, or a string from another icon font.

C: `cui_agent_status_ex` (`cui.h`). Wrapper result allocations: none.

### `chat_composer`

CUI component.

```titan signature
function chat_composer(ui: cui.Context, id: string, buffer: cui.TextBuffer, placeholder: string?, busy: boolean,
                       attachments: {string}?, removed: integer?, models: {Model}?, model: integer?,
                       max_lines: integer?, width: cui.Size?, mic: boolean, recording: boolean, levels: {float}?,
                       record_seconds: float?): (integer, integer, integer)
```

- `buffer`: edited in place
- `placeholder`: Muted text shown while the field is empty.
- `busy`: a reply is being generated: the send button becomes stop and Enter does not send
- `attachments`: names of the attached files, shown as chips above the text, each with an x
- `removed`: set to the index of the attachment whose x was clicked (with `cui.COMPOSER_REMOVE`); 1-based, `0` for none
- `models`: models for a picker beside the attach button; `nil` for no picker
- `model`: index of the chosen model, read and written; 1-based, `0` for none
- `max_lines`: default 8
- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `mic`: a microphone button beside send, which returns `cui.COMPOSER_RECORD`
- `recording`: shows the recorder instead of the text: set it on `cui.COMPOSER_RECORD`, clear it on cancel or send
- `levels`: the microphone's levels while recording (0..1, newest last), drawn as a scrolling voice waveform
- `record_seconds`: how long the take is so far, shown beside the recording dot

Returns: the updated `removed` (1-based, `0` for none); `0` when `removed` is omitted; the updated `model` (1-based, `0` for none); `0` when `model` is omitted.

C: `cui_chat_composer_ex` (`cui.h`). Wrapper result allocations: none.

### `citation`

CUI component.

```titan signature
function citation(ui: cui.Context, number: integer, source: Source): boolean
```

C: `cui_citation` (`cui.h`). Wrapper result allocations: none.

### `context_meter`

Context meter: a small ring of how full the context is; hover for a breakdown.

```titan signature
function context_meter(ui: cui.Context, id: string, used: float, limit: float, parts: {cui.VizItem}?, unit: string?)
```

- `parts`: what fills the context (label, amount, color), for the breakdown on hover
- `unit`: A unit shown after the value.

C: `cui_context_meter_ex` (`cui.h`). Wrapper result allocations: none.

### `model_picker`

CUI component.

```titan signature
function model_picker(ui: cui.Context, id: string, models: {Model}, selected: integer?, ghost: boolean,
                      placement: cui.Placement?): (boolean, integer)
```

- `selected`: 1-based, `0` for none
- `ghost`: no border or fill on the button until hovered, for use inside another control
- `placement`: One of `cui.PLACE_BOTTOM_START`, `cui.PLACE_BOTTOM`, `cui.PLACE_BOTTOM_END`, `cui.PLACE_TOP_START`, `cui.PLACE_TOP`, `cui.PLACE_TOP_END`, `cui.PLACE_RIGHT_START`, `cui.PLACE_LEFT_START`, `cui.PLACE_RIGHT` or `cui.PLACE_LEFT`.

Returns: the updated `selected` (1-based, `0` for none).

C: `cui_model_picker_ex` (`cui.h`). Wrapper result allocations: none.

### `prompt_suggestions`

CUI component.

```titan signature
function prompt_suggestions(ui: cui.Context, id: string, items: {PromptSuggestion}, columns: integer?): integer
```

- `columns`: cards per row, default 2

Returns: the clicked suggestion (1-based), or `0`.

C: `cui_prompt_suggestions_ex` (`cui.h`). Wrapper result allocations: none.

### `begin_reasoning`

Reasoning: a model's thinking. Call `end_reasoning` only when it returns true.

```titan signature
function begin_reasoning(ui: cui.Context, id: string, thinking: boolean, seconds: float?, title: string?): boolean
```

- `thinking`: still thinking: the header shimmers and the body opens; it folds when this turns false
- `seconds`: time spent, for the header: "Thinking for 12s", then "Thought for 12s"
- `title`: header text to show instead of the "Thinking" and "Thought for" lines

C: `cui_reasoning_begin` (`cui.h`). Wrapper result allocations: none.

### `end_reasoning`

Ends the scope opened by `begin_reasoning`.

```titan signature
function end_reasoning(ui: cui.Context)
```

C: `cui_reasoning_end` (`cui.h`). Wrapper result allocations: none.

### `reasoning`

Reasoning: a model's thinking. The closure form of `begin_reasoning`/`end_reasoning`: `body` runs only when the scope opens.

```titan signature
function reasoning(ui: cui.Context, id: string, body: function(), thinking: boolean, seconds: float?,
                   title: string?): boolean
```

- `body`: builds the scope's content
- `thinking`: still thinking: the header shimmers and the body opens; it folds when this turns false
- `seconds`: time spent, for the header: "Thinking for 12s", then "Thought for 12s"
- `title`: header text to show instead of the "Thinking" and "Thought for" lines

C: `cui_reasoning_begin` (`cui.h`). Wrapper result allocations: none.

### `response_actions`

CUI component.

```titan signature
function response_actions(ui: cui.Context, id: string, copy_text: string?, vote: integer?, vote_cell: cui.Int?,
                          no_regenerate: boolean, no_share: boolean): (integer, integer)
```

- `copy_text`: the text the copy button copies; `nil` leaves the button out
- `vote`: 1 thumbs up, -1 thumbs down, 0 none: shown on the buttons and updated on a click; value form
- `vote_cell`: persistent `vote` (cell form)
- `no_regenerate`: hides the regenerate button
- `no_share`: hides the share button

Returns: the updated `vote`; `0` when `vote` and `vote_cell` are omitted.

C: `cui_response_actions_ex` (`cui.h`). Wrapper result allocations: none.

### `source_list`

CUI component.

```titan signature
function source_list(ui: cui.Context, id: string, sources: {Source}): integer
```

Returns: the clicked source (1-based), or `0`.

C: `cui_source_list` (`cui.h`). Wrapper result allocations: none.

### `tool_call`

CUI component.

```titan signature
function tool_call(ui: cui.Context, id: string, name: string, status: cui.TaskStatus?, icon: string?, detail: string?,
                   input: string?, output: string?, seconds: float?)
```

- `status`: One of `cui.TASK_PENDING`, `cui.TASK_RUNNING`, `cui.TASK_DONE`, `cui.TASK_FAILED` or `cui.TASK_SKIPPED`.
- `icon`: An icon: a `icons.*` constant, or a string from another icon font.
- `detail`: muted text after the tool's name, e.g. the file or query it works on
- `input`: what was sent to the tool; the row then opens to show it (as JSON when it parses)
- `output`: what the tool returned, shown when open; labelled "Error" when the status is failed
- `seconds`: how long the call took, shown at the end of the row unless it is pending; 0 hides it

C: `cui_tool_call_ex` (`cui.h`). Wrapper result allocations: none.

### `voice_note`

CUI component.

```titan signature
function voice_note(ui: cui.Context, id: string, note: VoiceNote, mine: boolean, width: cui.Size?): integer
```

- `note`: updated in place
- `mine`: a message you sent: tinted with the accent and placed at the end of the row
- `width`: default 330 points, narrower in a narrower container

C: `cui_voice_note_ex` (`cui.h`). Wrapper result allocations: none.

### `voice_resample`

Resamples a clip to `columns` levels the way the clip strip does (the loudest level of each stretch; a stretch with no audio stays silent (a level below zero)), for keeping a short waveform with a message.

```titan signature
function voice_resample(levels: {float}, columns: integer): (integer, {float})
```

- `columns`: capacity of `out`

C: `cui_voice_resample` (`cui.h`). Wrapper result allocations: its temporary owned C arrays, the returned array.

### `voice_session`

CUI component.

```titan signature
function voice_session(ui: cui.Context, id: string, state: cui.VoiceState, levels: {float}, owners: {integer}?,
                       label: string?, transcript: string?, upcoming: string?, speaker: cui.VoiceOwner?, you: string?,
                       assistant: string?, muted: boolean?, muted_cell: cui.Bool?, no_end: boolean,
                       width: cui.Size?): (integer, boolean)
```

- `owners`: one per level: `cui.VOICE_YOU` or `cui.VOICE_REPLY`; omitted: all yours
- `label`: text for the state instead of "Listening", "Thinking...", "Speaking", "Muted" or "Waiting"
- `transcript`: the words of the current turn spoken so far, under the strip; `nil` for none
- `upcoming`: the rest of the turn, not spoken yet: dimmed after `transcript`
- `speaker`: whose turn the transcript is, named before it
- `you`: your name in the legend and the transcript, default "You"
- `assistant`: the assistant's name, default "Assistant"
- `muted`: the microphone is muted: the button reads Unmute; a click flips it. `nil` leaves Mute out; value form
- `muted_cell`: persistent `muted` (cell form)
- `no_end`: leaves the End button out
- `width`: default fill

Returns: the updated `muted`; `false` when `muted` and `muted_cell` are omitted.

C: `cui_voice_session_ex` (`cui.h`). Wrapper result allocations: none.

### `voice_wave`

CUI component.

```titan signature
function voice_wave(ui: cui.Context, id: string, levels: {float}, clip: boolean, progress: float?,
                    progress_cell: cui.Float?, owners: {integer}?, owner: cui.VoiceOwner?, color: cui.Color?,
                    pitch: float?, step: float?, width: cui.Size?): (boolean, float)
```

- `clip`: the whole clip resampled to the width, instead of the newest levels scrolling in
- `progress`: a clip's played fraction (0..1): colors the played part, draws a playhead and seeks; implies `clip`; value form
- `progress_cell`: persistent `progress` (cell form)
- `owners`: one per level, `cui.VOICE_YOU` or `cui.VOICE_REPLY`, for two voices on one timeline; omitted: all `owner`
- `owner`: whose voice it is: you in the foreground color, the reply in the accent
- `color`: lit dots in this color instead of the owner's
- `pitch`: distance between dot centers in points, default 3.6; the strip is 14 pitches tall
- `step`: how far an arrow key seeks, as a fraction of the clip, default 0.05
- `width`: default fill

Returns: the updated `progress`; `0.0` when `progress` and `progress_cell` are omitted.

C: `cui_voice_wave_ex` (`cui.h`). Wrapper result allocations: none.
