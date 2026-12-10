# titan-cui

Titan bindings to [CUI](https://github.com/yappologistic/CUI), an
immediate-mode C99 GUI library with about 200 modern components, embedded
fonts and icons, OpenGL and software rendering.

```titan module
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
- **One provider, many modules:** four pure-Titan high-level model modules
  (`cui.views` for managed trees, tables/grids and lists, `cui.kanban`,
  `cui.forms`, `cui.commands`) layered over eight core modules (`cui`,
  `cui.app`, `cui.layout`, `cui.theme`, `cui.draw`, `cui.icons`, the
  native-only `cui.files`, the browser-only `cui.web`) and eleven component
  modules generated from CUI's own catalog (`cui.controls`, `cui.inputs`,
  `cui.navigation`, `cui.overlay`, `cui.data`, `cui.charts`, `cui.planning`,
  `cui.devtools`, `cui.ai`, `cui.instruments`, `cui.social`), with a
  reference page per module; the few parts of CUI's API left out (and why)
  are listed in `gen/coverage.json`.
- **Native windows:** on Linux and the BSDs the default provider holds a
  headless backend (no display) plus Wayland and X11 when their development
  headers were found at build time, and each program picks one when it opens
  its window; Cocoa on macOS and Win32 on Windows. That provider loads the
  window systems' libraries at run time, so one `--static` binary runs on
  every backend it includes.
- **Browser:** the companion rock `titan-cui-browser` runs the same programs
  in a web page (WebGL2, with a Canvas 2D fallback).
- **Titan callbacks and async:** paint functions, input hooks and other CUI
  callbacks are ordinary Titan closures, and an idle window waits inside the
  async scheduler, so timers, sockets and SQLite run beside the interface.

The manual is in [`doc/`](doc/index.md).

## Installing

titan-cui needs Titan 0.6.5 or newer (below 0.7) and LuaRocks for Lua 5.5:

```sh
luarocks install titan-cui        # or, from a checkout: luarocks make titan-cui-0.2.0-1.rockspec
titan-uninstall titan-cui         # removes the rock and the published provider
```

The rock builds CUI from the vendored sources with `titanc` itself: no CMake,
no WebAssembly toolchain. It publishes `lib/titan/0.6/cui.so` and `cui.a`
(`cui.dll` on Windows) with CUI's license and notices, and no headers.

On Linux and the BSDs the default provider always has the headless backend;
to include Wayland and X11 the build needs `pkg-config`, their development
headers and, for Wayland, `wayland-scanner` with wayland-protocols 1.31 or
newer (headers and protocol files only: the programs you build load the
system libraries at run time):

| System | Packages |
| --- | --- |
| Debian / Ubuntu | `pkg-config libx11-dev libwayland-dev libxkbcommon-dev wayland-protocols libwayland-bin` |
| Fedora | `pkgconf libX11-devel wayland-devel libxkbcommon-devel wayland-protocols-devel` |
| macOS, Windows (MSYS2 CLANG64) | none beyond the Titan toolchain |

A backend whose headers `pkg-config` cannot find is left out (the build says
which ones it compiled; `CUI_REQUIRE_BACKENDS=wayland,x11` makes that an
error). With Homebrew on Linux, list both `lib/pkgconfig` and
`share/pkgconfig` (X11's `xproto.pc` lives in the latter):
`PKG_CONFIG_PATH=/home/linuxbrew/.linuxbrew/lib/pkgconfig:/home/linuxbrew/.linuxbrew/share/pkgconfig`.
On Linux and the BSDs OpenGL is loaded at run time too, so no GL headers or
libraries are needed (macOS links its OpenGL framework, Windows
`opengl32`); without usable OpenGL CUI falls back to its software renderer.

A program chooses its backend with `cui.app.create { backend = "x11" }`; an
unset or `"auto"` option defers to the `CUI_BACKEND` environment variable;
when that is unset or `auto` too, it tries Wayland when a
Wayland display is available (`WAYLAND_DISPLAY`, or a `wayland-0` socket in
`XDG_RUNTIME_DIR`), then X11 when `DISPLAY` is set, then headless, and
says once on stderr why it passed one over (`CUI_QUIET=1` silences that). See
[Install and build](doc/how-to/install-and-build.md) and
[Linux window backends](doc/explanation/linux-backends.md).

## Linking applications

Dynamic builds need no extra flags, and neither do `--static` builds on
Linux, macOS and the BSDs: the provider records the system libraries it needs
(for the default Linux provider only `libdl`, `libm` and the thread library),
and `titanc` links them:

```sh
titanc -o build --exe build/app app
titanc --static -o build --exe build/app app   # not on Windows
```

For a single-backend provider (`CUI_PLATFORM=x11` or `wayland`) whose
libraries live outside the linker's default paths, add `-L`. Windows builds
always use `cui.dll`; `--static` executables are a Unix feature of Titan.

## In the browser

The companion rock `titan-cui-browser` builds the same programs for a web
page. It needs the Titan browser SDK (`titan-browser`) and wasi-sdk 34
(browser programs also need Binaryen 133, like any Titan browser build), and
publishes the WebAssembly provider `lib/titan-browser/0.6/cui.a` plus the host
bindings modules in `lib/titan-browser/0.6/cui/`:

```sh
luarocks install titan-cui-browser
titanc -T browser --tree examples/todo-cui -o out --exe out/todo-cui.mjs main
cp -r "$(titanc --print-root)/lib/titan-browser/0.6/cui" out/
cp examples/web/todo-cui/index.html out/
```

The page lends the app a canvas and a textarea and composes the generated
bindings; [`examples/web/todo-cui/index.html`](examples/web/todo-cui/index.html), copied
above, is a complete page. Serve `out/` as described in
[Build and host a browser app](doc/how-to/browser.md), which also covers the
grant sets, serving headers, `titan-browser-run` and the playground.

## Building from a checkout

The build, test and example targets wrap `scripts/build_cui.lua` and write to
`build/<platform>-<profile>/` (`BUILD=dir` changes the root, `OUTPUT=dir` picks
an exact directory, `CUI_PLATFORM=headless` a single-backend provider):

```sh
make build           # vendored CUI (libcui-<platform>.a) + the cui provider
make lint            # strict lint: provider, tests, examples as outside consumers
make test            # every test executable; on Linux on CUI_TEST_BACKEND (x11 in a private Xvfb
                     #   when xvfb-run is installed, else headless; wayland in a private cage compositor)
make examples        # every example program, dynamic (STATIC=1: --static too, Unix; EXAMPLE=name: one)
make screenshot      # each example with the software renderer, CUI_SCREENSHOT into build/<...>/shots/
                     #   (animated examples pass --snapshot for a fixed model; todo-cui a fresh database)
make site-shots      # the screenshots as site/public/shots/*.webp for the documentation site
make c-test          # tests/c: waking, waiting in the host's event loop, choosing a backend
make audit-linux     # no window-system library is linked (provider, hello-cui dynamic and --static);
                     #   that --static program draws on each compiled backend with an available test display
make check-sources   # scripts/cui_sources.lua against vendor/cui/CMakeLists.txt
make gen-check       # generated files, the C declaration model, the pinned Phase 2 API and the
                     #   reference headings up to date
make api-contract    # purity and outside-consumer type/qualifier checks on native and browser providers
make doc-check       # the titan code blocks of README, doc/ and the skill (all but explicit nocheck):
                     #   signatures against the API, modules and fragments linted for their targets
make self-test       # build script, package-smoke preflight, bindings and component generator checks
make size-report     # sizes against the profile's baselines in tools/size_budget.lua (size-report-browser too)
make browser         # the browser provider (wasi-sdk 34 and the titan-browser SDK)
make stage-browser   # browser cui.a, bindings and licenses into dist/browser
make lint-browser    # strict lint of the browser modules, and of the examples on the browser provider
make browser-examples # every example as a deployed page in build/browser-<profile>/www/<example>/
make browser-test    # the example pages and test apps in headless Chromium (CASES="ID ..." to pick)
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
are linked with. The build script accepts Linux, the BSDs (FreeBSD, NetBSD,
OpenBSD, DragonFly), macOS and Windows, and refuses any other host; the CI
matrix runs Linux, macOS and Windows.

## Vendored CUI

`vendor/cui/` is CUI 1.5.0 (commit `094e16c2`) with the patches in
[`patches/`](patches/series) applied; [`vendor/cui/VENDOR.md`](vendor/cui/VENDOR.md)
records the details. The patches are written for upstream submission:

- `0001-platform-headless-backend.patch`: `CUI_PLATFORM=headless`, the app
  layer with no window system (Linux and the BSDs).
- `0002-code-titan-lua-highlighting.patch`: Lua and Titan syntax colors in
  the code block, code editor and diff viewer.
- `0003-app-split-pump-and-wake.patch`: the frame loop split into present,
  wait and begin; a thread-safe `cui_app_wake`; and a prepare/dispatch poll
  protocol so a host event loop (here libuv) does the waiting.
- `0004-linux-runtime-backends.patch`: `CUI_PLATFORM=linux`, Wayland, X11
  and headless in one library, chosen at run time, with the system libraries
  loaded with `dlopen`.
- `0005-render-gl-shader-sources.patch`: `cui_gl_shader_source`, the OpenGL
  renderer's shaders for other GL hosts (the browser presenter).
- `0006-catalog-implicit-int.patch`: the API catalog reads declarations with
  a bare `unsigned` or `signed` correctly (`gen/cui-api.json`).
- `0007-contexts-share-no-scratch.patch`: contexts on different threads share
  no scratch state (the file browser's sort, the signature pad's stroke ends,
  a month calendar's own month, the glyph and shadow tables).
- `0008-tree-table-row-clicked.patch`: `cui_tree_table_row_clicked`,
  reporting clicks on any tree table row (including the row that already has
  the cursor).

Maintainers re-vendor with `make vendor` (or check with `make vendor-verify`),
which needs git and Python 3; users never do.

## License

titan-cui is MIT licensed ([`LICENSE`](LICENSE)). The `cui` provider embeds
CUI (MIT) and the fonts, icons and libraries CUI bundles; see
[`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md).
