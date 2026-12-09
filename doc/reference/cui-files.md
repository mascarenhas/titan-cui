# `cui.files` reference

`cui.files` is native-only and offers standalone image and font loading from paths and PNG saving. For portable assets, use `draw.create_image` or `theme.load_font` with bytes; other native APIs (such as `App:file_dialog`, `open_url`, `CUI_SCREENSHOT`, and file/system emoji helpers) can also touch the filesystem.

```titan signature
local files = import "cui.files"
```

## Declarations

### `load_image`

```titan signature
function load_image(ui: cui.Context, path: string): draw.Image?
```

Load a PNG or JPEG file into an image (stb_image).

- `path`: UTF-8 file path.

Returns: Image, or nil when the file cannot be read or decoded.

### `load_font`

```titan signature
function load_font(ui: cui.Context, path: string): integer?
```

Load a TrueType/OpenType font file.

- `path`: UTF-8 file path.

Returns: Font id (see `theme.set_font_role`), or nil on failure.

### `save_png`

```titan signature
function save_png(path: string, rgba: string, width: integer, height: integer): boolean
```

Write straight RGBA pixels as a PNG file (`ui:render_rgba()`, `app:screenshot().rgba`).

- `path`: Output path.
- `rgba`: Exactly `width * height * 4` bytes, rows top to bottom.
- `width`: Width in pixels.
- `height`: Height in pixels.

Returns: True when written.

