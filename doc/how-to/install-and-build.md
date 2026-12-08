# Install and build

## Install the rock

```sh
luarocks install titan-cui
```

The rock needs Titan 0.6.5 or newer (below 0.7). It builds CUI from its vendored sources with the Titan toolchain itself (no CMake, no browser tools) and publishes `cui.so` + `cui.a` (`cui.dll` on Windows) into the Titan SDK, with CUI's license and the notices of the fonts, icons and libraries it embeds. Remove it with `titan-uninstall titan-cui`.

System packages needed to build on Linux and the BSDs (headers only: the programs you build never link these libraries, see [Linux window backends](../explanation/linux-backends.md)):

| System | Packages |
| --- | --- |
| Debian/Ubuntu | `libx11-dev libwayland-dev libxkbcommon-dev wayland-protocols libwayland-bin` |
| Fedora | `libX11-devel wayland-devel libxkbcommon-devel wayland-protocols-devel` |
| macOS, Windows (MSYS2 CLANG64) | none beyond the Titan toolchain |

The build compiles the backends whose headers `pkg-config` finds and says which (`libcui: window backends wayland, x11, headless`); the headless backend is always there. Set `CUI_REQUIRE_BACKENDS=wayland,x11` to make a missing one an error. When the headers live outside the default paths, point `pkg-config` at them (`PKG_CONFIG_PATH=...`) or set `CUI_LINUX_CFLAGS` (with `CUI_LINUX_BACKENDS=wayland,x11` naming what they cover). Such flags are split into words as a POSIX shell splits them: quote or backslash-escape a path with blanks, and write an option joined to its value or separately (`-I/opt/x11/include` or `-I /opt/x11/include`). With Homebrew on Linux, list both `lib/pkgconfig` and `share/pkgconfig` (X11's `xproto.pc` lives in the latter).

## Choose a window backend

On Linux and the BSDs, one `cui` provider holds the Wayland, X11 and headless backends, and each program chooses when it opens its window:

1. `cui.app.create{ backend = "wayland" }` (or `"x11"`, `"headless"`), else
2. the `CUI_BACKEND` environment variable, else
3. the first that opens a window of Wayland (when `WAYLAND_DISPLAY` is set or `$XDG_RUNTIME_DIR/wayland-0` exists), X11 (when `DISPLAY` is set) and headless. When one is passed over, a line on stderr says why (`CUI_QUIET=1` silences it).

A backend named in 1 or 2 that cannot open a window makes `cui.app.create` raise, with the reason. `app:backend()` returns the chosen one. The headless backend simulates windows in memory: `CUI_SCREENSHOT` works, and offscreen `cui.Context`s work everywhere.

`CUI_PLATFORM` selects a different provider at build time: `linux` (the default on Linux and the BSDs), a single backend (`x11`, `wayland` or `headless`, which link that window system's libraries the usual way), `cocoa` (macOS) or `win32` (Windows). The build refuses other hosts.

```sh
CUI_PLATFORM=headless luarocks install titan-cui
```

## Build an application

Dynamic (the default):

```sh
titanc -o build --exe build/app main
```

Static (`--static`) needs no extra flags: the provider records the system libraries it links (`titanc --export-lib`, `--export-framework` on macOS), and titanc links them for you. On Linux those are only `libdl`, `libm` and the thread library, so one static program runs on Wayland, X11 and machines without a display.

```sh
titanc --static -o build --exe build/app main
```

A provider built for a single backend records that backend's libraries (for example `X11` for `CUI_PLATFORM=x11`); when they live outside the linker's default paths, pass their directory with `-L`.

## Work on titan-cui itself

```sh
make build                    # vendored CUI + the cui provider
make lint                     # strict lint: provider, tests, examples as outside consumers
make test                     # provider tests (once more on the bounded poll) and example tests
make examples                 # examples built dynamically and statically
make screenshot               # CUI_SCREENSHOT PNG for every example
make c-test                   # tests/c: waking, waiting in the host's loop, choosing a backend
make audit-linux              # nothing linked needs a window system's library; one static program on every backend
CUI_TEST_BACKEND=wayland make test screenshot
CUI_PLATFORM=headless make build test screenshot
make browser stage-browser    # the browser provider and its dist/browser payload (wasi-sdk 34, browser SDK)
make lint-browser             # the browser modules for --target browser
make browser-offscreen-test   # every provider suite that is not native-only, on the browser target in Node
make browser-test             # the examples and browser test apps in headless Chromium (TITAN_CHROME)
make vendor-test              # CUI's own suite on the patched sources (CMake; maintainers)
make self-test                # flag splitting, archiver response files, package-smoke's preflight refusals
```

Outputs go to `build/<platform>-<profile>/`; `make BUILD=<dir>` changes the root. `lint`, `test`, `examples` and `screenshot` first bring the vendored CUI archive and the provider up to date with the current sources (`titanc --incremental`, so an unchanged tree compiles nothing), and builds sharing an output directory take turns through a lock, so `make -j4 build test examples` is safe.

Window tests never use your desktop's display. They run on `CUI_TEST_BACKEND`: `x11` (the default when `xvfb-run` exists) inside an Xvfb server of their own, started with `-noreset` because Xvfb otherwise resets when its last client disconnects and refuses the next connection; `wayland` inside a headless `cage` compositor of their own; or `headless`. Each run gets an empty private `XDG_RUNTIME_DIR`. `CUI_USE_DISPLAY=1` runs on your display instead. Set `CUI_REQUIRE_APP=1` to make a missing window backend a test failure instead of a skip, and `CUI_ASAN=1` to build `c-test` with AddressSanitizer and UBSan (with `clang` unless `CC` says otherwise).
