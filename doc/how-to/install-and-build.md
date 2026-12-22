# Install and build

## Install the rock

```sh
luarocks install titan-cui
```

The rock needs Titan 0.7.x (`titan ~> 0.7`). It builds CUI from its vendored sources with `clang` and `titanc` (no CMake, no browser tools) and publishes `cui.so` + `cui.a` (`cui.dll` on Windows) into the Titan SDK, with CUI's license and the notices of the fonts, icons and libraries it embeds. Remove it with `titan-uninstall titan-cui`.

On Linux and the BSDs the headless backend is always built. To include Wayland and X11, the build needs `pkg-config`, their development headers and, for Wayland, `wayland-scanner` with wayland-protocols 1.31 or newer. These are build-time files only: programs built with the default provider never link the window systems' libraries, see [Linux window backends](../explanation/linux-backends.md).

| System | Packages |
| --- | --- |
| Debian/Ubuntu | `pkg-config libx11-dev libwayland-dev libxkbcommon-dev wayland-protocols libwayland-bin` |
| Fedora | `pkgconf libX11-devel wayland-devel libxkbcommon-devel wayland-protocols-devel` |
| macOS, Windows (MSYS2 CLANG64) | none beyond the Titan toolchain |

The build compiles the backends whose headers `pkg-config` finds and says which (`libcui: window backends wayland, x11, headless`); the headless backend is always there. Set `CUI_REQUIRE_BACKENDS=wayland,x11` to make a missing one an error. When the headers live outside the default paths, point `pkg-config` at them (`PKG_CONFIG_PATH=...`) or set `CUI_LINUX_CFLAGS` (with `CUI_LINUX_BACKENDS=wayland,x11` naming what they cover). Such flags are split into words as a POSIX shell splits them: quote or backslash-escape a path with blanks, and write an option joined to its value or separately (`-I/opt/x11/include` or `-I /opt/x11/include`). With Homebrew on Linux, list both `lib/pkgconfig` and `share/pkgconfig` (X11's `xproto.pc` lives in the latter).

## Choose a window backend

On Linux and the BSDs, the default `cui` provider holds the headless backend plus Wayland and X11 when they were built, and each program chooses when it opens its window:

1. `cui.app.create{ backend = "wayland" }` (or `"x11"`, `"headless"`); an unset, empty or `"auto"` option goes on to
2. the `CUI_BACKEND` environment variable; when that is unset or `auto` too,
3. Wayland when a Wayland display is available (`WAYLAND_DISPLAY` is set or `$XDG_RUNTIME_DIR/wayland-0` exists), then X11 when `DISPLAY` is set, then headless. Each reason a backend is passed over is said once on stderr (`CUI_QUIET=1` silences it).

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

Static (`--static`, on Linux, macOS and the BSDs; Windows programs always use `cui.dll`) needs no extra `-l` or framework flags: the provider records the system libraries it links (`titanc --export-lib`, `--export-framework` on macOS), and titanc links them for you. On Linux those are only `libdl`, `libm` and the thread library, so one static program runs on every backend its provider includes, display or not.

```sh
titanc --static -o build --exe build/app main
```

A provider built for a single backend records that backend's libraries (for example `X11` for `CUI_PLATFORM=x11`); when they live outside the linker's default paths, pass their directory with `-L`.

## Work on titan-cui itself

```sh
make build                    # vendored CUI + the cui provider
make lint                     # strict lint: provider, tests, examples as outside consumers
make test                     # provider tests (once more on the bounded poll) and example tests
make examples                 # every example, dynamic (STATIC=1 adds --static on Unix; EXAMPLE=name builds one)
make screenshot               # CUI_SCREENSHOT PNG for every example (software renderer, --snapshot)
make c-test                   # tests/c: waking, waiting in the host's loop, choosing a backend
make audit-linux              # nothing linked needs a window system's library (provider, hello-cui dynamic and --static); B8 exercises the compiled backends with available test displays
CUI_TEST_BACKEND=wayland make test screenshot
CUI_PLATFORM=headless make build test screenshot
make browser stage-browser    # the browser provider and its dist/browser payload (wasi-sdk 34, browser SDK)
make lint-browser             # the browser modules for --target browser
make browser-offscreen-test   # every provider suite that is not native-only, on the browser target in Node
make browser-test             # the examples and browser test apps in headless Chromium (TITAN_CHROME)
make vendor-test              # CUI's own suite on the vendored fork sources (CMake; maintainers)
make self-test                # build script, package-smoke preflight, bindings and component generator checks
```

Outputs go to `build/<platform>-<profile>/`; `make BUILD=<dir>` changes the root. `lint`, `test`, `examples` and `screenshot` first bring the vendored CUI archive and the provider up to date with the current sources (`clang` with `-MMD` header depfiles and `titanc --incremental`, so an unchanged tree compiles nothing), and builds sharing an output directory take turns through a lock, so `make -j4 build test examples` is safe.

On Linux, window tests never use your desktop's display. They run on `CUI_TEST_BACKEND`: `x11` (the default when `xvfb-run` exists, otherwise `headless`) inside an Xvfb server of their own, started with `-noreset` because Xvfb otherwise resets when its last client disconnects and refuses the next connection; `wayland` inside a headless `cage` compositor of their own; or `headless`. Each run gets an empty private `XDG_RUNTIME_DIR`. `CUI_USE_DISPLAY=1` runs on your display instead. On macOS and Windows window tests run in the desktop session. Set `CUI_REQUIRE_APP=1` to make a missing window backend a test failure instead of a skip, and `CUI_ASAN=1` to build `c-test` with AddressSanitizer and UBSan (with `clang` unless `CC` says otherwise).
