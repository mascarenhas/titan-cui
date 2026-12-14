# `cui.theme` reference

Light/dark mode, accents, token resolution, color math, text measurement, fonts loaded from bytes, and the editable `Theme` view. Path-based font loading lives in [`cui.files`](cui-files.md).

```titan signature
local theme = import "cui.theme"
```

## Declarations

### `set_mode`

```titan signature
function set_mode(ui: cui.Context, mode: cui.ThemeMode)
```

Switch between `cui.THEME_LIGHT` and `cui.THEME_DARK` (animated).

### `mode`

```titan signature
function mode(ui: cui.Context): cui.ThemeMode
```

Current theme mode.

### `set_accent`

```titan signature
function set_accent(ui: cui.Context, accent: cui.Accent)
```

Switch the accent (`cui.ACCENT_*`, animated).

### `accent`

```titan signature
function accent(ui: cui.Context): cui.Accent
```

Current accent.

### `accent_name`

```titan signature
function accent_name(accent: cui.Accent): string
```

Name of an accent ("neutral", "violet", ...).

### `set_reduced_motion`

```titan signature
function set_reduced_motion(ui: cui.Context, reduced: boolean)
```

Reduce motion (no travel in animations, and disables touch-scroll fling inertia).

### `set_density`

```titan signature
function set_density(ui: cui.Context, density: cui.Density)
```

Set control sizing density: `cui.DENSITY_DEFAULT` (desktop default) or `cui.DENSITY_TOUCH`. Under `cui.DENSITY_TOUCH`, physical control heights floor at 44 pt for `cui.SIZE_SM` and `cui.SIZE_MD` and 48 pt for `cui.SIZE_LG`. Interactive controls (buttons, sliders, checkboxes, switches, radios, chips, nav items, pagination, menu items, color buttons, and list, accordion, and tree rows) enforce at least 44 pt touch targets (WCAG 2.2 SC 2.5.5). Number-input field boxes floor at 44 pt tall, with 38 pt inline stepper buttons and 36 pt clear and reveal buttons.

### `density`

```titan signature
function density(ui: cui.Context): cui.Density
```

Current control sizing density (`cui.DENSITY_DEFAULT` or `cui.DENSITY_TOUCH`).

### `resolve`

```titan signature
function resolve(ui: cui.Context, color: cui.Color): cui.Color
```

Resolve a semantic token to its current RGBA (literal colors pass through).

### `token_color`

```titan signature
function token_color(ui: cui.Context, token: cui.Token): cui.Color
```

Current RGBA of a `cui.TOKEN_*`.

### `oklch`

```titan signature
function oklch(l: float, c: float, h_degrees: float, alpha: float?): cui.Color
```

Color from OKLCH (lightness 0..1, chroma, hue in degrees).

- `alpha`: Opacity 0..1 (default 1).

### `mix`

```titan signature
function mix(a: cui.Color, b: cui.Color, t: float): cui.Color
```

Mix two colors in OKLab (`t` = 0 gives `a`, 1 gives `b`).

### `alpha`

```titan signature
function alpha(color: cui.Color, multiplier: float): cui.Color
```

Multiply a color's opacity.

### `TextMetrics`

```titan signature
record TextMetrics
  const width: float
  const height: float
  const ascent: float
  const descent: float
  const line_height: float
end
```

Measured text.

### `measure_text`

```titan signature
function measure_text(ui: cui.Context, text: string, size: float?, font: integer?): TextMetrics
```

Measure text.

- `text`: Text to measure.
- `size`: Size in points (default the theme body size).
- `font`: Font role (default `cui.FONT_BODY`).

### `load_font`

```titan signature
function load_font(ui: cui.Context, data: string): integer?
```

Load a TrueType/OpenType font from bytes (CUI copies them).

Returns: Font id, or nil on failure.

### `set_font_role`

```titan signature
function set_font_role(ui: cui.Context, role: integer, font: integer)
```

Use `font` for a built-in role (`cui.FONT_BODY`, ...).

### `add_font_fallback`

```titan signature
function add_font_fallback(ui: cui.Context, font: integer, fallback: integer)
```

Look up glyphs missing from `font` in `fallback`.

### `has_glyph`

```titan signature
function has_glyph(ui: cui.Context, codepoint: integer, font: integer?): boolean
```

Whether `font` (default `cui.FONT_BODY`) or its fallback chain maps Unicode code point `codepoint` to a real glyph (excluding `.notdef`). Returns `false` for invalid font ids, surrogate code points (`0xD800`..`0xDFFF`), values above `0x10FFFF`, and invisible or control code points (except ASCII space `0x20` when mapped).

Visible code points absent from the font stack render as a pixel-snapped hollow `.notdef` rectangle rather than blank space, while invisible or control code points (such as CR, soft hyphen, ZWJ, BOM, and variation selectors) draw nothing. Ordinary text labels do not use the color emoji renderer; check color emoji support with `emoji_supported` instead.

- `codepoint`: Unicode scalar value.
- `font`: Font role or user font id (default `cui.FONT_BODY`).

Returns: True when the font stack has a real glyph for `codepoint`.

### `Theme`

```titan signature
record Theme
end
```

Borrowed view of the active theme; edits apply on the next frame.

### `get`

```titan signature
function get(ui: cui.Context): Theme
```

The active theme of a context.

### `Theme:color`

```titan signature
function Theme:color(token: cui.Token): cui.Color
```

Color of a token in this theme.

### `Theme:set_color`

```titan signature
function Theme:set_color(token: cui.Token, color: cui.Color)
```

Replace the color of a token.

### `Theme:radius_control`

```titan signature
function Theme:radius_control(): float
```

Corner radius of buttons and inputs (default 10).

### `Theme:set_radius_control`

```titan signature
function Theme:set_radius_control(v: float)
```

Set the corner radius of buttons and inputs.

### `Theme:radius_panel`

```titan signature
function Theme:radius_panel(): float
```

Corner radius of menus and popovers (default 14).

### `Theme:set_radius_panel`

```titan signature
function Theme:set_radius_panel(v: float)
```

Set the corner radius of menus and popovers.

### `Theme:radius_surface`

```titan signature
function Theme:radius_surface(): float
```

Corner radius of cards and dialogs (default 18).

### `Theme:set_radius_surface`

```titan signature
function Theme:set_radius_surface(v: float)
```

Set the corner radius of cards and dialogs.

### `Theme:control_height`

```titan signature
function Theme:control_height(size: cui.ControlSize): float
```

Control height for `cui.SIZE_SM`, `cui.SIZE_MD`, or `cui.SIZE_LG` (30/36/44).

### `Theme:set_control_height`

```titan signature
function Theme:set_control_height(size: cui.ControlSize, v: float)
```

Set a control height. Custom heights persist across light/dark mode and accent changes.

### `Theme:text_size`

```titan signature
function Theme:text_size(level: integer): float
```

Text size by level: 1 xs, 2 sm, 3 body, 4 lg (11/12/13/15).

### `Theme:set_text_size`

```titan signature
function Theme:set_text_size(level: integer, v: float)
```

Set a text size by level (1 xs, 2 sm, 3 body, 4 lg).

### `Theme:heading_size`

```titan signature
function Theme:heading_size(level: integer): float
```

Heading size by level 1..4 (36/28/22/17).

### `Theme:set_heading_size`

```titan signature
function Theme:set_heading_size(level: integer, v: float)
```

Set a heading size by level 1..4.

### `Theme:motion`

```titan signature
function Theme:motion(): float
```

Motion factor: 1 normal, 0 reduced, above 1 slow motion.

### `Theme:set_motion`

```titan signature
function Theme:set_motion(v: float)
```

Set the motion factor.

### `Theme:font_scale`

```titan signature
function Theme:font_scale(): float
```

User text scale multiplier (default 1).

### `Theme:set_font_scale`

```titan signature
function Theme:set_font_scale(v: float)
```

Set the user text scale multiplier.

### `load_emoji_font`

```titan signature
function load_emoji_font(ui: cui.Context, data: string): boolean
```

Use an emoji font from bytes, replacing any emoji font loaded before: a bitmap color font (sbix, CBDT), a layered one (COLR version 0), or a plain outline font for one-color emoji. CUI copies the bytes. Use bytes on the browser. Native callers may use `inputs.emoji_font_load_file` or `inputs.emoji_font_load_system`.

Returns: True when the font loaded.

### `emoji_supported`

```titan signature
function emoji_supported(ui: cui.Context, text: string): boolean
```

Whether the emoji font (or the platform) can draw `text`, one emoji sequence in UTF-8 (skin tones, joined people and flags are looked up through the font's ligatures).

### `Strings`

```titan signature
record Strings
  month: {string}?
  month_short: {string}?
  weekday: {string}?
  weekday_short: {string}?
  weekday_min: {string}?
  today: string?
end
```

Text the date pickers, calendars, gantt, calendar heatmap and file browser show, for another language (CUI's `cui_strings`). Every field is optional; a nil field keeps CUI's English text. `month` and `month_short` hold exactly 12 entries ("January", "Jan", ...); `weekday`, `weekday_short` and `weekday_min` exactly 7, Monday first ("Monday", "Mon", "Mo"). A component's own option, such as a calendar's month names, wins over this table.

### `set_strings`

```titan signature
function set_strings(ui: cui.Context, strings: Strings?)
```

Install `strings` for every component of `ui`, or with nil restore English. CUI keeps a copy made here, so later changes to `strings` have no effect until the next call. A wrong list length or a string with a NUL byte raises `theme.set_strings` and leaves the installed table in place. A replaced table stays alive until the current frame has ended, so text a component already took from it this frame stays valid.

### `strings`

```titan signature
function strings(ui: cui.Context): Strings?
```

The installed strings, read back from CUI.

Returns: A copy, or nil when CUI uses English.
