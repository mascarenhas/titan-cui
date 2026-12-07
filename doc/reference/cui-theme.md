# `cui.theme` reference

Light/dark mode, accents, token resolution, color math, text measurement, fonts loaded from bytes, and the editable `Theme` view. Path-based font loading lives in [`cui.files`](cui-files.md).

```titan
local theme = import "cui.theme"
```

## Declarations

### `set_mode`

```titan
function set_mode(ui: cui.Context, mode: cui.ThemeMode)
```

Switch between `cui.THEME_LIGHT` and `cui.THEME_DARK` (animated).

### `mode`

```titan
function mode(ui: cui.Context): cui.ThemeMode
```

Current theme mode.

### `set_accent`

```titan
function set_accent(ui: cui.Context, accent: cui.Accent)
```

Switch the accent (`cui.ACCENT_*`, animated).

### `accent`

```titan
function accent(ui: cui.Context): cui.Accent
```

Current accent.

### `accent_name`

```titan
function accent_name(accent: cui.Accent): string
```

Name of an accent ("neutral", "violet", ...).

### `set_reduced_motion`

```titan
function set_reduced_motion(ui: cui.Context, reduced: boolean)
```

Reduce motion (no travel in animations).

### `resolve`

```titan
function resolve(ui: cui.Context, color: cui.Color): cui.Color
```

Resolve a semantic token to its current RGBA (literal colors pass through).

### `token_color`

```titan
function token_color(ui: cui.Context, token: cui.Token): cui.Color
```

Current RGBA of a `cui.TOKEN_*`.

### `oklch`

```titan
function oklch(l: float, c: float, h_degrees: float, alpha: float?): cui.Color
```

Color from OKLCH (lightness 0..1, chroma, hue in degrees).

- `alpha`: Opacity 0..1 (default 1).

### `mix`

```titan
function mix(a: cui.Color, b: cui.Color, t: float): cui.Color
```

Mix two colors in OKLab (`t` = 0 gives `a`, 1 gives `b`).

### `alpha`

```titan
function alpha(color: cui.Color, multiplier: float): cui.Color
```

Multiply a color's opacity.

### `TextMetrics`

```titan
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

```titan
function measure_text(ui: cui.Context, text: string, size: float?, font: integer?): TextMetrics
```

Measure text.

- `text`: Text to measure.
- `size`: Size in points (default the theme body size).
- `font`: Font role (default `cui.FONT_BODY`).

### `load_font`

```titan
function load_font(ui: cui.Context, data: string): integer?
```

Load a TrueType/OpenType font from bytes (CUI copies them).

Returns: Font id, or nil on failure.

### `set_font_role`

```titan
function set_font_role(ui: cui.Context, role: integer, font: integer)
```

Use `font` for a built-in role (`cui.FONT_BODY`, ...).

### `add_font_fallback`

```titan
function add_font_fallback(ui: cui.Context, font: integer, fallback: integer)
```

Look up glyphs missing from `font` in `fallback`.

### `Theme`

```titan
record Theme
end
```

Borrowed view of the active theme; edits apply on the next frame.

### `get`

```titan
function get(ui: cui.Context): Theme
```

The active theme of a context.

### `Theme:color`

```titan
function Theme:color(token: cui.Token): cui.Color
```

Color of a token in this theme.

### `Theme:set_color`

```titan
function Theme:set_color(token: cui.Token, color: cui.Color)
```

Replace the color of a token.

### `Theme:radius_control`

```titan
function Theme:radius_control(): float
```

Corner radius of buttons and inputs (default 10).

### `Theme:set_radius_control`

```titan
function Theme:set_radius_control(v: float)
```

Set the corner radius of buttons and inputs.

### `Theme:radius_panel`

```titan
function Theme:radius_panel(): float
```

Corner radius of menus and popovers (default 14).

### `Theme:set_radius_panel`

```titan
function Theme:set_radius_panel(v: float)
```

Set the corner radius of menus and popovers.

### `Theme:radius_surface`

```titan
function Theme:radius_surface(): float
```

Corner radius of cards and dialogs (default 18).

### `Theme:set_radius_surface`

```titan
function Theme:set_radius_surface(v: float)
```

Set the corner radius of cards and dialogs.

### `Theme:control_height`

```titan
function Theme:control_height(size: cui.ControlSize): float
```

Control height for `cui.SIZE_SM`, `cui.SIZE_MD`, or `cui.SIZE_LG` (30/36/44).

### `Theme:set_control_height`

```titan
function Theme:set_control_height(size: cui.ControlSize, v: float)
```

Set a control height.

### `Theme:text_size`

```titan
function Theme:text_size(level: integer): float
```

Text size by level: 1 xs, 2 sm, 3 body, 4 lg (11/12/13/15).

### `Theme:set_text_size`

```titan
function Theme:set_text_size(level: integer, v: float)
```

Set a text size by level (1 xs, 2 sm, 3 body, 4 lg).

### `Theme:heading_size`

```titan
function Theme:heading_size(level: integer): float
```

Heading size by level 1..4 (36/28/22/17).

### `Theme:set_heading_size`

```titan
function Theme:set_heading_size(level: integer, v: float)
```

Set a heading size by level 1..4.

### `Theme:motion`

```titan
function Theme:motion(): float
```

Motion factor: 1 normal, 0 reduced, above 1 slow motion.

### `Theme:set_motion`

```titan
function Theme:set_motion(v: float)
```

Set the motion factor.

### `Theme:font_scale`

```titan
function Theme:font_scale(): float
```

User text scale multiplier (default 1).

### `Theme:set_font_scale`

```titan
function Theme:set_font_scale(v: float)
```

Set the user text scale multiplier.

