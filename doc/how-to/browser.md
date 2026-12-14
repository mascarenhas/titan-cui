# Build and host a browser app

The same Titan sources that open a native window run in a web page. `cui.app` has one API on both targets; the browser presenter draws with WebGL2, or with CUI's software renderer on a Canvas 2D when WebGL2 is unavailable. This guide builds `examples/todo-cui` for the browser and hosts it.

## Requirements

- Titan `>= 0.6.6, < 0.7` with the matching browser SDK (`titan-browser` `>= 0.6.6, < 0.7`), wasi-sdk 34 (`WASI_SDK_PATH`), and Binaryen 133.
- The rocks `titan-cui` and `titan-cui-browser`:

  ```sh
  luarocks install titan-cui
  luarocks install titan-cui-browser
  ```

  `titan-cui-browser` installs the WebAssembly provider `lib/titan-browser/0.6/cui.a` and the host bindings modules in `lib/titan-browser/0.6/cui/`.

## Build the image

```sh
export TITAN_BUILD_PROFILE="$(cat "$(titanc --print-root)/lib/titan-browser/0.6/build-profile")"
titanc -T browser --tree examples/todo-cui -o out --exe out/todo-cui.mjs main
```

Configure `TITAN_BUILD_PROFILE` to match your installed browser SDK before invoking `titanc -T browser`. `out/` now holds `todo-cui.mjs`, `todo-cui.wasm`, `todo-cui.wasm.trace` (the trace table error messages use; the loader fetches it at startup), `todo-cui.wasm.map` (optional, for developer tools), and, because the app uses `titan.sqlite3`, `todo-cui.worker.mjs` and `todo-cui.sqlite3.wasm`. Deploy all of them next to the page.

Copy the bindings modules and the page into `out/`:

```sh
cp -r "$(titanc --print-root)/lib/titan-browser/0.6/cui" out/
cp examples/web/todo-cui/index.html out/
```

## Lend the page to the app

The app reaches the page only through the host bindings the page composes. Each module is generated from a `.d.ts` file in `src/web/` and grants a fixed set of members:

| Module | Grants | Use |
|---|---|---|
| `cui.bindings.mjs` | drawing and input on the canvas and textarea: style, focus, pointer capture, `getBoundingClientRect`, canvas size and contexts, the Canvas 2D calls the software presenter makes | always |
| `cui-webgl.bindings.mjs` | the WebGL2 calls the WebGL2 presenter makes (including `getParameter`, used for `MAX_TEXTURE_SIZE`; shared host HUD contexts operate under a same-trust GL boundary) | wherever `globalThis.WebGL2RenderingContext` exists |
| `cui-panel.bindings.mjs` | event delivery from a page-owned `canvas` and `textarea` (roots) | confined apps: no document access |
| `cui-page.bindings.mjs` | a container `root` the app fills with its own canvas and textarea: `ownerDocument`, `createElement` (canvas, textarea, and safe-area probe `div`), `appendChild`, `remove`, plus `Document.defaultView` (`Window.matchMedia` and `beforeunload`) for `App:has_coarse_pointer()`, `App:safe_area()`, and `App:set_intercept_close()` | trusted full-page and mobile apps |
| `cui-capture.bindings.mjs` | `readPixels` | `App:screenshot()` under WebGL2 |
| `cui-clipboard.bindings.mjs` | `Clipboard.writeText` on a `clipboard` root | copy and cut to the system clipboard |
| `cui-hud.bindings.mjs` | event observation and synchronous `preventDefault` on the page's `hudtarget` element only (root), read with [`cui.web.hud_target`](../reference/cui-web.md#hud_target) | pages that embed a HUD with `cui.web.attach_hud` |

Compose the base module with exactly one mount profile, add `cui-webgl` whenever the browser has WebGL2 (`globalThis.WebGL2RenderingContext` exists; its `createGenerated` throws where it does not), and add capture or clipboard only when the app needs them. Where the browser has no WebGL2 the canvas gives no WebGL2 context and the app draws with Canvas 2D. On a WebGL2 browser a page without `cui-webgl` makes `app.create` raise `cui.Error` `app.create` (once a canvas has a WebGL2 context it cannot give a 2D one); a page that wants the software presenter there sets `CUI_RENDERER=software`. Approve each module's ambient prototypes with its own `requestedGlobalAnchors`.

### Confined panel (recommended)

The page creates the canvas and a hidden textarea (keyboard focus, text input, and IME) and lends only those two elements. This excerpt from `examples/web/todo-cui/index.html` omits the page's full-viewport sizing CSS:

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
const generated = [
  cui.createGenerated(roots, { allowAmbient: cui.requestedGlobalAnchors }),
  panel.createGenerated(roots, { allowAmbient: panel.requestedGlobalAnchors }),
];
if (globalThis.WebGL2RenderingContext) {
  const webgl = await import("./cui/cui-webgl.bindings.mjs");
  generated.push(webgl.createGenerated(roots, { allowAmbient: webgl.requestedGlobalAnchors }));
}
const { bindings, reflection } = cui.composeBindings(generated);
const instance = create({ bindings, reflection,
  vfs: { mounts: { "/data": { backend: "opfs", directory: "todo-cui" } } } });
const text = bytes => new TextDecoder().decode(bytes ?? new Uint8Array());
try {
  const result = await instance.run(["--db", "/data/todo.sqlite3"]);
  if (result.kind === "failed") console.error(`todo-cui failed: ${text(result.bytes)}\n${text(result.trace)}`);
  else if (result.status !== 0) console.warn(`todo-cui ${result.kind} with status ${result.status}`);
} finally {
  await instance.dispose();
}
</script>
```

`instance.run` resolves when `main` ends: for an interactive app, when the user's session does, not when the UI first appears. It resolves with `{ kind, status, bytes, trace }` rather than throwing when `main` raises (`kind` is `"failed"`), so check `kind` and `status`. `dispose()` in `finally` flushes the database to OPFS; disposing a running instance also ends the app (its Tasks are cancelled and its `defer`s run).

The app styles the textarea itself (invisible, under the caret) and sets the canvas backing store to the canvas's CSS size times the device pixel ratio. The canvas keeps the page's layout; when the page leaves a dimension unsized, the app's `width`/`height` give the fallback CSS size.

The drawing size is limited to 16384 device pixels per side. If the page makes the canvas larger, the app keeps drawing at its last valid size (the browser stretches the canvas) and picks up the next valid size; `App:size()` reports the size frames draw at. A canvas that is out of range before the first frame makes `frame()` raise `cui.Error` `app.present`.

### Full page

With `cui-page.bindings.mjs` instead of the panel profile, pass a container as `root`; the app creates its canvas and textarea inside it and removes them on `close`. Keep the conditional `cui-webgl` composition on WebGL2-capable browsers (or pass `env: { CUI_RENDERER: "software" }` to select Canvas 2D intentionally):

```js
import * as page from "./cui/cui-page.bindings.mjs";
const roots = { root: document.getElementById("app") };
const generated = [
  cui.createGenerated(roots, { allowAmbient: cui.requestedGlobalAnchors }),
  page.createGenerated(roots, { allowAmbient: page.requestedGlobalAnchors }),
];
if (globalThis.WebGL2RenderingContext) {
  const webgl = await import("./cui/cui-webgl.bindings.mjs");
  generated.push(webgl.createGenerated(roots, { allowAmbient: webgl.requestedGlobalAnchors }));
}
const composed = cui.composeBindings(generated);
```

This profile grants document and viewport authority (`createElement`, `appendChild`, `ownerDocument`, and `defaultView` for `matchMedia` and `beforeunload`). Use it for pages that trust the app, including mobile full-viewport apps that read `App:has_coarse_pointer()`, `App:safe_area()`, or `App:set_intercept_close()`. Re-copy `cui/` from the installed `titan-cui-browser` rock when upgrading `titan-cui-browser`; older copied binding files degrade cleanly to desktop defaults (`false`, zero insets, no-op close interception).

### Mobile touch and safe-area insets

If your page targets phones or tablets, use the `cui-page` profile and add `viewport-fit=cover` to the HTML viewport meta tag so the browser exposes non-zero display-cutout insets to CSS `env(safe-area-inset-*)`:

```html
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
```

`App:safe_area()` reports those viewport-relative insets in logical points (updating live on resize and 180° landscape flips), and `App:has_coarse_pointer()` reports whether the primary pointer is coarse. Switch to touch-sized (`>= 44 pt`) targets with `theme.set_density(ui, cui.DENSITY_TOUCH)` when `window:has_coarse_pointer()` is true or `ui:last_pointer_kind() == cui.POINTER_TOUCH`. For custom canvases that handle raw two-finger pinch and pan directly instead of CUI's pinch-to-wheel fallback, mark the area with [`DrawList:touch_region`](../reference/cui-draw.md#drawlisttouch_region). Under confined `cui-panel`, `has_coarse_pointer()` returns `false` and `safe_area()` returns all zeros, while `ui:last_pointer_kind()` and touch-scrolling work in both profiles.

### Your own container

`app.create { mount = "panel" }` makes the app look up the host binding `panel` as its container (full-page behavior). Add the element and its event rights to the composition, keeping the conditional `cui-webgl` grant unless you select `CUI_RENDERER=software`:

```js
const generated = [
  cui.createGenerated({}, { allowAmbient: cui.requestedGlobalAnchors }),
  page.createGenerated({ root: container }, { allowAmbient: page.requestedGlobalAnchors }),
];
if (globalThis.WebGL2RenderingContext) {
  const webgl = await import("./cui/cui-webgl.bindings.mjs");
  generated.push(webgl.createGenerated({}, { allowAmbient: webgl.requestedGlobalAnchors }));
}
const composed = cui.composeBindings(
  generated,
  { panel: container },
  { version: 1, brands: [], bindingCaps: { panel: { caps: ["domObserve", "domPrevent"] } } });
```

### Clipboard and screenshots

Copy and cut stay inside the app unless the page composes `cui-clipboard.bindings.mjs` with `roots.clipboard = navigator.clipboard`. Paste never needs a grant: the browser inserts the pasted text into the textarea.

`App:screenshot()` under WebGL2 reads pixels back and needs `cui-capture.bindings.mjs` (compose it together with `cui-webgl`); without it, it raises `cui.Error` `app.screenshot`, and a readback the browser refuses for another reason raises `app.present`. The software presenter captures without it.

### Dual-mode UI and headless CLI

`cui` resolves `cui-panel`, `cui-page`, and `cui-webgl` host bindings only when `app.create()` runs—importing `cui` or linking `cui.a` requires no DOM elements at module load. A single WebAssembly image can therefore serve both an interactive UI and a headless CLI or offscreen sub-mode without creating dummy `<canvas>` or `<textarea>` elements.

Compile the image once with Titan 0.6.6's named `compile()` helper, then pass `{ ...bundle }` into `create(...)`:

```js
import create, { compile } from "./my-app.mjs";
import * as cui from "./cui/cui.bindings.mjs";
import * as panel from "./cui/cui-panel.bindings.mjs";

const bundle = await compile();

// Headless CLI or offscreen sub-mode: no cui-panel, no cui-webgl, no DOM elements.
const cli = create({ ...bundle, stdout: writeChunk });
try {
  await cli.run(["--validate"]);
} finally {
  await cli.dispose();
}

// Interactive UI from the same compiled WebAssembly.Module: compose panel + WebGL2.
const roots = { canvas, textarea };
const generated = [
  cui.createGenerated(roots, { allowAmbient: cui.requestedGlobalAnchors }),
  panel.createGenerated(roots, { allowAmbient: panel.requestedGlobalAnchors }),
];
if (globalThis.WebGL2RenderingContext) {
  const webgl = await import("./cui/cui-webgl.bindings.mjs");
  generated.push(webgl.createGenerated(roots, { allowAmbient: webgl.requestedGlobalAnchors }));
}
const { bindings, reflection } = cui.composeBindings(generated);
const ui = create({ ...bundle, bindings, reflection });
try {
  await ui.run([]);
} finally {
  await ui.dispose();
}
```

Omitting `cui-panel` and `cui-webgl` from headless runs keeps least-privilege capability isolation intact while avoiding duplicate `.wasm` fetches and compilations.

## Serve the page

Serve `out/` over HTTPS or a trustworthy `localhost` origin (OPFS requires a secure context) with proper JavaScript and WebAssembly MIME types. If you set a strict CSP, allow WebAssembly compilation (`script-src 'wasm-unsafe-eval'`) and the storage worker (`worker-src 'self'`). The default `locateFile` resolves the companion files next to `todo-cui.mjs`.

Cross-origin isolation headers are not required for OPFS SQLite alone; add them only when your application uses `titan.thread`:

```
Cross-Origin-Opener-Policy: same-origin
Cross-Origin-Embedder-Policy: require-corp
```

With those headers, also serve the `.mjs` and `.wasm` assets with `Cross-Origin-Resource-Policy: same-origin`.

## Environment

For automatic or GPU renderer selection (`app.RENDERER_AUTO` or `app.RENDERER_GPU`), set `CUI_RENDERER` through `create({ env })`; explicit `app.RENDERER_SOFTWARE` or `app.RENDERER_OPENGL` options take precedence. The following environment variables are supported by the browser presenter:

| Variable | Effect |
|---|---|
| `CUI_RENDERER=software` | the Canvas 2D software presenter even when WebGL2 works (when `renderer` is automatic/GPU) |
| `CUI_RENDERER=opengl` | WebGL2 or fail (no software fallback): `app.create` raises when the canvas has no WebGL2 |
| `CUI_THEME=dark` / `light` | override the app's theme |
| `CUI_ACCENT=<name>` | override the accent (`neutral`, `violet`, `blue`, `green`, `amber`, `orange`, `coral`, `rose`) |

## Run it from the command line

The browser SDK installs `titan-browser-run` under `lib/titan-browser/0.6/`. GUI applications require `--engine chromium` (Node does not provide a browser DOM). The runner passes a container as `root`, so compose the page profile alongside `cui-webgl`:

```sh
titanc -T browser --tree examples/hello-cui -o out-hello --exe out-hello/hello-cui.mjs main
cp -r "$(titanc --print-root)/lib/titan-browser/0.6/cui" out-hello/
"$(titanc --print-root)/lib/titan-browser/0.6/titan-browser-run" --engine chromium --root out-hello \
  --bindings out-hello/cui/cui.bindings.mjs --bindings out-hello/cui/cui-page.bindings.mjs \
  --bindings out-hello/cui/cui-webgl.bindings.mjs out-hello/hello-cui.mjs
```

If an interactive image never exits on its own, `--timeout` aborts it and reports a failed run rather than normal completion; use `titan-browser-run` for automated programs that quit themselves or for timed smoke checks.
## Differences from native

- One `App` at a time, as natively. `title`, `min_width`, `fixed_size`, `hidden`, `no_vsync`, `app_id`, `custom_title_bar`, `backdrop` and `backend` are accepted and ignored; `set_title`, `maximize`, `minimize` and `restore` do nothing.
- `App:file_dialog` returns `nil` and `cui.app.open_url` returns `false`: the page grants neither.
- `App:set_intercept_close(true)` attaches a `beforeunload` listener under `cui-page` (no-op under `cui-panel`). `App:close_requested()` always returns `false` in the browser because the browser's native `beforeunload` prompt serves as the confirmation dialog.
- `cui.files` (paths on disk) is native-only; load images and fonts from bytes (`draw.create_image`, `theme.load_font`).
- The mouse wheel over the canvas scrolls the app, never the page; the context menu is suppressed over the canvas.
- Input reaches CUI in order. Pointer and wheel events synchronize `ui:key_mods()` even when no prior `keydown` reached the canvas (such as unfocused `Ctrl+Drag`, `Shift+Click`, or modified wheel zoom). CUI applies one frame's input by kind (caret moves, then copy, cut and paste, then deletions, then text), so the app ends a frame early wherever that would reorder what the user did: text and a following Backspace or paste land in successive frames, and a modifier change after a shortcut, mouse button press/release, or scroll lands on the next frame so release-time modifiers stay intact during that frame. Fast typing and long IME commits (past 255 bytes) can therefore take a few frames.
- Requests through the App's Context from any Task (`ui:request_redraw()`, `ui:request_wakeup(s)`) wake the App's frame loop, as natively.
