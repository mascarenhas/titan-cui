// titan-cui browser test page (test-only). The harness (harness.mjs) passes a
// JSON config in the URL hash:
//
//   image      path of the program's .mjs (from the served root)
//   modules    generated bindings modules to compose (paths), base first
//   mount      "page" (container root), "panel" (host canvas + textarea),
//              "panel-2d" (panel whose canvas already has a 2D context, so
//              WebGL2 is unavailable), "custom" (container as binding `panel`)
//              or "hud" (a page-owned WebGL2 context as binding `hudgl`)
//   container  CSS for the container: "viewport" | "sized" | "unsized"
//   clipboard  pass navigator.clipboard as the clipboard root
//   env        instance environment (CUI_RENDERER, ...)
//   args       program arguments
//   vfs        create({ vfs }) mounts
//   preload    test module run before the mount and composition: its default
//              export is awaited with (cfg, state) (tests/browser/gl_host.mjs);
//              window.__cui.preloaded turns true once it has returned
//
// State for the harness lives in window.__cui:
//   out, err    stdout and stderr chunks
//   status      loading | running (main has not returned: an interactive UI
//               runs until disposed) | returned (main returned `code`) |
//               exited (os.exit / request_exit with `code`) | failed (main
//               raised, or loading failed: `failure` holds the message and
//               trace) | disposed (the harness disposed a running instance)
//   result      run()'s { kind, status } once it settles
//   disposed    true once instance.dispose() has resolved
//   dispose()   disposes the instance (cancels Tasks, flushes durable mounts)
//               and resolves when that has finished
//   raf         requestAnimationFrame calls; instance

const cfg = JSON.parse(decodeURIComponent(location.hash.slice(1) || "{}"));
const state = {
  out: [], err: [], status: "loading", code: null, result: null, failure: null, raf: 0, instance: null,
  disposed: false, disposing: null, dispose: async () => {},
};
window.__cui = state;

// Count animation frame requests (the idle test expects none).
const realRaf = window.requestAnimationFrame.bind(window);
window.requestAnimationFrame = cb => { state.raf++; return realRaf(cb); };

const decoder = new TextDecoder();
const sink = list => chunk => { list.push(typeof chunk === "string" ? chunk : decoder.decode(chunk)); };

function element(tag, css) {
  const e = document.createElement(tag);
  if (css) e.style.cssText = css;
  return e;
}

async function main() {
  if (cfg.preload) { const m = await import(cfg.preload); await m.default?.(cfg, state); }
  state.preloaded = true;
  const stage = document.getElementById("stage");
  const container = element("div");
  container.id = "container";
  if (cfg.container === "viewport") container.style.cssText = "position:fixed;inset:0;";
  else if (cfg.container === "sized") container.className = "sized";
  stage.appendChild(container);

  const roots = {};
  if (cfg.mount === "panel" || cfg.mount === "panel-2d") {
    const canvas = element("canvas", "display:block;width:100%;height:100%;");
    const textarea = element("textarea");
    container.style.position = container.style.position || "relative";
    container.append(canvas, textarea);
    if (cfg.mount === "panel-2d") canvas.getContext("2d");
    roots.canvas = canvas;
    roots.textarea = textarea;
  } else if (cfg.mount === "custom") {
    roots.panel = container;
  } else if (cfg.mount === "hud") {
    // The page's own WebGL2 scene canvas; the program reaches its context as binding `hudgl`.
    const canvas = element("canvas", "display:block;width:320px;height:200px;");
    canvas.width = 320;
    canvas.height = 200;
    container.appendChild(canvas);
    const gl = canvas.getContext("webgl2", { alpha: false, antialias: false, preserveDrawingBuffer: false });
    window.__hudgl = gl;
    window.__hostTexture = gl.createTexture();
    gl.bindTexture(gl.TEXTURE_2D, window.__hostTexture); // a texture is a texture once bound
    gl.bindTexture(gl.TEXTURE_2D, null);
  } else {
    roots.root = container;
  }
  if (cfg.clipboard) roots.clipboard = navigator.clipboard;

  const modules = await Promise.all((cfg.modules ?? []).map(p => import(p)));
  const generated = modules.map(m => m.createGenerated(roots, { allowAmbient: m.requestedGlobalAnchors }));
  const composed = modules.length ? modules[0].composeBindings(generated) : { bindings: {} };
  if (cfg.mount === "hud") composed.bindings.hudgl = window.__hudgl;
  if (cfg.mount === "custom") {
    composed.bindings.panel = container;
    const custom = { version: 1, brands: [], bindingCaps: { panel: { caps: ["domObserve", "domPrevent"] } } };
    composed.reflection = [...[composed.reflection ?? []].flat(), custom];
  }

  const { default: create } = await import(cfg.image);
  const options = { ...composed, stdout: sink(state.out), stderr: sink(state.err), env: cfg.env ?? {} };
  if (cfg.vfs) options.vfs = cfg.vfs;
  const instance = create(options);
  state.instance = instance;
  let requested = false;
  const dispose = () => (state.disposing ??= instance.dispose().then(() => { state.disposed = true; }));
  state.dispose = () => { requested = true; return dispose(); };
  try {
    await instance.initialize();
    state.status = "running";
    const result = await instance.run(cfg.args ?? []);
    state.result = { kind: result.kind, status: result.status };
    state.code = result.status;
    if (requested) {
      state.status = "disposed";
    } else if (result.kind === "failed") {
      state.status = "failed";
      state.failure = `${decoder.decode(result.bytes ?? new Uint8Array())}\n${decoder.decode(result.trace ?? new Uint8Array())}`;
    } else {
      state.status = result.kind === "exited" ? "exited" : "returned";
    }
  } catch (error) {
    // A run cut short by the harness's own dispose() is not a failure.
    if (!requested) throw error;
    state.status = "disposed";
  } finally {
    await dispose();
  }
}

main().catch(error => {
  state.status = "failed";
  state.failure = String(error?.stack ?? error);
});
