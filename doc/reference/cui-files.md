# `cui.files` reference

Path-based helpers (native targets in this release). Every other module works on bytes, so programs that do not import `cui.files` link no filesystem code. Upstream CUI still writes `CUI_SCREENSHOT` PNGs with C stdio inside the native app layer.

```titan
local files = import "cui.files"
```

## Declarations

### `load_image`

```titan
function load_image(ui: cui.Context, path: string): draw.Image?
```

Load a PNG or JPEG file into an image (stb_image).

- `path`: UTF-8 file path.

Returns: Image, or nil when the file cannot be read or decoded.

### `load_font`

```titan
function load_font(ui: cui.Context, path: string): integer?
```

Load a TrueType/OpenType font file.

- `path`: UTF-8 file path.

Returns: Font id (see `theme.set_font_role`), or nil on failure.

### `save_png`

```titan
function save_png(path: string, rgba: string, width: integer, height: integer): boolean
```

Write straight RGBA pixels as a PNG file (`ui:render_rgba()`, `app:screenshot().rgba`).

- `path`: Output path.
- `rgba`: Exactly `width * height * 4` bytes, rows top to bottom.
- `width`: Width in pixels.
- `height`: Height in pixels.

Returns: True when written.

