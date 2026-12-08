# Changelog

## 0.1.0 (unreleased)

First release of titan-cui: Titan bindings to [CUI](https://github.com/yappologistic/CUI)
1.5.0, an immediate-mode C99 GUI library.

- One `cui` provider with header-free modules: `cui`, `cui.app`, `cui.layout`,
  `cui.theme`, `cui.draw`, `cui.icons`, `cui.controls`, `cui.inputs`,
  `cui.overlay` and the native-only `cui.files`. Applications never write
  `foreign import`.
- Native windows on Linux (X11, or Wayland with `CUI_PLATFORM=wayland`),
  macOS (Cocoa) and Windows (Win32), plus a headless backend for machines
  without a display (`CUI_PLATFORM=headless`, Linux and the BSDs).
- One open window per process: `app.create` raises `app.active` while another
  `App` is open (CUI keeps a single current window and OpenGL context).
  Offscreen contexts are unlimited.
- Builds with LuaRocks and Titan alone: no CMake, no WebAssembly toolchain.
- Vendored CUI patches, kept for upstream submission: a headless app backend,
  and Lua and Titan syntax colors in the code block, code editor and diff
  viewer.
- Examples: `hello-cui` and `todo-cui` (SQLite persistence with `titan.sqlite3`).
