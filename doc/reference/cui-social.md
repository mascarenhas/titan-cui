# `cui.social`

Avatars, reactions, comments, media and motion effects.

Social and media components, plus the motion and text effects.

```titan signature
local social = import "cui.social"
```

This page is generated from CUI 1.5.0 (`gen/cui-api.json`, `gen/cui-abi.json`) by `tools/gen_cui_bindings.lua`. Every option is an optional named parameter; out-parameters come back as extra results after the C return value. Indexes are 1-based (0 = none) unless a parameter says otherwise.

Each function lists its *wrapper result allocations*: the Titan heap objects the binding creates for its results (returned arrays, strings and result records) and, for the functions without a `ui`, its temporary owned C arrays. They do not include CUI's own frame-arena and widget-state memory, the native storage of open scopes and callbacks, or what your callbacks allocate.

## Records

### `ImageView`

Image viewer: zoom and pan a picture. The wheel (or a pinch, which comes as Ctrl+wheel) zooms around the pointer, dragging pans, double-click switches between fitting the view and 100%. With the viewer focused, + and - zoom, 0 fits, 1 shows actual pixels and the arrows pan. Zoom and pan ease. Keep a social.ImageView to keep the zoom and position (zeroed: fit).

```titan signature
record ImageView
  zoom: float
  cx: float
  cy: float
end
```

C: `cui_image_view` (`include/cui/cui.h`)

### `NowPlaying`

Now playing card: artwork, title, artist, a scrubber and transport buttons.

```titan signature
record NowPlaying
  title: string?
  artist: string?
  art: draw.Image?
  art_color: cui.Color
  position: float
  duration: float
  playing: boolean
end
```

C: `cui_now_playing` (`include/cui/cui.h`)

### `PresenceUser`

Presence: who is here now. Overlapping avatars with a colored ring each, that spread out on hover and name themselves.

```titan signature
record PresenceUser
  name: string?
  color: cui.Color?
  avatar: draw.Image?
  idle: boolean
end
```

C: `cui_presence_user` (`include/cui/cui.h`)

### `TabBarItem`

Bottom tab bar for compact layouts, with a pill that glides to the selection.

```titan signature
record TabBarItem
  icon: string?
  label: string?
  badge: integer?
end
```

C: `cui_tab_bar_item` (`include/cui/cui.h`)

### `TickerItem`

Ticker: items that scroll by continuously, pausing on hover.

```titan signature
record TickerItem
  label: string?
  value: string?
  delta: float?
  lower_is_better: boolean
end
```

C: `cui_ticker_item` (`include/cui/cui.h`)

## Functions

### `begin_card_stack`

Card stack: a deck where the top card can be flicked away left or right. Always pair it with `end_card_stack`.

```titan signature
function begin_card_stack(ui: cui.Context, id: string, count: integer, width: cui.Size?, height: float?,
                          visible: integer?)
```

- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `height`: Height in points; 0 uses the component's own.
- `visible`: cards of the deck that show at once, default 3

C: `cui_card_stack_begin` (`cui.h`). Wrapper result allocations: none.

### `end_card_stack`

Ends the scope opened by `begin_card_stack`.

```titan signature
function end_card_stack(ui: cui.Context): integer
```

C: `cui_card_stack_end` (`cui.h`). Wrapper result allocations: none.

### `card_stack`

Card stack: a deck where the top card can be flicked away left or right. The closure form of `begin_card_stack`/`end_card_stack`.

```titan signature
function card_stack(ui: cui.Context, id: string, count: integer, body: function(), width: cui.Size?, height: float?,
                    visible: integer?): integer
```

- `body`: builds the scope's content
- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `height`: Height in points; 0 uses the component's own.
- `visible`: cards of the deck that show at once, default 3

C: `cui_card_stack_begin` (`cui.h`). Wrapper result allocations: none.

### `begin_card_stack_item`

Always pair it with `end_card_stack_item`.

```titan signature
function begin_card_stack_item(ui: cui.Context, depth: integer)
```

C: `cui_card_stack_item_begin` (`cui.h`). Wrapper result allocations: none.

### `end_card_stack_item`

Ends the scope opened by `begin_card_stack_item`.

```titan signature
function end_card_stack_item(ui: cui.Context)
```

C: `cui_card_stack_item_end` (`cui.h`). Wrapper result allocations: none.

### `card_stack_item`

The closure form of `begin_card_stack_item`/`end_card_stack_item`.

```titan signature
function card_stack_item(ui: cui.Context, depth: integer, body: function())
```

- `body`: builds the scope's content

C: `cui_card_stack_item_begin` (`cui.h`). Wrapper result allocations: none.

### `begin_carousel`

Carousel: slides that you swipe, drag, scroll or page with the arrows and dots. Always pair it with `end_carousel`.

```titan signature
function begin_carousel(ui: cui.Context, id: string, count: integer, index: integer?, height: float?,
                        auto_advance: float?, gap: float?, no_arrows: boolean, no_dots: boolean,
                        loop: boolean): boolean
```

- `index`: 1-based, `0` for none
- `height`: Height in points; 0 uses the component's own.
- `auto_advance`: seconds on a slide before it moves to the next, paused while hovered; 0 turns it off
- `gap`: Space between the items, in points.
- `no_arrows`: hides the previous and next arrows that show on hover
- `no_dots`: hides the row of page dots under the slides
- `loop`: past the last slide comes the first again, and back from the first the last

C: `cui_carousel_begin` (`cui.h`). Wrapper result allocations: none.

### `end_carousel`

Ends the scope opened by `begin_carousel`.

```titan signature
function end_carousel(ui: cui.Context): integer
```

Returns: `index` after the scope's end (1-based, `0` for none).

C: `cui_carousel_end` (`cui.h`). Wrapper result allocations: none.

### `carousel`

Carousel: slides that you swipe, drag, scroll or page with the arrows and dots. The closure form of `begin_carousel`/`end_carousel`.

```titan signature
function carousel(ui: cui.Context, id: string, count: integer, body: function(), index: integer?, height: float?,
                  auto_advance: float?, gap: float?, no_arrows: boolean, no_dots: boolean,
                  loop: boolean): (boolean, integer)
```

- `body`: builds the scope's content
- `index`: 1-based, `0` for none
- `height`: Height in points; 0 uses the component's own.
- `auto_advance`: seconds on a slide before it moves to the next, paused while hovered; 0 turns it off
- `gap`: Space between the items, in points.
- `no_arrows`: hides the previous and next arrows that show on hover
- `no_dots`: hides the row of page dots under the slides
- `loop`: past the last slide comes the first again, and back from the first the last

Returns: `index` after the scope's end (1-based, `0` for none).

C: `cui_carousel_begin` (`cui.h`). Wrapper result allocations: none.

### `begin_carousel_slide`

Always pair it with `end_carousel_slide`.

```titan signature
function begin_carousel_slide(ui: cui.Context)
```

C: `cui_carousel_slide_begin` (`cui.h`). Wrapper result allocations: none.

### `end_carousel_slide`

Ends the scope opened by `begin_carousel_slide`.

```titan signature
function end_carousel_slide(ui: cui.Context)
```

C: `cui_carousel_slide_end` (`cui.h`). Wrapper result allocations: none.

### `carousel_slide`

The closure form of `begin_carousel_slide`/`end_carousel_slide`.

```titan signature
function carousel_slide(ui: cui.Context, body: function())
```

- `body`: builds the scope's content

C: `cui_carousel_slide_begin` (`cui.h`). Wrapper result allocations: none.

### `chat_divider`

"Today"

```titan signature
function chat_divider(ui: cui.Context, label: string)
```

C: `cui_chat_divider` (`cui.h`). Wrapper result allocations: none.

### `chat_message`

Chat message bubble.

```titan signature
function chat_message(ui: cui.Context, text: string, mine: boolean, author: string?, time: string?, status: string?,
                      grouped: boolean, last_in_group: boolean, avatar: draw.Image?, markdown: boolean,
                      markdown_result: cui.MarkdownResult?)
```

- `mine`: right aligned, accent bubble
- `author`: name above the first bubble of a group
- `time`: shown after the author's name; on your own messages after `status`
- `status`: under your own last message, e.g. "Read"
- `grouped`: continues the previous message
- `last_in_group`: shows the avatar (others) and status (mine)
- `avatar`: picture for the sender's avatar instead of initials (other people's messages)
- `markdown`: render the text with data.markdown (compact, as wide as it needs)
- `markdown_result`: optional: links and task toggles the markdown reported; updated in place

C: `cui_chat_message_ex` (`cui.h`). Wrapper result allocations: none.

### `comment`

CUI component.

```titan signature
function comment(ui: cui.Context, id: string, author: string, text: string, time: string?, depth: integer?,
                 likes: integer?, likes_cell: cui.Int?, liked: boolean?, liked_cell: cui.Bool?, edited: boolean,
                 badge: string?): (integer, integer, boolean)
```

- `time`: muted text after the author's name, e.g. "2h ago"
- `depth`: 0 for a top level comment; each level indents a reply 44 points under a connector line
- `likes`: the like count, shown beside the heart; changed with `*liked`. may be omitted; value form
- `likes_cell`: persistent `likes` (cell form)
- `liked`: whether you liked it: tints the heart and flips on a click. Omitted: the click is only reported; value form
- `liked_cell`: persistent `liked` (cell form)
- `edited`: adds "edited" after the time
- `badge`: small badge after the author's name, e.g. "Author"

Returns: the updated `likes`; `0` when `likes` and `likes_cell` are omitted; the updated `liked`; `false` when `liked` and `liked_cell` are omitted.

C: `cui_comment_ex` (`cui.h`). Wrapper result allocations: none.

### `control_tile`

Control tile: a large toggle with an icon, a label and a state line.

```titan signature
function control_tile(ui: cui.Context, label: string, on: boolean?, on_cell: cui.Bool?, icon: string?,
                      detail: string?, color: cui.Color?, width: cui.Size?, wide: boolean): (boolean, boolean)
```

- `on`: value form
- `on_cell`: persistent `on` (cell form)
- `icon`: An icon: a `icons.*` constant, or a string from another icon font.
- `detail`: the state line under the label, default "On" or "Off"
- `color`: A theme color such as `cui.COLOR_ACCENT`, or `cui.rgb(0x7747ff)`; unset uses the theme's.
- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `wide`: icon beside the text in a lower tile, instead of above it

Returns: the updated `on`.

C: `cui_control_tile_ex` (`cui.h`). Wrapper result allocations: none.

### `counter`

Odometer: a number whose digits roll to their new values.

```titan signature
function counter(ui: cui.Context, id: string, value: float, format: string?, size: float?, font: integer?,
                 color: cui.Color?, group_thousands: boolean)
```

- `format`: A printf format for the values, such as `"%.0f ms"`.
- `size`: Size in points; 0 uses the component's own.
- `font`: default `cui.FONT_DISPLAY`
- `color`: A theme color such as `cui.COLOR_ACCENT`, or `cui.rgb(0x7747ff)`; unset uses the theme's.
- `group_thousands`: commas between thousands: 48210 shows as 48,210

C: `cui_counter_ex` (`cui.h`). Wrapper result allocations: none.

### `cropper`

Returns true when the crop changed.

```titan signature
function cropper(ui: cui.Context, id: string, tex: draw.Image, image_w: integer, image_h: integer, crop: cui.Rect,
                 width: cui.Size?, height: cui.Size?, aspect: float?, round: boolean,
                 min_size: float?): (boolean, cui.Rect)
```

- `crop`: value in; the updated value is returned
- `width`: default the width it gets and 360
- `height`: default the width it gets and 360
- `aspect`: width / height to keep, 0 for free
- `round`: a round mask, for avatars (keeps a 1:1 aspect)
- `min_size`: smallest side, image pixels; default 16

Returns: the updated `crop`.

C: `cui_cropper_ex` (`cui.h`). Wrapper result allocations: none.

### `begin_dock`

Dock: a row of icons that grow as the pointer passes, with labels and a dot under the running ones. Always pair it with `end_dock`.

```titan signature
function begin_dock(ui: cui.Context, id: string, size: float?, magnify: float?)
```

- `size`: Size in points; 0 uses the component's own.
- `magnify`: how much the icon under the pointer grows, default 1.55

C: `cui_dock_begin` (`cui.h`). Wrapper result allocations: none.

### `end_dock`

Ends the scope opened by `begin_dock`.

```titan signature
function end_dock(ui: cui.Context)
```

C: `cui_dock_end` (`cui.h`). Wrapper result allocations: none.

### `dock`

Dock: a row of icons that grow as the pointer passes, with labels and a dot under the running ones. The closure form of `begin_dock`/`end_dock`.

```titan signature
function dock(ui: cui.Context, id: string, body: function(), size: float?, magnify: float?)
```

- `body`: builds the scope's content
- `size`: Size in points; 0 uses the component's own.
- `magnify`: how much the icon under the pointer grows, default 1.55

C: `cui_dock_begin` (`cui.h`). Wrapper result allocations: none.

### `dock_item`

CUI component.

```titan signature
function dock_item(ui: cui.Context, icon: string, label: string, color: cui.Color?, running: boolean,
                   badge: integer?): boolean
```

- `color`: A theme color such as `cui.COLOR_ACCENT`, or `cui.rgb(0x7747ff)`; unset uses the theme's.
- `running`: a small dot under the icon
- `badge`: a count badge on the icon ("99+" above 99); 0 for none

C: `cui_dock_item_ex` (`cui.h`). Wrapper result allocations: none.

### `dock_separator`

CUI component.

```titan signature
function dock_separator(ui: cui.Context)
```

C: `cui_dock_separator` (`cui.h`). Wrapper result allocations: none.

### `gradient_text`

Text painted with a gradient from one color to another; animate makes it drift.

```titan signature
function gradient_text(ui: cui.Context, text: string, font: integer?, size: float?, from: cui.Color?, to: cui.Color?,
                       animate: boolean, width: cui.Size?)
```

- `font`: default `cui.FONT_BODY` (0)
- `size`: Size in points; 0 uses the component's own.
- `from`: color at the left edge; default the accent, or the text color under the neutral accent
- `to`: color at the right edge, default `from` blended toward the foreground color
- `animate`: the gradient drifts along the text
- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.

C: `cui_gradient_text_ex` (`cui.h`). Wrapper result allocations: none.

### `image_compare`

Before and after: drag the divider to compare two images. `pos` is 0..1.

```titan signature
function image_compare(ui: cui.Context, id: string, before: draw.Image, after: draw.Image, pos: float?,
                       pos_cell: cui.Float?, width: cui.Size?, height: float?, before_label: string?,
                       after_label: string?, aspect: float?): (boolean, float)
```

- `pos`: value form
- `pos_cell`: persistent `pos` (cell form)
- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `height`: Height in points; 0 uses the component's own.
- `before_label`: caption in the top left corner, default "Before"
- `after_label`: caption in the top right corner, default "After"
- `aspect`: the images' width / height: they are cropped to fill, never stretched

Returns: the updated `pos`.

C: `cui_image_compare_ex` (`cui.h`). Wrapper result allocations: none.

### `image_viewer`

Returns true when the view changed.

```titan signature
function image_viewer(ui: cui.Context, id: string, tex: draw.Image, image_w: integer, image_h: integer,
                      view: ImageView, width: cui.Size?, height: cui.Size?, max_zoom: float?, no_toolbar: boolean,
                      checkerboard: boolean): boolean
```

- `view`: updated in place
- `width`: default the width it gets and 360
- `height`: default the width it gets and 360
- `max_zoom`: default 16 (1600%)
- `no_toolbar`: the zoom buttons and percentage in the corner
- `checkerboard`: a grid behind transparent images

C: `cui_image_viewer_ex` (`cui.h`). Wrapper result allocations: none.

### `loader`

CUI component.

```titan signature
function loader(ui: cui.Context, style: cui.LoaderStyle?, size: float?, color: cui.Color?)
```

- `style`: One of `cui.LOADER_DOTS`, `cui.LOADER_BARS`, `cui.LOADER_PULSE`, `cui.LOADER_ORBIT` or `cui.LOADER_GRID`.
- `size`: Size in points; 0 uses the component's own.
- `color`: A theme color such as `cui.COLOR_ACCENT`, or `cui.rgb(0x7747ff)`; unset uses the theme's.

C: `cui_loader_ex` (`cui.h`). Wrapper result allocations: none.

### `now_playing`

CUI component.

```titan signature
function now_playing(ui: cui.Context, id: string, np: NowPlaying, width: cui.Size?, compact: boolean): integer
```

- `np`: updated in place
- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `compact`: smaller artwork and padding, and no previous button

C: `cui_now_playing_ex` (`cui.h`). Wrapper result allocations: none.

### `number_roll`

A figure whose changed digits roll into place: up when the value rises, down when it falls, a beat apart from the left; unchanged characters stay still.

```titan signature
function number_roll(ui: cui.Context, id: string, text: string, font: integer?, size: float?, color: cui.Color?,
                     width: cui.Size?, nowrap: boolean, speed: float?, delay: float?, caret: boolean)
```

- `font`: default `cui.FONT_BODY` (0)
- `size`: Size in points; 0 uses the component's own.
- `color`: A theme color such as `cui.COLOR_ACCENT`, or `cui.rgb(0x7747ff)`; unset uses the theme's.
- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `nowrap`: keeps the text on one line instead of wrapping it
- `speed`: shimmer: sweeps per second; typewriter: characters per second
- `delay`: seconds before it starts
- `caret`: typewriter: a blinking caret while typing

C: `cui_number_roll_ex` (`cui.h`). Wrapper result allocations: none.

### `presence`

CUI component.

```titan signature
function presence(ui: cui.Context, id: string, users: {PresenceUser}, max_visible: integer, size: float)
```

C: `cui_presence` (`cui.h`). Wrapper result allocations: none.

### `shimmer_text`

Text with a highlight sweeping across it, for "Thinking..." states.

```titan signature
function shimmer_text(ui: cui.Context, text: string, font: integer?, size: float?, color: cui.Color?,
                      width: cui.Size?, nowrap: boolean, speed: float?, delay: float?, caret: boolean)
```

- `font`: default `cui.FONT_BODY` (0)
- `size`: Size in points; 0 uses the component's own.
- `color`: A theme color such as `cui.COLOR_ACCENT`, or `cui.rgb(0x7747ff)`; unset uses the theme's.
- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `nowrap`: keeps the text on one line instead of wrapping it
- `speed`: shimmer: sweeps per second; typewriter: characters per second
- `delay`: seconds before it starts
- `caret`: typewriter: a blinking caret while typing

C: `cui_shimmer_text_ex` (`cui.h`). Wrapper result allocations: none.

### `begin_spotlight`

Spotlight card: a soft light follows the pointer across the card and lights the nearest stretch of its border. beam sends a light around the edge. Always pair it with `end_spotlight`.

```titan signature
function begin_spotlight(ui: cui.Context, id: string, width: cui.Size?, height: cui.Size?, pad: float?, gap: float?,
                         color: cui.Color?, beam: boolean)
```

- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `height`: Height: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `pad`: Padding inside, in points.
- `gap`: Space between the items, in points.
- `color`: A theme color such as `cui.COLOR_ACCENT`, or `cui.rgb(0x7747ff)`; unset uses the theme's.
- `beam`: a light travels around the card's edge all the time

C: `cui_spotlight_begin` (`cui.h`). Wrapper result allocations: none.

### `end_spotlight`

Ends the scope opened by `begin_spotlight`.

```titan signature
function end_spotlight(ui: cui.Context)
```

C: `cui_spotlight_end` (`cui.h`). Wrapper result allocations: none.

### `spotlight`

Spotlight card: a soft light follows the pointer across the card and lights the nearest stretch of its border. beam sends a light around the edge. The closure form of `begin_spotlight`/`end_spotlight`.

```titan signature
function spotlight(ui: cui.Context, id: string, body: function(), width: cui.Size?, height: cui.Size?, pad: float?,
                   gap: float?, color: cui.Color?, beam: boolean)
```

- `body`: builds the scope's content
- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `height`: Height: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `pad`: Padding inside, in points.
- `gap`: Space between the items, in points.
- `color`: A theme color such as `cui.COLOR_ACCENT`, or `cui.rgb(0x7747ff)`; unset uses the theme's.
- `beam`: a light travels around the card's edge all the time

C: `cui_spotlight_begin` (`cui.h`). Wrapper result allocations: none.

### `tab_bar`

CUI component.

```titan signature
function tab_bar(ui: cui.Context, id: string, items: {TabBarItem}, selected: integer?, width: cui.Size?,
                 labels_on_selected_only: boolean): (boolean, integer)
```

- `selected`: 1-based, `0` for none
- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `labels_on_selected_only`: only the selected tab shows its label; the others show just their icon

Returns: the updated `selected` (1-based, `0` for none).

C: `cui_tab_bar_ex` (`cui.h`). Wrapper result allocations: none.

### `text_reveal`

Words fade and rise into place one after another, when first shown and again whenever the text changes.

```titan signature
function text_reveal(ui: cui.Context, id: string, text: string, font: integer?, size: float?, color: cui.Color?,
                     width: cui.Size?, nowrap: boolean, speed: float?, delay: float?, caret: boolean)
```

- `font`: default `cui.FONT_BODY` (0)
- `size`: Size in points; 0 uses the component's own.
- `color`: A theme color such as `cui.COLOR_ACCENT`, or `cui.rgb(0x7747ff)`; unset uses the theme's.
- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `nowrap`: keeps the text on one line instead of wrapping it
- `speed`: shimmer: sweeps per second; typewriter: characters per second
- `delay`: seconds before it starts
- `caret`: typewriter: a blinking caret while typing

C: `cui_text_reveal_ex` (`cui.h`). Wrapper result allocations: none.

### `ticker`

CUI component.

```titan signature
function ticker(ui: cui.Context, id: string, items: {TickerItem}, speed: float?, height: float?)
```

- `speed`: points per second, default 40
- `height`: Height in points; 0 uses the component's own.

C: `cui_ticker_ex` (`cui.h`). Wrapper result allocations: none.

### `typewriter`

Types the text out.

```titan signature
function typewriter(ui: cui.Context, id: string, text: string, font: integer?, size: float?, color: cui.Color?,
                    width: cui.Size?, nowrap: boolean, speed: float?, delay: float?, caret: boolean): boolean
```

- `font`: default `cui.FONT_BODY` (0)
- `size`: Size in points; 0 uses the component's own.
- `color`: A theme color such as `cui.COLOR_ACCENT`, or `cui.rgb(0x7747ff)`; unset uses the theme's.
- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `nowrap`: keeps the text on one line instead of wrapping it
- `speed`: shimmer: sweeps per second; typewriter: characters per second
- `delay`: seconds before it starts
- `caret`: typewriter: a blinking caret while typing

C: `cui_typewriter_ex` (`cui.h`). Wrapper result allocations: none.

### `typing_indicator`

bouncing dots, still with reduced motion

```titan signature
function typing_indicator(ui: cui.Context, name: string)
```

C: `cui_typing_indicator` (`cui.h`). Wrapper result allocations: none.

### `waveform`

Waveform: bars from peaks (0..1).

```titan signature
function waveform(ui: cui.Context, id: string, peaks: {float}, progress: float?, progress_cell: cui.Float?,
                  width: cui.Size?, height: float?, bar: float?, gap: float?, color: cui.Color?): (boolean, float)
```

- `progress`: value form
- `progress_cell`: persistent `progress` (cell form)
- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `height`: Height in points; 0 uses the component's own.
- `bar`: width of each bar in points, default 3
- `gap`: Space between the items, in points.
- `color`: A theme color such as `cui.COLOR_ACCENT`, or `cui.rgb(0x7747ff)`; unset uses the theme's.

Returns: the updated `progress`.

C: `cui_waveform_ex` (`cui.h`). Wrapper result allocations: none.

### `word_rotate`

One word at a time; the next one rolls up into place and the width follows.

```titan signature
function word_rotate(ui: cui.Context, id: string, words: {string}, interval: float, font: integer?, size: float?,
                     color: cui.Color?, width: cui.Size?, nowrap: boolean, speed: float?, delay: float?,
                     caret: boolean)
```

- `font`: default `cui.FONT_BODY` (0)
- `size`: Size in points; 0 uses the component's own.
- `color`: A theme color such as `cui.COLOR_ACCENT`, or `cui.rgb(0x7747ff)`; unset uses the theme's.
- `width`: Width: `cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`; unset uses the component's own.
- `nowrap`: keeps the text on one line instead of wrapping it
- `speed`: shimmer: sweeps per second; typewriter: characters per second
- `delay`: seconds before it starts
- `caret`: typewriter: a blinking caret while typing

C: `cui_word_rotate_ex` (`cui.h`). Wrapper result allocations: none.
