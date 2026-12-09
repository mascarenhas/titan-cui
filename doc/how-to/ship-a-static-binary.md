# Ship a static binary

On Unix, `titanc --static` links Titan providers (including `cui.a`) into a single executable (it is not the system linker's `-static`). On Linux and the BSDs, the default `linux` provider always includes headless and can include Wayland and X11 when their build prerequisites are available; a compatible Unix static executable can open on each included backend, loading window-system libraries on demand.

## Link the executable

Pass `--static` to `titanc` with no `-l` or `-framework` flags of your own:

```sh
titanc --static -o build --exe build/app main
```

When `titan-cui` was installed on Unix, its provider recorded the system libraries it requires through `titanc --export-lib` (and `--export-framework` on macOS). `titanc --static` reads that metadata from `cui.a` and adds those flags automatically.

If you intentionally built a single-backend provider (`CUI_PLATFORM=x11` or `CUI_PLATFORM=wayland`) against libraries outside the linker's default search paths, pass their directory with `-L`.

## Check what it links

Inspect the finished binary to verify its dynamic library dependencies:

```sh
# Linux
ldd build/app
readelf -d build/app | grep NEEDED

# macOS
otool -L build/app
```

CUI provider's declared link inputs per platform (in addition to Titan and application dependencies):

| Platform | Provider | CUI provider's declared link inputs (in addition to Titan/app dependencies) | Window-system libraries |
| --- | --- | --- | --- |
| Linux, BSD | `linux` (default) | `libdl`, `libm`, `libpthread` | none at link time; opened with `dlopen` on demand |
| Linux, BSD | `headless` | `libm`, `libpthread` | none |
| Linux, BSD | `x11` / `wayland` (single-backend) | `libX11` or `libwayland-client`, `libwayland-egl`, `libwayland-cursor`, `libxkbcommon`, plus `libm`, `libdl`, `libpthread` | linked directly |
| macOS | `cocoa` | `Cocoa`, `QuartzCore`, `OpenGL` frameworks | Cocoa |

Windows is DLL-only (`cui.dll` on MSYS2 CLANG64, linking `user32`, `gdi32`, `opengl32`, `shell32`, `imm32`, `dwmapi`, `comdlg32`, and `ole32`); `titanc --static` applies to native Unix targets.

On the default Linux provider, `readelf -d` should show no `libX11`, `libwayland-client`, `libGL`, or `libEGL`. When an OpenGL library is absent on the target machine, CUI falls back to its software renderer automatically. In a `titan-cui` checkout, `make audit-linux` verifies that no object in the archive, the provider, or the `hello-cui` example (dynamic and `--static`) references a window-system library directly and exercises the compiled backends whose test runners are available.

## Choose the window backend at run time

On Linux and the BSDs, the default `linux` provider always includes headless and can include Wayland and X11 when their build prerequisites were available at build time, picking one each time `app.create` runs (see [Linux window backends](../explanation/linux-backends.md)):

1. An explicit non-`"auto"` `backend` option passed to `app.create` (`"wayland"`, `"x11"`, or `"headless"`).
2. Otherwise, a non-`"auto"` `CUI_BACKEND` environment variable.
3. Otherwise (unset, empty, or `"auto"`), automatic mode tries only compiled, environment-indicated displays before headless: Wayland (when `WAYLAND_DISPLAY` is set or `$XDG_RUNTIME_DIR/wayland-0` exists), then X11 (when `DISPLAY` is set), then headless.

Failed attempts during automatic selection are reported once per reason on stderr; set `CUI_QUIET=1` to silence them. If you name a specific non-`"auto"` backend in `app.create` or `CUI_BACKEND` and it cannot open, `app.create` raises `cui.Error` (`app.create`) with the reason instead of falling back.

Query the chosen backend with `window:backend()`:

```titan fragment
const window = app.create { title = "Tool", width = 640, height = 400, backend = "headless" }
defer window:close()
const active = window:backend()
if active == "headless" then
  window:quit()
end
```

## Run without a display

Use the headless backend on servers, build machines, and containers with no display server:

```sh
CUI_BACKEND=headless ./build/app
```

To capture a screenshot and exit without a display, combine it with `CUI_SCREENSHOT`:

```sh
CUI_BACKEND=headless CUI_SCREENSHOT=out.png ./build/app
```

CUI attempts to write `out.png` after `CUI_SCREENSHOT_FRAMES` presented frames (default 90), then exits its frame loop. Because the `linux` provider links neither X11 nor Wayland libraries, the binary starts even on minimal images where those libraries are not installed.
