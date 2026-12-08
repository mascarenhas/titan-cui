# Build and host a browser app

The same Titan sources that open a native window run in a web page. `cui.app` has one API on both targets; the browser presenter draws with WebGL2, or with CUI's software renderer on a Canvas 2D when WebGL2 is unavailable. This guide builds `examples/todo-cui` for the browser and hosts it.

## Requirements

- Titan 0.6.5 or later with the browser SDK (`titan-browser`), wasi-sdk 34 (`WASI_SDK_PATH`) and Binaryen 133.
- The rocks `titan-cui` and `titan-cui-browser`:

  ```sh
  luarocks install titan-cui
  luarocks install titan-cui-browser
  ```

  `titan-cui-browser` installs the WebAssembly provider `lib/titan-browser/0.6/cui.a` and the host bindings modules in `lib/titan-browser/0.6/cui/`.

## Build the image

```sh
titanc -T browser --tree examples/todo-cui -o out --exe out/todo-cui.mjs main
```

`out/` now holds `todo-cui.mjs`, `todo-cui.wasm`, `todo-cui.wasm.trace` (the trace table error messages use; the loader fetches it at startup), `todo-cui.wasm.map` (optional, for developer tools) and, because the app uses `titan.sqlite3`, `todo-cui.worker.mjs` and `todo-cui.sqlite3.wasm`. Deploy all of them next to the page. Builds use the browser SDK's build profile; set `TITAN_BUILD_PROFILE` to the same value if `titanc` reports a profile mismatch.

Copy the bindings modules next to the page:

```sh
cp -r "$(titanc --print-root)/lib/titan-browser/0.6/cui" out/
```

## Lend the page to the app

The app reaches the page only through the host bindings the page composes. Each module is generated from a `.d.ts` file in `src/web/` and grants a fixed set of members:

| Module | Grants | Use |
|---|---|---|
| `cui.bindings.mjs` | drawing and input on the canvas and textarea: style, focus, pointer capture, `getBoundingClientRect`, canvas size and contexts, the WebGL2 and Canvas 2D calls the presenters make | always |
| `cui-panel.bindings.mjs` | event delivery from a page-owned `canvas` and `textarea` (roots) | confined apps: no document access |
| `cui-page.bindings.mjs` | a container `root` the app fills with its own canvas and textarea: `ownerDocument`, `createElement`, `appendChild`, `remove` | trusted full-page apps |
| `cui-capture.bindings.mjs` | `readPixels` | `App:screenshot()` under WebGL2 |
| `cui-clipboard.bindings.mjs` | `Clipboard.writeText` on a `clipboard` root | copy and cut to the system clipboard |

Compose the base module with exactly one mount profile, and add capture or clipboard only when the app needs them. Approve each module's ambient prototypes with its own `requestedGlobalAnchors`.

### Confined panel (recommended)

The page creates the canvas and a hidden textarea (keyboard focus, text input and IME) and lends only those two elements. This is `examples/web/index.html`:

```html
<div id="app" style="position: relative; width: 100%; height: 100%">
  <canvas style="display: block; width: 100%; height: 100%"></canvas>
  <textarea></textarea>
</div>
<script type="module">
import create from "./todo-cui.mjs";
import * as cui from "./cui/cui.bindings.mjs";
import * as panel from "./cui/cui-panel.bindings.mjs";

const app = document.getElementById("app");
const roots = { canvas: app.querySelector("canvas"), textarea: app.querySelector("textarea") };
const { bindings, reflection } = cui.composeBindings([
  cui.createGenerated(roots, { allowAmbient: cui.requestedGlobalAnchors }),
  panel.createGenerated(roots, { allowAmbient: panel.requestedGlobalAnchors }),
]);
const instance = create({ bindings, reflection,
  vfs: { mounts: { "/data": { backend: "opfs", directory: "todo-cui" } } } });
await instance.initialize();
await instance.run(["--db", "/data/todo.sqlite3"]);
await instance.dispose();
</script>
```

The app styles the textarea itself (invisible, under the caret) and sets the canvas backing store to the canvas's CSS size times the device pixel ratio. The canvas keeps the page's layout; when the page leaves a dimension unsized, the app's `width`/`height` give the fallback CSS size.

### Full page

With `cui-page.bindings.mjs` instead of the panel profile, pass a container as `root`; the app creates its canvas and textarea inside it and removes them on `close`:

```js
import * as page from "./cui/cui-page.bindings.mjs";
const roots = { root: document.getElementById("app") };
const composed = cui.composeBindings([
  cui.createGenerated(roots, { allowAmbient: cui.requestedGlobalAnchors }),
  page.createGenerated(roots, { allowAmbient: page.requestedGlobalAnchors }),
]);
```

This profile grants document authority (`createElement`, `appendChild` and `ownerDocument` on any reachable node). Use it for pages that trust the app.

### Your own container

`app.create { mount = "panel" }` makes the app look up the host binding `panel` as its container (full-page behaviour). Add the element and its event rights to the composition:

```js
const composed = cui.composeBindings(
  [cui.createGenerated({}, { allowAmbient: cui.requestedGlobalAnchors }),
   page.createGenerated({ root: container }, { allowAmbient: page.requestedGlobalAnchors })],
  { panel: container },
  { version: 1, brands: [], bindingCaps: { panel: { caps: ["domObserve", "domPrevent"] } } });
```

### Clipboard and screenshots

Copy and cut stay inside the app unless the page composes `cui-clipboard.bindings.mjs` with `roots.clipboard = navigator.clipboard`. Paste never needs a grant: the browser inserts the pasted text into the textarea.

`App:screenshot()` under WebGL2 reads pixels back and needs `cui-capture.bindings.mjs`; without it, it raises `cui.Error` `app.screenshot`. The software presenter captures without it.

## Serve the page

Serve over HTTP(S). Images that link the SQLite storage worker need cross-origin isolation:

```
Cross-Origin-Opener-Policy: same-origin
Cross-Origin-Embedder-Policy: require-corp
```

Any static server works; the default `locateFile` finds the companion files next to `todo-cui.mjs` under a strict CSP (`worker-src 'self'`).

## Environment

The instance environment (`create({ env })`) selects what the native environment variables select:

| Variable | Effect |
|---|---|
| `CUI_RENDERER=software` | the Canvas 2D software presenter even when WebGL2 works |
| `CUI_RENDERER=opengl` | WebGL2 or fail (no software fallback) |
| `CUI_THEME=dark` / `light` | override the app's theme |
| `CUI_ACCENT=<name>` | override the accent (`neutral`, `violet`, `blue`, `green`, `amber`, `orange`, `coral`, `rose`) |

## Run it from the command line

`titan-browser-run` runs the image in Node or headless Chromium. It passes a container as `root`, so compose the page profile:

```sh
cp -r "$(titanc --print-root)/lib/titan-browser/0.6/cui" out/
titan-browser-run --engine chromium --root out \
  --bindings out/cui/cui.bindings.mjs --bindings out/cui/cui-page.bindings.mjs out/hello-cui.mjs
```

An interactive app runs until the runner's `--timeout`; use it for smoke runs and for programs that quit by themselves.

## In the playground

`/play/` composes the same modules in memory from the shipped `.d.ts` files (workflow "mixed composition"); a playground program uses `cui.app` exactly as above.

## Differences from native

- One `App` at a time, as natively. `title`, `min_width`, `fixed_size`, `hidden`, `no_vsync`, `app_id`, `custom_title_bar`, `backdrop` and `backend` are accepted and ignored; `set_title`, `maximize`, `minimize` and `restore` do nothing.
- `App:file_dialog` returns `nil` and `cui.app.open_url` returns `false`: the page grants neither.
- `cui.files` (paths on disk) is native-only; load images and fonts from bytes (`draw.create_image`, `theme.load_font`).
- The mouse wheel over the canvas scrolls the app, never the page; the context menu is suppressed over the canvas.
