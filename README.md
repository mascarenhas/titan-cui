# titan-cui

Titan bindings to [CUI](https://github.com/yappologistic/CUI), an
immediate-mode C99 GUI library with about 200 modern components, embedded
fonts and icons, OpenGL and software rendering.

```titan
local cui = import "cui"
local app = import "cui.app"
local layout = import "cui.layout"
local controls = import "cui.controls"

function main(_args: {string}): integer
  const a = app.create { title = "Hello, CUI", width = 480, height = 360 }
  defer a:close()
  local clicks = 0
  a:run(function(ui: cui.Context)
    layout.column { ui = ui, pad = 32.0, gap = 16.0, width = cui.FILL, body = function()
      controls.heading(ui, "Hello, CUI", 2)
      if controls.button { ui = ui, label = "Click me", variant = cui.BUTTON_PRIMARY } then
        clicks = clicks + 1
      end
      controls.text(ui, "Clicked " .. clicks .. " times")
    end }
  end)
  return 0
end
```

- **Header-free:** applications import `cui.*` modules and never write
  `foreign import`; the provider embeds CUI, so there is nothing else to link
  for dynamic builds.
- **One provider, many modules:** `cui` (types, `Context`, colors, sizes,
  enums), `cui.app` (windows), `cui.layout`, `cui.theme`, `cui.draw` (custom
  paint), `cui.icons` (Lucide), `cui.controls`, `cui.inputs`, `cui.overlay`,
  and the native-only `cui.files`.
- **Native windows:** X11 (Linux and the BSDs, default), Wayland, Cocoa
  (macOS), Win32 (Windows), and a headless backend for machines without a
  display. The browser companion is the separate `titan-cui-browser` rock.

The manual is in [`doc/`](doc/index.md) (published at <https://cui.titan-lang.dev>).

## Installing

titan-cui needs Titan 0.6.4 or newer in the 0.6 series and LuaRocks for Lua 5.5:

```sh
luarocks install titan-cui        # or, from a checkout: luarocks make titan-cui-0.1.0-1.rockspec
titan-uninstall titan-cui         # removes the rock and the published provider
```

The rock builds CUI from the vendored sources with `titanc` itself: no CMake,
no WebAssembly toolchain. It publishes `lib/titan/0.6/cui.so` and `cui.a`
(`cui.dll` on Windows) and no headers.

System packages for the window backend:

| Backend | Select with | Debian / Ubuntu | Fedora |
| --- | --- | --- | --- |
| X11 (Linux default) | — | `libx11-dev` | `libX11-devel` |
| Wayland | `CUI_PLATFORM=wayland` | `libwayland-dev libwayland-bin libxkbcommon-dev wayland-protocols` | `wayland-devel libxkbcommon-devel wayland-protocols-devel` |
| Headless (no display; Linux, FreeBSD, NetBSD, OpenBSD, DragonFly BSD) | `CUI_PLATFORM=headless` | — | — |
| Cocoa (macOS) | — | — | — |
| Win32 (Windows, MSYS2 CLANG64) | — | — | — |

X11 and Wayland flags come from `pkg-config`; when the headers live elsewhere
set `PKG_CONFIG_PATH`, or pass the flags directly with `CUI_X11_CFLAGS` /
`CUI_X11_LIBS` (`CUI_WAYLAND_CFLAGS` / `CUI_WAYLAND_LIBS`). Both are split into
words the way a POSIX shell splits them, so a prefix with blanks can be quoted
or backslash-escaped (as `pkg-config` does), and an option may be joined to
its value or separate: `CUI_X11_LIBS='-L "/opt/my x11/lib" -l X11'` and
`CUI_X11_LIBS='-L/opt/my\ x11/lib -lX11'` are the same. With Homebrew on
Linux, list both `lib/pkgconfig` and `share/pkgconfig` (X11's `xproto.pc` lives
in the latter):
`PKG_CONFIG_PATH=/home/linuxbrew/.linuxbrew/lib/pkgconfig:/home/linuxbrew/.linuxbrew/share/pkgconfig`.
OpenGL is loaded at run time, so no GL headers or libraries are needed; without
a usable GPU CUI falls back to its software renderer.

## Linking applications

Dynamic builds need no extra flags:

```sh
titanc -o build --exe build/app app
```

With Titan 0.6.4, a `--static` build must name the window system libraries
itself (`lua scripts/build_cui.lua print-static-libs` prints them for the
current platform):

| Platform | Extra `--static` flags |
| --- | --- |
| X11 | `-l X11 -l m -l dl -l pthread` |
| Wayland | `-l wayland-client -l wayland-egl -l wayland-cursor -l xkbcommon -l m -l dl -l pthread` |
| Headless | `-l m -l pthread` |
| macOS | `--ldflag=-framework --ldflag=Cocoa --ldflag=-framework --ldflag=QuartzCore --ldflag=-framework --ldflag=OpenGL` |

```sh
titanc --static -l X11 -l m -l dl -l pthread -o build --exe build/app app
```

Windows builds always use `cui.dll`.

## Building from a checkout

All targets wrap `scripts/build_cui.lua` and write to
`build/<platform>-<profile>/` (`BUILD=dir` changes the root, `OUTPUT=dir` picks
an exact directory, `CUI_PLATFORM=headless` another backend):

```sh
make build           # vendored CUI (libcui-<platform>.a) + the cui provider
make lint            # strict lint: provider, tests, examples as outside consumers
make test            # build and run every test executable (on X11 under xvfb-run when installed;
                     #   CUI_USE_DISPLAY=1 uses $DISPLAY instead)
make examples        # hello-cui and todo-cui, dynamic and --static
make screenshot      # CUI_SCREENSHOT proof for each example into build/<...>/shots/
make check-sources   # scripts/cui_sources.lua against vendor/cui/CMakeLists.txt
make gen-check       # generated enums and icons up to date with gen/cui-api.json
make self-test       # flag splitting, archiver response files, package-smoke's preflight refusals
make lint-browser    # shared modules linted for --target browser; needs the browser SDK and
                     #   WASI_SDK_PATH (wasi-sdk 34, to parse the C headers), else reports "skipped"
```

`lint`, `test`, `examples` and `screenshot` first bring `libcui` and the
provider up to date with the current sources, so an edited C file or header is
always what they use. That step goes through `titanc --incremental`: when
nothing changed it compiles nothing and leaves the archive untouched. Builds
that share an output directory take turns (a lock in
`<out>/.build_cui.lock`), so `make -j4 build test examples` is safe.

`TITAN_BUILD_PROFILE` (`production` or `validation`) and `TITAN_JOBS` are
honored. CUI is compiled with Titan's own C flags for the profile (through
`titanc -c --c-source`), so its objects always match the Titan objects they
are linked with. The build runs on Linux, the BSDs (FreeBSD, NetBSD, OpenBSD,
DragonFly), macOS and Windows, and refuses any other host.

## Vendored CUI

`vendor/cui/` is CUI 1.5.0 (commit `094e16c2`) with the patches in
[`patches/`](patches/series) applied; [`vendor/cui/VENDOR.md`](vendor/cui/VENDOR.md)
records the details. The patches are written for upstream submission:

- `0001-platform-headless-backend.patch`: `CUI_PLATFORM=headless`, the app
  layer with no window system (Linux and the BSDs).
- `0002-code-titan-lua-highlighting.patch`: Lua and Titan syntax colors in
  the code block, code editor and diff viewer.

Maintainers re-vendor with `make vendor` (or check with `make vendor-verify`),
which needs git and Python 3; users never do.

## License

titan-cui is MIT licensed ([`LICENSE`](LICENSE)). The `cui` provider embeds
CUI (MIT) and the fonts, icons and libraries CUI bundles; see
[`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md).
