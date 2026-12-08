# Install and build

## Install the rock

```sh
luarocks install titan-cui
```

The rock builds CUI from its vendored sources with the Titan toolchain itself (no CMake, no browser tools) and publishes `cui.so` + `cui.a` (`cui.dll` on Windows) into the Titan SDK. Remove it with `titan-uninstall titan-cui`.

System packages needed to build:

| Platform | Packages |
| --- | --- |
| Debian/Ubuntu (X11) | `libx11-dev` |
| Fedora (X11) | `libX11-devel` |
| Wayland (`CUI_PLATFORM=wayland`) | `libwayland-dev libxkbcommon-dev wayland-protocols` (+ `wayland-scanner`) |
| macOS, Windows (MSYS2 CLANG64) | none beyond the Titan toolchain |

When libX11 lives outside the default paths, point `pkg-config` at it (`PKG_CONFIG_PATH=...`) or set `CUI_X11_CFLAGS` / `CUI_X11_LIBS`. These are split into words as a POSIX shell splits them: quote or backslash-escape a path with blanks, and write an option joined to its value or separately (`-L/opt/x11/lib -lX11` or `-L /opt/x11/lib -l X11`). With Homebrew on Linux, list both `lib/pkgconfig` and `share/pkgconfig` (X11's `xproto.pc` lives in the latter).

## Choose a window backend

`CUI_PLATFORM` selects the backend at build time: `x11` (Linux/BSD default), `wayland`, `headless` (Linux, FreeBSD, NetBSD, OpenBSD and DragonFly BSD only; no window system: CI machines and build hosts), `cocoa` (macOS), `win32` (Windows). The build refuses hosts other than these.

```sh
CUI_PLATFORM=headless luarocks install titan-cui
```

A headless build still provides `cui.app`: windows are simulated in memory, `CUI_SCREENSHOT` works, and offscreen `cui.Context`s work on every backend.

## Build an application

Dynamic (the default):

```sh
titanc -o build --exe build/app main
```

Static executables (`--static`) on Titan 0.6.4 must also name the system libraries CUI uses, because static archives do not record them yet:

| Backend | Extra flags for `--static` |
| --- | --- |
| x11 | `-l X11 -l m -l dl -l pthread` |
| wayland | `-l wayland-client -l wayland-egl -l wayland-cursor -l xkbcommon -l m -l dl -l pthread` |
| headless | `-l m -l pthread` |
| cocoa | `--ldflag=-framework --ldflag=Cocoa --ldflag=-framework --ldflag=QuartzCore --ldflag=-framework --ldflag=OpenGL` |

```sh
titanc --static -l X11 -l m -l dl -l pthread -o build --exe build/app main
```

From a titan-cui checkout, `lua scripts/build_cui.lua print-static-libs` prints the list for your platform, as POSIX shell words (quoted where a path needs it).

## Work on titan-cui itself

```sh
make build                    # vendored CUI + the cui provider
make lint                     # strict lint: provider, tests, examples as outside consumers
make test                     # provider tests and example tests (Xvfb on X11)
make examples                 # examples built dynamically and statically
make screenshot               # CUI_SCREENSHOT PNG for every example
CUI_PLATFORM=headless make build test screenshot
make lint-browser             # shared modules for --target browser (needs the browser SDK and WASI_SDK_PATH)
make self-test                # flag splitting, archiver response files, package-smoke's preflight refusals
```

Outputs go to `build/<platform>-<profile>/`; `make BUILD=<dir>` changes the root. `lint`, `test`, `examples` and `screenshot` first bring the vendored CUI archive and the provider up to date with the current sources (`titanc --incremental`, so an unchanged tree compiles nothing), and builds sharing an output directory take turns through a lock, so `make -j4 build test examples` is safe. Window tests need a backend: under X11 they run inside their own Xvfb (started with `-noreset`, because Xvfb otherwise resets when its last client disconnects and refuses the next connection). Set `CUI_REQUIRE_APP=1` to make a missing window backend a test failure instead of a skip.
