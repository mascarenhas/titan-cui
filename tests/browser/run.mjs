// titan-cui browser gates BW-1..BW-11 (design §9.3) and the example pages
// (Phase 3 design §9.1) on headless Chromium.
//
//   node tests/browser/run.mjs --images build/<b>/img/www [--web-root build/<b>/www]
//                              [--shots DIR] [--native-shot PNG] [--bindings DIR]
//                              [--case ID]...
//
// --images    directory holding hello-cui.mjs, todo-cui.mjs, bw-probe.mjs, bw-hud.mjs,
//             bw-todo-query.mjs, bw-gl_*.mjs (tests/browser/build.sh); served from
//             the repository root.
// --web-root  the deployed example pages (`make browser-examples`): <dir>/<example>/
//             holds the example's image, its examples/web/<example>/ pages and
//             cui/*.bindings.mjs (default: <images>/../../www).
// --bindings  directory with the generated *.bindings.mjs (default gen/browser;
//             the package smoke passes the installed dist/browser/cui).
// --native-shot  the native headless hello-cui screenshot at scale 1 (BW-2 compares bytes).
//             Without it, BW-2:native-identity is skipped (and counted as skipped, not
//             passed) when every case runs, and fails when a --case selected it.
// --case ID   run only this case (repeatable): the case whose id is ID, or every case
//             whose id starts with "ID:" (`--case BW-2` runs BW-2:software and
//             BW-2:native-identity). A --case that selects nothing fails the run.
//             Default: every case.
//
// Needs Node 26+ and $TITAN_CHROME. Every case also asserts BW-9: no console
// error or warning, no page exception, no renderer crash.

import { Harness, decodePng, pixel, colorCount } from "./harness.mjs";
import { readFile, stat } from "node:fs/promises";
import { resolve, relative, join, dirname } from "node:path";
import { fileURLToPath } from "node:url";
import { glCases } from "./gl_cases.mjs";
import { exampleCases } from "./example_cases.mjs";

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
const args = process.argv.slice(2);
const opt = name => { const i = args.indexOf(name); if (i < 0) return undefined; const v = args[i + 1]; args.splice(i, 2); return v; };
const cases = [];
for (let i = args.indexOf("--case"); i >= 0; i = args.indexOf("--case")) {
  if (args[i + 1] === undefined) throw new Error("--case needs a case id");
  cases.push(args[i + 1]);
  args.splice(i, 2);
}
const images = resolve(opt("--images") ?? "build/p2-browser/b/img/www");
const shots = resolve(opt("--shots") ?? join(dirname(images), "..", "shots"));
const nativeShot = opt("--native-shot");
const bindingsDir = resolve(opt("--bindings") ?? join(ROOT, "gen/browser"));
const webRoot = resolve(opt("--web-root") ?? join(dirname(dirname(images)), "www"));
if (args.length) throw new Error(`unknown arguments ${JSON.stringify(args)} (select cases with --case ID)`);
// Everything the pages load is served from the checkout: refuse directories outside it
// up front rather than failing every case on an unfetchable module.
for (const [flag, dir] of [["--images", images], ["--bindings", bindingsDir]]) {
  if (relative(ROOT, dir).startsWith("..")) throw new Error(`${flag} ${dir} is outside the served checkout ${ROOT}`);
}
const selected = new Set();
const wanted = name => {
  if (!cases.length) return true;
  let hit = false;
  for (const c of cases) if (name === c || name.startsWith(c + ":")) { selected.add(c); hit = true; }
  return hit;
};

const url = p => "/" + relative(ROOT, p).split("\\").join("/");
const image = name => url(join(images, `${name}.mjs`));
const mod = name => url(join(bindingsDir, `${name}.bindings.mjs`));
const BASE = mod("cui"), PAGE = mod("cui-page"), PANEL = mod("cui-panel"), CAPTURE = mod("cui-capture"), CLIPBOARD = mod("cui-clipboard");
const WEBGL = mod("cui-webgl");
// The deployed example pages (`make browser-examples`), served from the repository root.
async function deployed(example, file = "index.html") {
  const path = join(webRoot, example, file);
  if (relative(ROOT, path).startsWith("..")) throw new Error(`--web-root ${webRoot} is outside the served checkout ${ROOT}`);
  try { await stat(path); } catch { throw new Error(`no deployed ${example}/${file} under ${webRoot} (make browser-examples)`); }
  return relative(ROOT, path).split("\\").join("/");
}
const webImage = example => url(join(webRoot, example, `${example}.mjs`));
const webMod = (example, name) => url(join(webRoot, example, "cui", `${name}.bindings.mjs`));
const sleep = ms => new Promise(r => setTimeout(r, ms));

function assert(cond, message) { if (!cond) throw new Error(message); }
function rectOf(m) { const [x, y, w, h] = m[1].split(",").map(Number); return { x, y, w, h, cx: x + w / 2, cy: y + h / 2 }; }
async function out(page) { return page.eval("window.__cui.out.join('')"); }
async function framesNow(page) {
  const all = [...(await out(page)).matchAll(/frames=(\d+)/g)];
  return all.length ? Number(all[all.length - 1][1]) : 0;
}
async function textNow(page) {
  const all = [...(await out(page)).matchAll(/text=([^|\n]*)\|/g)];
  return all.length ? all[all.length - 1][1] : "";
}
async function waitText(page, expected, timeout = 8000) {
  const end = Date.now() + timeout;
  while (Date.now() < end) {
    if (await textNow(page) === expected) return;
    await sleep(50);
  }
  throw new Error(`text field: expected "${expected}", got "${await textNow(page)}"`);
}
function countText(o, value) { return o.split(`text=${value}|`).length - 1; }

const results = [];
const h = await Harness.start({ root: ROOT, chrome: process.env.TITAN_CHROME });

// Thrown by a case that cannot run in this configuration; counted apart from passes.
class Skip extends Error {}

async function run(name, fn) {
  if (!wanted(name)) return;
  const pages = [];
  const open = async (config, view) => { const p = await h.open("tests/browser/page.html", config, view); pages.push(p); return p; };
  const t0 = Date.now();
  try {
    const note = await fn(open);
    for (const p of pages) {
      p.assertClean();
      if (p.closed) continue;
      const o = await p.outcome();
      if (o && o.status === "failed") throw new Error(`program failed: ${o.failure}`);
    }
    results.push({ name, ok: true, note: note ?? "" });
    console.log(`ok   ${name} (${Date.now() - t0} ms)${note ? " — " + note : ""}`);
  } catch (error) {
    if (error instanceof Skip) {
      results.push({ name, ok: true, skipped: true, note: error.message });
      console.log(`skip ${name}: ${error.message}`);
      return;
    }
    results.push({ name, ok: false, note: error.message });
    console.log(`FAIL ${name}: ${error.message}`);
    for (const p of pages) {
      try { console.log(`  output: ${(await out(p)).slice(-600)}`); } catch {}
      try { console.log(`  stderr: ${await p.eval("window.__cui.err.join('')")}`); } catch {}
    }
  } finally {
    for (const p of pages) await p.close();
  }
}

// BW-1 / BW-2: WebGL2 and software presenters, input, screenshots.
for (const renderer of ["webgl2", "software"]) {
  await run(`BW-${renderer === "webgl2" ? 1 : 2}:${renderer}`, async open => {
    const env = renderer === "software" ? { CUI_RENDERER: "software" } : {};
    const page = await open({ image: image("bw-probe"), modules: [BASE, WEBGL, PAGE, CAPTURE], mount: "page", container: "viewport", env, args: ["screenshot"] }, { width: 480, height: 360 });
    const backend = (await page.waitOutput(/backend=(\w+)/))[1];
    assert(backend === (renderer === "software" ? "canvas2d" : "webgl2"), `backend ${backend}`);
    const shot = await page.waitOutput(/shot=(\d+)x(\d+) fg=(\d+) sum=(-?\d+)/);
    assert(shot[1] === "480" && shot[2] === "360", `screenshot size ${shot[1]}x${shot[2]}`);
    const button = rectOf(await page.waitOutput(/button=([\d,]+)/));
    const sw = rectOf(await page.waitOutput(/switch=([\d,]+)/));
    await page.click(button.cx, button.cy);
    await page.waitOutput(/clicks=1/);
    await page.click(sw.cx, sw.cy);
    await page.waitOutput(/notify=on/);
    await sleep(300);
    const img = await page.screenshot(join(shots, `bw-probe-${renderer}.png`));
    assert(colorCount(img) > 20, "blank screenshot");
    return `screenshot ${shot[1]}x${shot[2]} foreground ${shot[3]} checksum ${shot[4]}`;
  });
}

// BW-2: software hello-cui equals the native headless screenshot byte for byte.
await run("BW-2:native-identity", async open => {
  if (!nativeShot) {
    if (cases.length) throw new Error("selected without --native-shot PNG (the native headless hello-cui screenshot it compares against)");
    throw new Skip("no --native-shot");
  }
  const page = await open({ image: image("hello-cui"), modules: [BASE, WEBGL, PAGE], mount: "page", container: "viewport", env: { CUI_RENDERER: "software" } }, { width: 480, height: 360 });
  await page.waitFor("window.__cui && window.__cui.status === 'running'");
  await sleep(1500);
  const img = await page.screenshot(join(shots, "hello-cui-software.png"));
  const webgl = await open({ image: image("hello-cui"), modules: [BASE, WEBGL, PAGE], mount: "page", container: "viewport" }, { width: 480, height: 360 });
  await webgl.waitFor("window.__cui && window.__cui.status === 'running'");
  await sleep(1500);
  const gl = await webgl.screenshot(join(shots, "hello-cui-webgl2.png"));
  let fgSw = 0, fgGl = 0;
  for (let i = 0; i < img.data.length; i += 4) { if (img.data[i] < 200) fgSw++; if (gl.data[i] < 200) fgGl++; }
  const ratio = fgGl / fgSw;
  assert(ratio > 0.95 && ratio < 1.05, `WebGL2 foreground ${fgGl} vs software ${fgSw}`);
  const native = decodePng(await readFile(nativeShot));
  assert(native.width === img.width && native.height === img.height, `native ${native.width}x${native.height} vs ${img.width}x${img.height}`);
  let diff = 0, maxd = 0;
  for (let i = 0; i < img.data.length; i++) { const d = Math.abs(img.data[i] - native.data[i]); if (d) { diff++; maxd = Math.max(maxd, d); } }
  assert(diff === 0, `software screenshot differs from native headless in ${diff} bytes (max ${maxd})`);
  return `byte-identical to native headless; software foreground ${fgSw}, WebGL2 ${fgGl}`;
});

// BW-3: texture iface across an image create/update/close cycle.
await run("BW-3:textures", async open => {
  const page = await open({ image: image("bw-probe"), modules: [BASE, WEBGL, PAGE], mount: "page", container: "viewport", args: ["image"] }, { width: 480, height: 360 });
  await page.waitOutput(/image=ok/);
  const invalid = (await page.waitOutput(/image-invalid=([\w.]+)/))[1];
  assert(invalid !== "none", "out-of-bounds image update was accepted");
  const err = await page.eval("window.__cui.err.join('')");
  assert(!/callback\.refused/.test(err) && (await page.eval("window.__cui.status")) !== "failed", `refusals or failure: ${err}`);
  return `invalid update raised ${invalid}`;
});

// BW-4: idle costs no frames and no animation frames; a focused caret blinks.
await run("BW-4:idle", async open => {
  const page = await open({ image: image("bw-probe"), modules: [BASE, WEBGL, PAGE], mount: "page", container: "viewport" }, { width: 480, height: 360 });
  await page.waitOutput(/frames=\d+/);
  await sleep(1000);
  const f0 = await framesNow(page), r0 = await page.eval("window.__cui.raf");
  await page.send("Performance.enable");
  const m0 = await page.send("Performance.getMetrics");
  await sleep(2000);
  const f1 = await framesNow(page), r1 = await page.eval("window.__cui.raf");
  const m1 = await page.send("Performance.getMetrics");
  const task = name => (m1.metrics.find(m => m.name === name)?.value ?? 0) - (m0.metrics.find(m => m.name === name)?.value ?? 0);
  assert(f1 - f0 <= 1, `idle frames over 2 s: ${f1 - f0}`);
  assert(r1 === r0, `idle requestAnimationFrame calls over 2 s: ${r1 - r0}`);
  const field = rectOf(await page.waitOutput(/field=([\d,]+)/));
  await page.click(field.cx, field.cy);
  await sleep(1000);
  const c0 = await framesNow(page);
  await sleep(2000);
  const c1 = await framesNow(page);
  // The caret blinks about twice a second: frames keep coming, without a busy loop.
  assert(c1 - c0 >= 3 && c1 - c0 <= 30, `focused caret: ${c1 - c0} frames over 2 s`);
  return `idle: ${f1 - f0} frames, ${r1 - r0} rAF, main-thread TaskDuration ${(task("TaskDuration") * 1000).toFixed(1)} ms over 2 s; focused caret: ${c1 - c0} frames over 2 s`;
});

// BW-5: mounts, sizing, overlay transparency in both renderers.
await run("BW-5:mounts", async open => {
  const notes = [];
  const nested = await open({ image: image("hello-cui"), modules: [BASE, WEBGL, PAGE], mount: "page", container: "sized" }, { width: 640, height: 480 });
  await nested.waitFor("window.__cui && window.__cui.status === 'running'");
  await sleep(1000);
  const r = await nested.eval("(() => { const b = document.querySelector('#container canvas').getBoundingClientRect(); return [b.width, b.height]; })()");
  assert(r[0] === 400 && r[1] === 300, `sized container canvas ${r}`);
  await nested.screenshot(join(shots, "mount-sized.png"));
  notes.push(`sized ${r.join("x")}`);
  const unsized = await open({ image: image("hello-cui"), modules: [BASE, WEBGL, PAGE], mount: "page", container: "unsized" }, { width: 640, height: 480 });
  await unsized.waitFor("window.__cui && window.__cui.status === 'running'");
  await sleep(1000);
  const u = await unsized.eval("(() => { const b = document.querySelector('#container canvas').getBoundingClientRect(); return [b.width, b.height]; })()");
  assert(u[0] === 640 && u[1] === 360, `unsized container canvas ${u} (expected 640x360: full width, fallback height)`);
  notes.push(`unsized ${u.join("x")}`);
  const panel = await open({ image: image("hello-cui"), modules: [BASE, WEBGL, PANEL], mount: "panel", container: "sized" }, { width: 640, height: 480 });
  await panel.waitFor("window.__cui && window.__cui.status === 'running'");
  await sleep(1000);
  const p = await panel.screenshot(join(shots, "mount-panel.png"));
  assert(colorCount(p) > 20, "panel mount drew nothing");
  notes.push("panel");
  for (const renderer of ["webgl2", "software"]) {
    const env = renderer === "software" ? { CUI_RENDERER: "software" } : {};
    const ov = await open({ image: image("bw-probe"), modules: [BASE, WEBGL, PAGE], mount: "page", container: "viewport", env, args: ["overlay"] }, { width: 480, height: 360 });
    await ov.waitOutput(/frames=\d+/);
    await sleep(800);
    const img = await ov.screenshot(join(shots, `overlay-${renderer}.png`));
    const [pr, pg, pb] = pixel(img, 470, 350);
    assert(pr === 128 && pg === 128 && pb === 128, `overlay ${renderer}: page background not visible at (470,350): ${pr},${pg},${pb}`);
    assert(colorCount(img) > 20, `overlay ${renderer}: no widgets`);
    notes.push(`overlay ${renderer} transparent`);
  }
  return notes.join("; ");
});

// BW-5b: the host-driven HUD over a page-owned WebGL2 context.
await run("BW-5b:hud", async open => {
  const page = await open({ image: image("bw-hud"), modules: [BASE, WEBGL], mount: "hud", container: "sized" }, { width: 640, height: 480 });
  const m = await page.waitOutput(/hud=rendered objects=(\d+)/);
  await sleep(200);
  const state = await page.eval(`(() => { const gl = window.__hudgl; return {
    program: gl.getParameter(gl.CURRENT_PROGRAM) === null,
    vao: gl.getParameter(gl.VERTEX_ARRAY_BINDING) === null,
    array: gl.getParameter(gl.ARRAY_BUFFER_BINDING) === null,
    texture: gl.getParameter(gl.TEXTURE_BINDING_2D) === null,
    blend: gl.isEnabled(gl.BLEND), scissor: gl.isEnabled(gl.SCISSOR_TEST),
    unit: gl.getParameter(gl.ACTIVE_TEXTURE) === gl.TEXTURE0,
    unpackBuffer: gl.getParameter(gl.PIXEL_UNPACK_BUFFER_BINDING) === null,
    alignment: gl.getParameter(gl.UNPACK_ALIGNMENT), rowLength: gl.getParameter(gl.UNPACK_ROW_LENGTH),
    error: gl.getError() }; })()`);
  assert(state.program && state.vao && state.array && state.texture && !state.blend && !state.scissor && state.unit && state.unpackBuffer, `exit state ${JSON.stringify(state)}`);
  assert(state.alignment === 1 && state.rowLength === 0 && state.error === 0, `exit state ${JSON.stringify(state)}`);
  const img = await page.screenshot(join(shots, "hud.png"), { x: 0, y: 0, width: 320, height: 200 });
  const [r, g, b] = pixel(img, 310, 190);
  assert(r > 240 && g < 20 && b < 20, `host scene not kept at (310,190): ${r},${g},${b}`);
  assert(colorCount(img) > 10, "no HUD widgets over the scene");
  assert((await page.waitOutput(/render-mismatch=([\w.]+)/))[1] === "hud.render", "mismatched render viewport accepted");
  await page.waitOutput(/hud=closed objects=0/);
  assert(await page.eval("window.__hudgl.isTexture(window.__hostTexture)"), "host texture deleted by the Hud");
  return `${m[1]} GL objects while open, 0 after close; exit state as documented; host texture kept`;
});

// BW-6: todo-cui persists in OPFS across page loads.
function diffPixels(a, b, x0, y0, x1, y1) {
  let n = 0;
  for (let y = y0; y < y1; y++) for (let x = x0; x < x1; x++) {
    const i = (y * a.width + x) * 4;
    if (Math.abs(a.data[i] - b.data[i]) + Math.abs(a.data[i + 1] - b.data[i + 1]) + Math.abs(a.data[i + 2] - b.data[i + 2]) > 24) n++;
  }
  return n;
}
// From the deployed layout (`make browser-examples`): the page's own image and bindings copies.
await run("BW-6:todo-opfs", async open => {
  await deployed("todo-cui");
  const dir = `todo-cui-test-${Date.now()}`;
  const vfs = { mounts: { "/data": { backend: "opfs", directory: dir } } };
  const modules = ["cui", "cui-webgl", "cui-page"].map(m => webMod("todo-cui", m));
  const cfg = { image: webImage("todo-cui"), modules, mount: "page", container: "viewport", args: ["--db", "/data/todo.sqlite3"], vfs };
  const first = await open(cfg, { width: 520, height: 640 });
  await first.waitFor("window.__cui && window.__cui.status === 'running'", 30000);
  await sleep(1500);
  const empty = await first.screenshot(join(shots, "todo-cui-empty.png"));
  // Layout of examples/todo-cui at 520x640: the "Add a task" field, then rows of
  // 36 px from y = 186 with their checkbox at x = 33.
  for (const title of ["Buy milk", "Walk dog"]) {
    await first.click(200, 90);
    await sleep(200);
    await first.insertText(title);
    await first.key("Enter", "Enter", { text: "\r", windowsVirtualKeyCode: 13 });
    await sleep(700);
  }
  await first.click(33, 186);
  await sleep(1500);
  const added = await first.screenshot(join(shots, "todo-cui-added.png"));
  assert(diffPixels(added, empty, 0, 160, 520, 560) > 200, "no rows appeared after adding");
  // Disposing flushes the durable mount; it must finish before the next instance opens it.
  await first.dispose();
  assert((await first.outcome()).status === "disposed", `todo-cui outcome ${JSON.stringify(await first.outcome())}`);
  await first.close();
  const query = await open({ image: image("bw-todo-query"), modules: [], args: ["/data/todo.sqlite3"], vfs }, { width: 320, height: 200 });
  await query.waitFor("window.__cui && window.__cui.disposed", 30000);
  const outcome = await query.outcome();
  assert(outcome.status === "returned" && outcome.result.status === 0, `query outcome ${JSON.stringify(outcome)}`);
  const rows = (await out(query)).split("\n").filter(l => l.startsWith("row") || l.startsWith("rows"));
  assert(JSON.stringify(rows) === JSON.stringify(["row=Buy milk|done", "row=Walk dog|open", "rows=2"]), `database rows ${JSON.stringify(rows)}`);
  await query.close();
  const second = await open(cfg, { width: 520, height: 640 });
  await second.waitFor("window.__cui && window.__cui.status === 'running'", 30000);
  await sleep(1500);
  const reloaded = await second.screenshot(join(shots, "todo-cui-reloaded.png"));
  const kept = diffPixels(reloaded, added, 0, 160, 520, 560);
  assert(kept < 50, `the reloaded list differs from the saved one in ${kept} pixels`);
  return `the database holds exactly "Buy milk" (done) and "Walk dog" (open) after disposal; the next load lists them (${kept} pixels differ)`;
});

// BW-7: WebGL context loss and restore (triggered by the harness, not a manifest grant).
await run("BW-7:context-loss", async open => {
  const page = await open({ image: image("bw-probe"), modules: [BASE, WEBGL, PAGE], mount: "page", container: "viewport", args: ["lost"] }, { width: 480, height: 360 });
  await page.waitOutput(/image=made/);
  const button = rectOf(await page.waitOutput(/button=([\d,]+)/));
  await page.eval("window.__lose = document.querySelector('#container canvas').getContext('webgl2').getExtension('WEBGL_lose_context'); window.__lose.loseContext(); true");
  await sleep(500);
  await page.eval("window.__lose.restoreContext(); true");
  await sleep(800);
  await page.waitOutput(/image-lost=true/);
  const fresh = (await page.waitOutput(/image-new-lost=(\w+)/))[1];
  assert(fresh === "false", "a new image after the restore reports is_lost");
  await page.click(button.cx, button.cy);
  await page.waitOutput(/clicks=1/);
  await sleep(300);
  const img = await page.screenshot(join(shots, "context-restored.png"));
  assert(colorCount(img) > 20, "nothing drawn after restore");
  assert(!/callback\.refused|uncaught/.test(await page.eval("window.__cui.err.join('')")), "errors after the restore");
  return "frames resume and text redraws; the old Image is_lost (update/close no-ops), a new one is not";
});

// BW-8: keyboard, IME, paste, focus loss, pointercancel; values from the app's own TextBuffer.
await run("BW-8:input", async open => {
  await h.cdp.send("Browser.grantPermissions", { origin: h.origin, permissions: ["clipboardReadWrite", "clipboardSanitizedWrite"] });
  const page = await open({ image: image("bw-probe"), modules: [BASE, WEBGL, PAGE], mount: "page", container: "viewport" }, { width: 480, height: 360 });
  const field = rectOf(await page.waitOutput(/field=([\d,]+)/));
  await page.click(field.cx, field.cy);
  await sleep(200);
  await page.insertText("hello");
  await waitText(page, "hello");
  await page.imeSetComposition("wor");
  await sleep(100);
  await page.insertText("world");
  await waitText(page, "helloworld");
  await page.eval("navigator.clipboard.writeText('PASTE')");
  await page.send("Input.dispatchKeyEvent", { type: "rawKeyDown", key: "v", code: "KeyV", modifiers: 2, windowsVirtualKeyCode: 86, commands: ["paste"] });
  await page.send("Input.dispatchKeyEvent", { type: "keyUp", key: "v", code: "KeyV", modifiers: 2, windowsVirtualKeyCode: 86 });
  await waitText(page, "helloworldPASTE");
  await page.key("Backspace", "Backspace", { windowsVirtualKeyCode: 8 });
  await waitText(page, "helloworldPAST");
  await page.key("ArrowLeft", "ArrowLeft", { windowsVirtualKeyCode: 37 });
  await page.key("ArrowLeft", "ArrowLeft", { windowsVirtualKeyCode: 37 });
  await page.insertText("X");
  await waitText(page, "helloworldPAXST");
  // Two pastes delivered before the app runs again: both land, in order.
  await page.eval(`(() => { const t = document.querySelector('#container textarea');
    for (const s of ["1", "2"]) { t.value += s; t.dispatchEvent(new InputEvent("input", { inputType: "insertFromPaste", data: null })); } return true; })()`);
  await waitText(page, "helloworldPAX12ST");
  // A composition end without data: the textarea value says what was composed.
  await page.eval(`(() => { const t = document.querySelector('#container textarea');
    t.dispatchEvent(new CompositionEvent("compositionstart", { data: "" })); t.value += "Z";
    t.dispatchEvent(new CompositionEvent("compositionend", { data: "" })); return true; })()`);
  await waitText(page, "helloworldPAX12ZST");
  const o = await out(page);
  for (const v of ["hello", "helloworld", "helloworldPASTE"]) assert(countText(o, v) === 1, `"${v}" reported ${countText(o, v)} times`);
  // CUI applies a frame's input by kind, not arrival order; batches dispatched
  // in one task reach the app together and must still apply in order.
  const ta = "document.querySelector('#container textarea')";
  const batch = body => page.eval(`(() => { const t = ${ta};
    const input = (inputType, extra = {}) => t.dispatchEvent(new InputEvent("input", { inputType, ...extra }));
    const key = (code, key, mods = {}) => { t.dispatchEvent(new KeyboardEvent("keydown", { code, key, ...mods }));
      t.dispatchEvent(new KeyboardEvent("keyup", { code, key, ...mods })); };
    const comp = (type, data) => t.dispatchEvent(new CompositionEvent(type, { data }));
    ${body}; return true; })()`);
  // A shortcut (select all), then Backspace.
  await page.send("Input.dispatchKeyEvent", { type: "rawKeyDown", key: "a", code: "KeyA", modifiers: 2, windowsVirtualKeyCode: 65 });
  await page.send("Input.dispatchKeyEvent", { type: "keyUp", key: "a", code: "KeyA", modifiers: 2, windowsVirtualKeyCode: 65 });
  await page.key("Backspace", "Backspace", { windowsVirtualKeyCode: 8 });
  await waitText(page, "");
  // Text, then a paste.
  await batch(`t.value += "a"; input("insertText", { data: "a" }); t.value += "b"; input("insertFromPaste")`);
  await waitText(page, "ab");
  // A paste, then an arrow key and text: the paste's primary modifier must not
  // turn the arrow into a word move.
  await batch(`t.value += "cd"; input("insertFromPaste"); key("ArrowLeft", "ArrowLeft"); t.value += "X"; input("insertText", { data: "X" })`);
  await waitText(page, "abcXd");
  // Text, Backspace, text: the Backspace deletes the first text, not what was before it.
  // (The keydown's default is prevented, so the textarea keeps "Y".)
  await batch(`t.value += "Y"; input("insertText", { data: "Y" }); key("Backspace", "Backspace"); t.value += "Q"; input("insertText", { data: "Q" })`);
  await waitText(page, "abcXQd");
  // A virtual keyboard's deletion on the empty textarea: beforeinput only, no keydown, no input event.
  await batch(`t.dispatchEvent(new InputEvent("beforeinput", { inputType: "deleteContentBackward", cancelable: true }))`);
  await waitText(page, "abcXd");
  // A composition whose final non-composing input arrives after compositionend.
  await batch(`comp("compositionstart", ""); t.value += "é"; input("insertCompositionText", { data: "é", isComposing: true });
    comp("compositionend", "é"); input("insertCompositionText", { data: "é", isComposing: false })`);
  await waitText(page, "abcXéd");
  // A replacement between two characters that share their first UTF-8 byte (é → è).
  await batch(`t.value += "é"; input("insertText", { data: "é" }); t.value = t.value.slice(0, -1) + "è"; input("insertReplacementText", { data: "è" })`);
  await waitText(page, "abcXéèd");
  // A long multibyte composition commit (300 bytes, past CUI's 255-byte frame budget).
  const long = "日".repeat(100);
  await batch(`comp("compositionstart", ""); t.value += "${long}"; comp("compositionend", "${long}")`);
  await waitText(page, `abcXéè${long}d`);
  // Focus loss while a key and the button are held releases both.
  await page.mouse("mouseMoved", field.cx, field.cy + 60, "none", 0, 0);
  await page.mouse("mousePressed", field.cx, field.cy + 60, "left", 1, 1);
  await page.send("Input.dispatchKeyEvent", { type: "keyDown", key: "a", code: "KeyA", windowsVirtualKeyCode: 65 });
  await page.waitOutput(/held=button,key/);
  await page.eval("document.querySelector('#container textarea').blur(); true");
  await page.waitOutput(/held=button,key[\s\S]*held=-,-/);
  await page.mouse("mouseReleased", field.cx, field.cy + 60, "left", 1, 0);
  await page.send("Input.dispatchKeyEvent", { type: "keyUp", key: "a", code: "KeyA", windowsVirtualKeyCode: 65 });
  // pointercancel releases the button.
  await page.mouse("mousePressed", field.cx, field.cy + 60, "left", 1, 1);
  await sleep(300);
  const before = (await out(page)).split("held=button,-").length;
  await page.eval(`document.querySelector('#container canvas').dispatchEvent(new PointerEvent("pointercancel", { pointerId: 1, bubbles: true })); true`);
  await sleep(500);
  const after = await out(page);
  assert(after.split("held=button,-").length === before && /held=-,-\s*$/.test(after.trimEnd().split("\n").filter(l => l.startsWith("held=")).pop() + "\n"), "pointercancel did not release the button");
  await page.mouse("mouseReleased", field.cx, field.cy + 60, "left", 1, 0);
  return "insertText, IME commit, primary+V paste once each; Backspace/arrows; ordered double paste; data-less composition; "
    + "text→paste, paste→arrow, text→Backspace batches; virtual Backspace; trailing IME input; é→è; 300-byte commit; blur and pointercancel release";
});

// BW-11: installed-asset authority: refusals.
await run("BW-11:authority", async open => {
  const shot = await open({ image: image("bw-probe"), modules: [BASE, WEBGL, PAGE], mount: "page", container: "viewport", args: ["screenshot"] }, { width: 480, height: 360 });
  const e = (await shot.waitOutput(/shot-error=([^\n]+)/))[1];
  assert(/^app\.screenshot: WebGL readback is not granted/.test(e), `WebGL screenshot without the capture module: ${e}`);
  const denied = await open({ image: image("bw-probe"), modules: [BASE, WEBGL, PANEL], mount: "panel", container: "sized", args: ["denied"] }, { width: 640, height: 480 });
  const d = (await denied.waitOutput(/denied=([^\n]+)/))[1];
  assert(d !== "no", "panel profile read ownerDocument");
  await sleep(500);
  const img = await denied.screenshot(join(shots, "panel-denied.png"));
  assert(colorCount(img) > 5, "panel did not render");
  return `screenshot refused (${e.slice(0, 60)}…); ownerDocument refused (${d.slice(0, 60)}…)`;
});

// examples/web/todo-cui/index.html as deployed: default import, confined panel, OPFS.
await run("BW-web:todo-cui", async () => {
  const page = await h.open(await deployed("todo-cui"), {}, { width: 520, height: 640 });
  try {
    await sleep(4000);
    const img = await page.screenshot(join(shots, "examples-web-todo-cui.png"));
    assert(colorCount(img) > 20, "examples/web drew nothing");
    const listeners = await page.listeners("#app canvas");
    assert(listeners && listeners.length > 0, "no listeners on the page's canvas");
    page.assertClean();
    return `rendered; ${listeners.length} listeners on the page-owned canvas`;
  } finally { await page.close(); }
});

// P2D-8: an App dropped after two still frames detaches every listener; create works again.
await run("BW-P2D8:abandon", async open => {
  const page = await open({ image: image("bw-probe"), modules: [BASE, WEBGL, PAGE], mount: "page", container: "viewport", args: ["abandon"] }, { width: 480, height: 360 });
  await page.waitOutput(/still=2/);
  await sleep(100);
  const live = await page.listeners("#container canvas");
  assert(live && live.length > 0, `no listeners on the live App's canvas: ${live}`);
  await page.waitOutput(/dropped/);
  await sleep(100);
  const after = await page.listeners("#container canvas");
  const textarea = await page.listeners("#container textarea");
  assert(after && after.length === 0 && textarea && textarea.length === 0, `listeners after drop: canvas ${after}, textarea ${textarea}`);
  await page.waitOutput(/reopened/);
  return `listeners ${live?.length ?? "?"} → 0 after the drop, no input; reopen succeeded`;
});

// P2C-2: requests through the App's Context from another Task wake the parked
// App without input; CUI's clock advances by the whole interval of a long sleep.
await run("BW-P2C2:clock", async open => {
  const page = await open({ image: image("bw-probe"), modules: [BASE, WEBGL, PAGE], mount: "page", container: "viewport", args: ["clock"] }, { width: 480, height: 360 });
  const redraw = Number((await page.waitOutput(/redraw-frame after_ms=(\d+)/))[1]);
  assert(redraw < 1000, `redraw requested through the Context took ${redraw} ms`);
  const wake = await page.waitOutput(/wake-frame after_ms=(\d+) cui_ms=(-?\d+)/, 10000);
  const after = Number(wake[1]), cuiMs = Number(wake[2]);
  assert(after >= 1400 && after <= 2600, `wakeup in 1.5 s came after ${after} ms`);
  assert(cuiMs >= 1400, `CUI's clock advanced ${cuiMs} ms over a ${after}+ ms sleep`);
  return `redraw after ${redraw} ms; wakeup after ${after} ms, CUI clock +${cuiMs} ms`;
});

// P2C-3: an oversize canvas is rejected before CUI sees it; frames keep the
// last valid size and pick up the next valid one.
await run("BW-P2C3:resize", async open => {
  const page = await open({ image: image("bw-probe"), modules: [BASE, WEBGL, PAGE], mount: "page", container: "viewport" }, { width: 480, height: 360 });
  await page.waitOutput(/size=480x360/);
  const button = rectOf(await page.waitOutput(/button=([\d,]+)/));
  await page.eval("document.getElementById('container').style.cssText = 'position:absolute;left:0;top:0;width:20000px;height:360px;'; true");
  await sleep(800);
  await page.click(button.cx, button.cy);
  await page.waitOutput(/clicks=1/);
  const sizes = (await out(page)).match(/size=\d+x\d+/g);
  assert(sizes.length === 1, `an oversize canvas changed the drawing size: ${sizes}`);
  await page.eval("document.getElementById('container').style.cssText = 'position:absolute;left:0;top:0;width:600px;height:360px;'; true");
  await page.waitOutput(/size=600x360/);
  await page.click(button.cx, button.cy);
  await page.waitOutput(/clicks=2/);
  assert((await page.outcome()).status === "running", "the app stopped");
  return "480x360 kept while the canvas was 20000 px wide (still interactive); 600x360 afterwards";
});

// P2C-6: retirement survives a failing release (close) and a failing handoff
// (abandonment): the gate opens, CUI is destroyed, the registrations close.
await run("BW-P2C6:retire", async open => {
  const page = await open({ image: image("bw-probe"), modules: [BASE, WEBGL, PAGE], mount: "page", container: "viewport", args: ["failclose"], env: { CUI_TEST_FAIL_RETIRE: "close" } }, { width: 480, height: 360 });
  await page.waitOutput(/still=2/);
  await page.eval("window.__old = document.querySelector('#container canvas'); true");
  assert((await page.listenersOf("window.__old")).length > 0, "no listeners on the App's canvas");
  assert((await page.waitOutput(/close-error=([\w.]+)/))[1] === "app.close", "the injected failure was not raised by close()");
  assert((await page.waitOutput(/closed=(\w+)/))[1] === "yes", "close() left the App open");
  await page.waitOutput(/reopened/);
  const left = await page.listenersOf("window.__old");
  assert(left.length === 0, `listeners left on the closed App's canvas: ${left}`);
  assert(!(await page.eval("window.__old.isConnected")), "the closed App's canvas is still in the page");
  const listener = await open({ image: image("bw-probe"), modules: [BASE, WEBGL, PAGE], mount: "page", container: "viewport", args: ["faillistener"], env: { CUI_TEST_FAIL_RETIRE: "listener" } }, { width: 480, height: 360 });
  assert((await listener.waitOutput(/listener-error=([\w.]+)/))[1] === "app.close", "the injected create listener failure was not raised");
  await listener.waitOutput(/reopened/);
  await listener.close();
  const reap = await open({ image: image("bw-probe"), modules: [BASE, WEBGL, PAGE], mount: "page", container: "viewport", args: ["failreap"], env: { CUI_TEST_FAIL_RETIRE: "reaper" } }, { width: 480, height: 360 });
  await reap.waitOutput(/still=2/);
  await reap.eval("window.__old = document.querySelector('#container canvas'); true");
  await reap.waitOutput(/dropped/);
  const stranded = (await reap.listenersOf("window.__old")).length;
  await reap.waitOutput(/reopened/);
  const after = await reap.listenersOf("window.__old");
  assert(after.length === 0, `the next create left the stranded registrations open: ${after}`);
  return `close(): app.close raised, App closed, gate open, ${left.length} listeners left; create listener rollback ok; stranded fallback: ${stranded} → 0 at the next create`;
});

// Mobile touch: tapping a button/switch registers a click without focusing the
// hidden textarea (no virtual keyboard flash); tapping a text field focuses it
// and tapping outside blurs it; two-finger pinch emits scroll zoom without stray clicks.
await run("BW-12:touch-and-pinch", async open => {
  const page = await open({ image: image("bw-probe"), modules: [BASE, WEBGL, PAGE], mount: "page", container: "viewport", args: ["trace"] }, { width: 412, height: 640 });
  const field = rectOf(await page.waitOutput(/field=([\d,]+)/));
  const button = rectOf(await page.waitOutput(/button=([\d,]+)/));
  const sw = rectOf(await page.waitOutput(/switch=([\d,]+)/));
  const pad = rectOf(await page.waitOutput(/pad=([\d,]+)/));
  const touchTap = async (x, y) => {
    await page.send("Input.dispatchTouchEvent", { type: "touchStart", touchPoints: [{ x, y, id: 1 }] });
    await sleep(30);
    await page.send("Input.dispatchTouchEvent", { type: "touchEnd", touchPoints: [] });
  };
  await touchTap(button.cx, button.cy);
  await page.waitOutput(/clicks=1/);
  const activeAfterBtn = await page.eval("document.activeElement?.tagName || ''");
  assert(activeAfterBtn !== "TEXTAREA", `touch tap on button focused textarea (${activeAfterBtn})`);
  await touchTap(sw.cx, sw.cy);
  await page.waitOutput(/notify=on/);
  const activeAfterSw = await page.eval("document.activeElement?.tagName || ''");
  assert(activeAfterSw !== "TEXTAREA", `touch tap on switch focused textarea (${activeAfterSw})`);
  await touchTap(field.cx, field.cy);
  await sleep(150);
  const activeOnField = await page.eval("document.activeElement?.tagName || ''");
  assert(activeOnField === "TEXTAREA", `touch tap on text field did not focus textarea (${activeOnField})`);
  await touchTap(button.cx, button.cy);
  await page.waitOutput(/clicks=2/);
  await sleep(150);
  const activeAfterBlur = await page.eval("document.activeElement?.tagName || ''");
  assert(activeAfterBlur !== "TEXTAREA", `touch tap outside text field left textarea focused (${activeAfterBlur})`);
  // Two-finger pinch starting on button must NOT fire a stray click.
  await page.send("Input.dispatchTouchEvent", { type: "touchStart", touchPoints: [{ x: button.cx, y: button.cy, id: 10 }] });
  await sleep(20);
  await page.send("Input.dispatchTouchEvent", { type: "touchStart", touchPoints: [{ x: button.cx, y: button.cy, id: 10 }, { x: button.cx + 60, y: button.cy + 40, id: 11 }] });
  await sleep(20);
  await page.send("Input.dispatchTouchEvent", { type: "touchEnd", touchPoints: [] });
  await sleep(120);
  assert(!(await out(page)).includes("clicks=3"), "pinch starting on button fired a stray click");
  // Two-finger pinch spread on wheel_region pad drives draw.wheel_take (>0).
  await page.send("Input.dispatchTouchEvent", { type: "touchStart", touchPoints: [{ x: pad.cx - 25, y: pad.cy, id: 12 }, { x: pad.cx + 25, y: pad.cy, id: 13 }] });
  await sleep(25);
  await page.send("Input.dispatchTouchEvent", { type: "touchMove", touchPoints: [{ x: pad.cx - 80, y: pad.cy, id: 12 }, { x: pad.cx + 80, y: pad.cy, id: 13 }] });
  await sleep(25);
  await page.send("Input.dispatchTouchEvent", { type: "touchEnd", touchPoints: [] });
  const m = await page.waitOutput(/scroll=0\.00,(\d+\.\d+)/);
  assert(Number(m[1]) > 1.0, `expected positive pinch zoom delta, got ${m[1]}`);
  return `touch clicks + switch ok (no textarea focus), field focus+blur ok, pinch scroll=+${m[1]} (0 stray clicks)`;
});

// titan-cui#6: unfocused pointer/wheel events sync key_mods without prior keydown,
// same-burst Ctrl+wheel / plain wheel keep separate modifier sets, same-frame
// pointerup + keyup(Shift) preserves MOD_SHIFT on the release frame and clears next
// frame, and blur clears stale modifier state so subsequent unfocused Shift+move re-syncs.
await run("BW-13:modifier-sync", async open => {
  const page = await open({ image: image("bw-probe"), modules: [BASE, WEBGL, PAGE], mount: "page", container: "viewport", args: ["mods"] }, { width: 480, height: 360 });
  await page.waitOutput(/ready=1/);
  const btn = rectOf(await page.waitOutput(/modbtn=([\d,]+)/));
  const mlines = async () => (await out(page)).split("\n").filter(l => l.startsWith("mframe="));
  const waitLine = async (from, re, label) => {
    const end = Date.now() + 8000;
    while (Date.now() < end) {
      const lines = (await mlines()).slice(from);
      const hit = lines.find(l => re.test(l));
      if (hit) return { hit, lines, total: from + lines.length };
      await sleep(30);
    }
    throw new Error(`BW-13 timed out waiting for ${label}; lines:\n${(await mlines()).join("\n")}`);
  };

  assert((await page.eval("document.activeElement?.tagName || ''")) !== "TEXTAREA", "starts unfocused");
  // (a) Unfocused pointermove with shiftKey=true syncs MOD_SHIFT (1), then clears to 0 on shiftKey=false.
  let mark = (await mlines()).length;
  await page.eval(`document.querySelector('#container canvas').dispatchEvent(new PointerEvent("pointermove", { clientX: 200, clientY: 200, pointerId: 1, pointerType: "mouse", shiftKey: true, bubbles: true })); true`);
  await waitLine(mark, /mods=1\b/, "unfocused Shift+pointermove");
  assert((await page.eval("document.activeElement?.tagName || ''")) !== "TEXTAREA", "pointermove must stay unfocused");
  mark = (await mlines()).length;
  await page.eval(`document.querySelector('#container canvas').dispatchEvent(new PointerEvent("pointermove", { clientX: 205, clientY: 200, pointerId: 1, pointerType: "mouse", shiftKey: false, bubbles: true })); true`);
  await waitLine(mark, /mods=0\b/, "unfocused plain pointermove clear");

  const frameOf = line => {
    const m = /mframe=(\d+)/.exec(line);
    assert(m, `missing mframe= in ${line}`);
    return Number(m[1]);
  };
  // (b) Unfocused same-burst Ctrl+wheel followed by plain wheel preserves both modifier sets in order.
  mark = (await mlines()).length;
  await page.eval(`(() => { const c = document.querySelector('#container canvas');
    c.dispatchEvent(new WheelEvent("wheel", { clientX: 200, clientY: 200, deltaY: -100, deltaMode: 0, ctrlKey: true, bubbles: true, cancelable: true }));
    c.dispatchEvent(new WheelEvent("wheel", { clientX: 200, clientY: 200, deltaY: -100, deltaMode: 0, ctrlKey: false, bubbles: true, cancelable: true }));
    return true; })()`);
  const ctrlWheel = await waitLine(mark, /mods=2\b.*scroll=0\.00,1\.00/, "unfocused Ctrl+wheel");
  const ctrlIdx = mark + ctrlWheel.lines.indexOf(ctrlWheel.hit);
  const plainWheel = await waitLine(ctrlIdx + 1, /mods=0\b.*scroll=0\.00,1\.00/, "same-burst plain wheel after Ctrl+wheel");
  assert(frameOf(plainWheel.hit) > frameOf(ctrlWheel.hit),
    `plain wheel must arrive after Ctrl+wheel: ctrl=${ctrlWheel.hit}, plain=${plainWheel.hit}`);

  // (c) Unfocused Ctrl+click/drag sees MOD_CTRL on press and release, then clears on plain pointermove.
  mark = (await mlines()).length;
  await page.eval(`(() => { const c = document.querySelector('#container canvas');
    c.dispatchEvent(new PointerEvent("pointerdown", { clientX: 220, clientY: 220, button: 0, buttons: 1, pointerId: 1, pointerType: "mouse", ctrlKey: true, bubbles: true }));
    return true; })()`);
  await waitLine(mark, /mods=2 clicked=1 down=1\b/, "unfocused Ctrl+pointerdown");
  mark = (await mlines()).length;
  await page.eval(`document.querySelector('#container canvas').dispatchEvent(new PointerEvent("pointerup", { clientX: 220, clientY: 220, button: 0, buttons: 0, pointerId: 1, pointerType: "mouse", ctrlKey: true, bubbles: true })); true`);
  await waitLine(mark, /mods=2 clicked=0 down=0 released=1\b/, "Ctrl+pointerup");
  mark = (await mlines()).length;
  await page.eval(`document.querySelector('#container canvas').dispatchEvent(new PointerEvent("pointermove", { clientX: 225, clientY: 220, pointerId: 1, pointerType: "mouse", ctrlKey: false, bubbles: true })); true`);
  await waitLine(mark, /mods=0\b/, "plain pointermove clear after Ctrl+drag");

  // (d) Same-frame pointerup(Shift) + keyup(Shift) preserves MOD_SHIFT on the release/click frame
  // and delivers the modifier clear on the immediately following frame.
  mark = (await mlines()).length;
  await page.eval(`document.querySelector('#container canvas').dispatchEvent(new PointerEvent("pointerdown", { clientX: ${btn.cx}, clientY: ${btn.cy}, button: 0, buttons: 1, pointerId: 1, pointerType: "mouse", shiftKey: true, bubbles: true })); true`);
  await waitLine(mark, /mods=1 clicked=1 down=1\b/, "Shift+pointerdown on button");
  mark = (await mlines()).length;
  await page.eval(`(() => {
    const c = document.querySelector('#container canvas');
    const t = document.querySelector('#container textarea');
    c.dispatchEvent(new PointerEvent("pointerup", { clientX: ${btn.cx}, clientY: ${btn.cy}, button: 0, buttons: 0, pointerId: 1, pointerType: "mouse", shiftKey: true, bubbles: true }));
    t.dispatchEvent(new KeyboardEvent("keyup", { code: "ShiftLeft", key: "Shift", shiftKey: false, bubbles: true }));
    return true;
  })()`);
  const rel = await waitLine(mark, /released=1 btn=1/, "same-frame Shift+pointerup + keyup(Shift)");
  assert(/mods=1\b/.test(rel.hit), `release frame lost MOD_SHIFT: ${rel.hit}`);
  const relIdx = mark + rel.lines.indexOf(rel.hit);
  const relClear = await waitLine(relIdx + 1, /mods=0\b/, "next-frame MOD_SHIFT clear after release");
  assert(frameOf(relClear.hit) === frameOf(rel.hit) + 1,
    `MOD_SHIFT clear must land on immediately following frame: rel=${rel.hit}, clear=${relClear.hit}`);

  // (e) Same-burst Shift+pointerup + textarea blur preserves MOD_SHIFT on the release frame
  // and clears it on the immediately following frame (CR2-2).
  mark = (await mlines()).length;
  await page.eval(`(() => {
    const c = document.querySelector('#container canvas');
    const t = document.querySelector('#container textarea');
    t.focus();
    c.dispatchEvent(new PointerEvent("pointerdown", { clientX: ${btn.cx}, clientY: ${btn.cy}, button: 0, buttons: 1, pointerId: 1, pointerType: "mouse", shiftKey: true, bubbles: true }));
    return true;
  })()`);
  await waitLine(mark, /mods=1 clicked=1 down=1\b/, "focused Shift+pointerdown before blur");
  mark = (await mlines()).length;
  await page.eval(`(() => {
    const c = document.querySelector('#container canvas');
    const t = document.querySelector('#container textarea');
    c.dispatchEvent(new PointerEvent("pointerup", { clientX: ${btn.cx}, clientY: ${btn.cy}, button: 0, buttons: 0, pointerId: 1, pointerType: "mouse", shiftKey: true, bubbles: true }));
    t.blur();
    return true;
  })()`);
  const blurRel = await waitLine(mark, /released=1 btn=1/, "same-burst Shift+pointerup + blur");
  assert(/mods=1\b/.test(blurRel.hit), `same-burst blur cleared release MOD_SHIFT early: ${blurRel.hit}`);
  const blurRelIdx = mark + blurRel.lines.indexOf(blurRel.hit);
  const blurClear = await waitLine(blurRelIdx + 1, /mods=0\b/, "next-frame blur MOD_SHIFT clear");
  assert(frameOf(blurClear.hit) === frameOf(blurRel.hit) + 1,
    `blur clear must land on immediately following frame: rel=${blurRel.hit}, clear=${blurClear.hit}`);

  // (f) Standalone blur clears modifier state immediately so a subsequent unfocused Shift+pointermove re-syncs.
  mark = (await mlines()).length;
  await page.eval(`(() => {
    const t = document.querySelector('#container textarea');
    t.focus();
    t.dispatchEvent(new KeyboardEvent("keydown", { code: "ShiftLeft", key: "Shift", shiftKey: true, bubbles: true }));
    return true;
  })()`);
  await waitLine(mark, /mods=1\b/, "focused keydown(Shift)");
  mark = (await mlines()).length;
  await page.eval("document.querySelector('#container textarea').blur(); true");
  await waitLine(mark, /mods=0\b/, "standalone blur clears MOD_SHIFT");
  mark = (await mlines()).length;
  await page.eval(`document.querySelector('#container canvas').dispatchEvent(new PointerEvent("pointermove", { clientX: 230, clientY: 220, pointerId: 1, pointerType: "mouse", shiftKey: true, bubbles: true })); true`);
  await waitLine(mark, /mods=1\b/, "unfocused Shift+pointermove after blur");

  // (g) CR2-1 host overflow (dom_events max_queue=512): holding Ctrl+pointerdown across host overflow
  // releases the held button and clears modifiers via FOCUS(false), and a new Alt gesture succeeds.
  mark = (await mlines()).length;
  await page.eval(`document.querySelector('#container canvas').dispatchEvent(new PointerEvent("pointerdown", { clientX: 220, clientY: 220, button: 0, buttons: 1, pointerId: 1, pointerType: "mouse", ctrlKey: true, bubbles: true })); true`);
  await waitLine(mark, /mods=2 clicked=1 down=1\b/, "Ctrl+pointerdown before host overflow");
  mark = (await mlines()).length;
  await page.eval(`(() => {
    const c = document.querySelector('#container canvas');
    for (let i = 0; i < 560; i++) {
      c.dispatchEvent(new WheelEvent("wheel", { clientX: 220, clientY: 220, deltaY: -100, deltaMode: 0, ctrlKey: true, bubbles: true, cancelable: true }));
    }
    return true;
  })()`);
  await waitLine(mark, /mods=0 clicked=0 down=0 released=0 btn=0 scroll=0\.00,0\.00\b/, "host overflow releases held button and clears mods");
  mark = (await mlines()).length;
  await page.eval(`document.querySelector('#container canvas').dispatchEvent(new PointerEvent("pointerdown", { clientX: 220, clientY: 220, button: 0, buttons: 1, pointerId: 1, pointerType: "mouse", altKey: true, bubbles: true })); true`);
  await waitLine(mark, /mods=4 clicked=1 down=1\b/, "fresh Alt+pointerdown after host overflow");
  mark = (await mlines()).length;
  await page.eval(`document.querySelector('#container canvas').dispatchEvent(new PointerEvent("pointerup", { clientX: 220, clientY: 220, button: 0, buttons: 0, pointerId: 1, pointerType: "mouse", altKey: true, bubbles: true })); true`);
  await waitLine(mark, /mods=4 clicked=0 down=0 released=1\b/, "fresh Alt+pointerup after host overflow");

  // (h) CR2-1 queue saturation (InputQueue 1022 cap without hitting dom_events max_queue=512):
  // holding Ctrl+pointerdown across 510 alternating wheels (1020 entries) + 2 textarea keydowns (1022)
  // + 1 Ctrl+wheel hitting overflow inside sync_modifiers releases the button, drops the wheel tail
  // (scroll=0.00,0.00), and leaves a fresh Shift gesture working cleanly.
  mark = (await mlines()).length;
  await page.eval(`document.querySelector('#container canvas').dispatchEvent(new PointerEvent("pointerdown", { clientX: 220, clientY: 220, button: 0, buttons: 1, pointerId: 1, pointerType: "mouse", ctrlKey: true, bubbles: true })); true`);
  await waitLine(mark, /mods=2 clicked=1 down=1\b/, "Ctrl+pointerdown before queue saturation");
  mark = (await mlines()).length;
  await page.eval(`(() => {
    const c = document.querySelector('#container canvas');
    const t = document.querySelector('#container textarea');
    for (let i = 0; i < 510; i++) {
      c.dispatchEvent(new WheelEvent("wheel", { clientX: 220, clientY: 220, deltaY: -100, deltaMode: 0, ctrlKey: (i % 2) === 1, bubbles: true, cancelable: true }));
    }
    t.dispatchEvent(new KeyboardEvent("keydown", { code: "ShiftLeft", key: "Shift", shiftKey: true, bubbles: true }));
    t.dispatchEvent(new KeyboardEvent("keydown", { code: "ShiftLeft", key: "Shift", shiftKey: true, bubbles: true }));
    c.dispatchEvent(new WheelEvent("wheel", { clientX: 220, clientY: 220, deltaY: -100, deltaMode: 0, ctrlKey: true, bubbles: true, cancelable: true }));
    return true;
  })()`);
  const sat = await waitLine(mark, /mods=0 clicked=0 down=0 released=0 btn=0 scroll=0\.00,0\.00\b/,
    "queue saturation releases held button, clears mods, and drops overflowing wheel tail");
  const satLines = sat.lines;
  assert(!satLines.some(l => /scroll=0\.00,1\.00/.test(l)),
    `overflowing wheel leaked scroll tail after saturation: ${satLines.join(" | ")}`);
  mark = (await mlines()).length;
  await page.eval(`document.querySelector('#container canvas').dispatchEvent(new PointerEvent("pointerdown", { clientX: 220, clientY: 220, button: 0, buttons: 1, pointerId: 1, pointerType: "mouse", shiftKey: true, bubbles: true })); true`);
  await waitLine(mark, /mods=1 clicked=1 down=1\b/, "fresh Shift+pointerdown after queue saturation");
  mark = (await mlines()).length;
  await page.eval(`document.querySelector('#container canvas').dispatchEvent(new PointerEvent("pointerup", { clientX: 220, clientY: 220, button: 0, buttons: 0, pointerId: 1, pointerType: "mouse", shiftKey: true, bubbles: true })); true`);
  await waitLine(mark, /mods=1 clicked=0 down=0 released=1\b/, "fresh Shift+pointerup after queue saturation");

  // (i) R2 regression: same-burst Backspace overflow must advance self.base to the observed
  // textarea snapshot so a following input snapshot "y" emits only "y" with zero spurious Backspace.
  const tlines = async () => (await out(page)).split("\n").filter(l => l.startsWith("mtext="));
  const waitText = async (from, re, label) => {
    const deadline = Date.now() + 8000;
    while (Date.now() < deadline) {
      const lines = (await tlines()).slice(from);
      const hit = lines.find(l => re.test(l));
      if (hit) return { hit, lines };
      await sleep(30);
    }
    throw new Error(`timeout waiting for ${label}; got: ${(await tlines()).slice(from).join(" | ")}`);
  };
  mark = (await mlines()).length;
  await page.eval(`(() => {
    const c = document.querySelector('#container canvas');
    const t = document.querySelector('#container textarea');
    t.focus();
    c.dispatchEvent(new PointerEvent("pointermove", { clientX: 220, clientY: 220, pointerId: 1, pointerType: "mouse", bubbles: true }));
    return true;
  })()`);
  await waitLine(mark, /mods=0\b/, "clear modifiers before text overflow regression");
  await sleep(60);
  let tmark = (await tlines()).length;
  await page.eval(`(() => {
    const c = document.querySelector('#container canvas');
    const t = document.querySelector('#container textarea');
    for (let i = 0; i < 510; i++) {
      c.dispatchEvent(new WheelEvent("wheel", { clientX: 220, clientY: 220, deltaY: -100, deltaMode: 0, ctrlKey: (i % 2) === 0, bubbles: true, cancelable: true }));
    }
    t.value = "x";
    t.dispatchEvent(new InputEvent("input", { data: "x", inputType: "insertText", bubbles: true }));
    t.value = "";
    t.dispatchEvent(new InputEvent("input", { data: null, inputType: "deleteContentBackward", bubbles: true }));
    t.value = "y";
    t.dispatchEvent(new InputEvent("input", { data: "y", inputType: "insertText", bubbles: true }));
    return true;
  })()`);
  const bsOv = await waitText(tmark, /\btext=y$/, "same-burst input after Backspace overflow");
  assert(bsOv.lines.every(l => /\bbs=0\b/.test(l)),
    `spurious Backspace emitted after overflow: ${bsOv.lines.join(" | ")}`);

  // (j) R2 regression: compositionend overflow must still advance self.base by data so a trailing
  // non-composing input snapshot with base..data does not replay the overflowed composition.
  await sleep(80);
  tmark = (await tlines()).length;
  await page.eval(`(() => {
    const c = document.querySelector('#container canvas');
    const t = document.querySelector('#container textarea');
    for (let i = 0; i < 511; i++) {
      c.dispatchEvent(new WheelEvent("wheel", { clientX: 220, clientY: 220, deltaY: -100, deltaMode: 0, ctrlKey: (i % 2) === 0, bubbles: true, cancelable: true }));
    }
    t.dispatchEvent(new CompositionEvent("compositionstart", { data: "", bubbles: true }));
    t.value = "z";
    t.dispatchEvent(new CompositionEvent("compositionend", { data: "z", bubbles: true }));
    t.dispatchEvent(new InputEvent("input", { data: "z", inputType: "insertCompositionText", isComposing: false, bubbles: true }));
    t.value = "zw";
    t.dispatchEvent(new InputEvent("input", { data: "w", inputType: "insertText", isComposing: false, bubbles: true }));
    return true;
  })()`);
  const compOv = await waitText(tmark, /\btext=w$/, "trailing input after compositionend overflow");
  assert(!compOv.lines.some(l => /text=.*z/.test(l)),
    `overflowed composition replayed on trailing input: ${compOv.lines.join(" | ")}`);
  assert(compOv.lines.every(l => /\bbs=0\b/.test(l)),
    `unexpected Backspace after compositionend overflow: ${compOv.lines.join(" | ")}`);

  return "unfocused sync, ordered Ctrl/plain wheel, pointerup+keyup & pointerup+blur barriers (next-frame exact), and host/queue/text overflow recovery ok";
});

// titan-cui#7 + titan#477: one compile() bundle runs headlessly with ZERO cui-panel/cui-webgl
// bindings and ZERO <canvas>/<textarea> elements (both clean CLI return and formatted uncaught
// cui.Error), then launches the full interactive WebGL2 UI from the exact same wasmModule.
await run("BW-14:dual-mode-headless", async () => {
  const html = `<!doctype html><html><head><meta charset="utf-8"></head><body><script type="module">
    const dec = new TextDecoder();
    const imgMod = await import(${JSON.stringify(image("bw-probe"))});
    const bundle = await imgMod.compile();
    const runHeadless = async (args) => {
      const out = [];
      let located = 0;
      const inst = imgMod.default({
        ...bundle,
        locateFile: () => { located++; throw new Error("headless reuse must not locate wasm/trace"); },
        stdout: b => { out.push(dec.decode(b)); },
        stderr: () => {},
      });
      try {
        const res = await inst.run(args);
        return {
          kind: res.kind,
          status: res.status,
          bytes: dec.decode(res.bytes ?? new Uint8Array()),
          out: out.join(""),
          located,
          domCount: document.querySelectorAll("canvas, textarea").length,
        };
      } finally {
        await inst.dispose();
      }
    };
    const cli = await runHeadless(["headless-cli"]);
    const uncaught = await runHeadless(["uncaught-error"]);
    // Now launch interactive PANEL UI from the exact same compiled bundle (host-owned canvas + textarea, no PAGE grant).
    const stage = document.createElement("div");
    stage.id = "stage";
    stage.style.cssText = "position:fixed;inset:0;";
    const canvas = document.createElement("canvas");
    canvas.style.cssText = "display:block;width:100%;height:100%;";
    const textarea = document.createElement("textarea");
    stage.append(canvas, textarea);
    document.body.appendChild(stage);
    const [baseMod, panelMod, glMod] = await Promise.all([
      import(${JSON.stringify(BASE)}),
      import(${JSON.stringify(PANEL)}),
      import(${JSON.stringify(WEBGL)}),
    ]);
    const roots = { canvas, textarea };
    const generated = [baseMod, panelMod, glMod].map(m => m.createGenerated(roots, { allowAmbient: m.requestedGlobalAnchors }));
    const composed = baseMod.composeBindings(generated);
    const uiOut = [];
    let uiLocated = 0;
    let requestedDispose = false;
    let uiRunError = null;
    const uiInst = imgMod.default({
      ...bundle,
      ...composed,
      locateFile: () => { uiLocated++; throw new Error("UI reuse must not locate wasm/trace"); },
      stdout: b => { uiOut.push(dec.decode(b)); },
      stderr: () => {},
    });
    const dispose = () => {
      requestedDispose = true;
      return (window.__dualDisposing ??= uiInst.dispose());
    };
    window.__dual = {
      cli, uncaught, uiOut, uiInst,
      get uiLocated() { return uiLocated; },
      get uiRunError() { return uiRunError; },
      dispose,
    };
    await uiInst.initialize();
    uiInst.run([]).then(
      res => {
        if (!requestedDispose && res.kind === "failed") {
          uiRunError = \`UI run failed: \${dec.decode(res.bytes ?? new Uint8Array())}\`;
        }
      },
      err => {
        if (!requestedDispose) uiRunError = String(err?.stack ?? err);
      },
    );
    window.__dualReady = true;
  </script></body></html>`;
  return h.withVirtual("tests/browser/dual-mode.html", html, async () => {
    const page = await h.open("tests/browser/dual-mode.html", {}, { width: 480, height: 360 });
    try {
      await page.waitFor("window.__dualReady === true", 20000, "dual-mode ready");
      const r = await page.eval("({ cli: window.__dual.cli, uncaught: window.__dual.uncaught, uiLocated: window.__dual.uiLocated })");
      assert(r.cli.kind === "returned" && r.cli.status === 0, `headless-cli failed: ${JSON.stringify(r.cli)}`);
      assert(r.cli.out.includes("headless-cli=ok bytes=76800 err=cli.check: ok"), `unexpected headless-cli stdout: ${r.cli.out}`);
      assert(r.cli.located === 0 && r.cli.domCount === 0, `headless-cli touched locate/DOM: ${JSON.stringify(r.cli)}`);
      assert(r.uncaught.kind === "failed" && r.uncaught.status === 1, `uncaught-error status: ${JSON.stringify(r.uncaught)}`);
      assert(r.uncaught.bytes === "probe.fail: formatted uncaught error", `uncaught cui.Error bytes: ${JSON.stringify(r.uncaught.bytes)}`);
      assert(r.uncaught.located === 0 && r.uncaught.domCount === 0, `uncaught-error touched locate/DOM: ${JSON.stringify(r.uncaught)}`);
      assert(r.uiLocated === 0, `UI reuse called locateFile ${r.uiLocated} times`);
      await page.waitFor("window.__dual.uiOut.join('').includes('backend=webgl2')", 20000, "PANEL WebGL2 backend");
      const btnText = await page.waitFor("window.__dual.uiOut.join('').match(/button=([\\d,]+)/)?.[1] || ''", 20000, "UI button");
      const [x, y, w, h_] = btnText.split(",").map(Number);
      await page.click(x + w / 2, y + h_ / 2);
      await page.waitFor("window.__dual.uiOut.join('').includes('clicks=1')", 8000, "UI click");
      const runErr = await page.eval("window.__dual.uiRunError");
      assert(runErr === null, `unexpected UI run error: ${runErr}`);
      await page.eval("window.__dual.dispose()");
      const afterDisposeErr = await page.eval("window.__dual.uiRunError");
      assert(afterDisposeErr === null, `unexpected UI run error after dispose: ${afterDisposeErr}`);
      page.assertClean();
      return "1 compile() bundle -> headless CLI (0 DOM, 0 bindings), formatted uncaught cui.Error, and PANEL WebGL2 UI click ok";
    } finally {
      await page.eval("window.__dual?.dispose?.()").catch(() => {});
      await page.close();
    }
  });
});

// 0.4.0 mobile touch-scroll + inertia, slider directional lock, >= 44 pt touch density,
// raw 2-finger touch_region (coalesce="none"), pen/palm isolation, coarse pointer,
// live safe_area ResizeObserver flip, has_glyph, and beforeunload close interception.
await run("BW-15:mobile-touch-and-viewport", async open => {
  const page = await open({ image: image("bw-probe"), modules: [BASE, WEBGL, PAGE], mount: "page", container: "viewport", args: ["mobile"] }, { width: 390, height: 700 });
  await page.send("Emulation.setDeviceMetricsOverride", { width: 390, height: 699, deviceScaleFactor: 2, mobile: true });
  await page.send("Emulation.setTouchEmulationEnabled", { enabled: true, maxTouchPoints: 5 });
  await page.waitOutput(/meta=coarse:1,safe:0,0,0,0,glyphs:0,1/);
  const dfield = rectOf(await page.waitOutput(/dfield=([\d,]+)/));
  const dslider = rectOf(await page.waitOutput(/dslider=([\d,]+)/));
  const ditem1 = rectOf(await page.waitOutput(/ditem1=([\d,]+)/));
  const rawpad = rectOf(await page.waitOutput(/rawpad=([\d,]+)/));
  const ibtn = rectOf(await page.waitOutput(/intercept_btn=([\d,]+)/));
  const qbtn = rectOf(await page.waitOutput(/quit_btn=([\d,]+)/));
  assert(ditem1.h >= 44 && dslider.h >= 44, `DENSITY_TOUCH target height < 44: item=${ditem1.h}, slider=${dslider.h}`);

  // Live safe_area ResizeObserver update + 180 deg landscape flip via real CSS env(safe-area-inset-*)
  // driven by CDP Emulation.setSafeAreaInsetsOverride (requires viewport-fit=cover in page.html).
  await page.send("Emulation.setSafeAreaInsetsOverride", { insets: { top: 0, right: 0, bottom: 21, left: 47 } });
  await page.waitOutput(/meta=coarse:1,safe:0,0,21,47,glyphs:0,1/);
  await page.send("Emulation.setSafeAreaInsetsOverride", { insets: { top: 0, right: 47, bottom: 21, left: 0 } });
  await page.waitOutput(/meta=coarse:1,safe:0,47,21,0,glyphs:0,1/);
  await page.send("Emulation.setSafeAreaInsetsOverride", { insets: { top: 0, right: 0, bottom: 0, left: 0 } });
  await sleep(50);

  // Vertical swipe starting on the text field inside the scroll drawer scrolls with inertia,
  // zero textarea focus (checked AFTER sync_touch_keyboard runs), zero child clicks, zero slider drift.
  const yBefore = ditem1.y;
  await page.send("Input.dispatchTouchEvent", { type: "touchStart", touchPoints: [{ x: dfield.cx, y: dfield.cy, id: 1 }] });
  await sleep(16);
  for (let step = 1; step <= 6; step++) {
    await page.send("Input.dispatchTouchEvent", { type: "touchMove", touchPoints: [{ x: dfield.cx, y: dfield.cy - step * 22, id: 1 }] });
    await sleep(16);
  }
  await page.send("Input.dispatchTouchEvent", { type: "touchEnd", touchPoints: [] });
  await sleep(220);
  const activeAfterScroll = await page.eval("document.activeElement?.tagName || ''");
  assert(activeAfterScroll !== "TEXTAREA", `touch scroll over input focused textarea (${activeAfterScroll})`);
  const allY = [...(await out(page)).matchAll(/item1_y=(-?\d+)/g)].map(m => Number(m[1]));
  assert(allY.length >= 2 && allY[allY.length - 1] < yBefore - 80, `drawer did not touch-scroll: before=${yBefore}, trace=${allY.join(",")}`);
  assert(!(await out(page)).includes("item_clicks="), "touch-scroll fired a stray item click");
  assert(!(await out(page)).includes("sval="), "touch-scroll mutated slider value");

  // Scroll back near top so slider is visible, then horizontal drag mutates slider without opening keyboard.
  await page.send("Input.dispatchTouchEvent", { type: "touchStart", touchPoints: [{ x: dfield.cx, y: dfield.cy + 40, id: 2 }] });
  await sleep(16);
  for (let step = 1; step <= 8; step++) {
    await page.send("Input.dispatchTouchEvent", { type: "touchMove", touchPoints: [{ x: dfield.cx, y: dfield.cy + 40 + step * 35, id: 2 }] });
    await sleep(16);
  }
  await page.send("Input.dispatchTouchEvent", { type: "touchEnd", touchPoints: [] });
  await sleep(300);
  const slRects = [...(await out(page)).matchAll(/dslider=([\d,]+)/g)];
  const slNow = rectOf(slRects[slRects.length - 1]);
  await page.send("Input.dispatchTouchEvent", { type: "touchStart", touchPoints: [{ x: slNow.x + slNow.w * 0.25, y: slNow.cy, id: 3 }] });
  await sleep(20);
  await page.send("Input.dispatchTouchEvent", { type: "touchMove", touchPoints: [{ x: slNow.x + slNow.w * 0.75, y: slNow.cy, id: 3 }] });
  await sleep(20);
  await page.send("Input.dispatchTouchEvent", { type: "touchEnd", touchPoints: [] });
  const sm = await page.waitOutput(/sval=([\d.]+)/);
  assert(Number(sm[1]) > 50.0, `horizontal slider drag did not raise value: ${sm[1]}`);

  // Raw 2-finger touch inside touch_region updates BOTH finger coordinates simultaneously (coalesce="none")
  // and emits zero synthetic pinch-to-wheel.
  const x1a = Math.round(rawpad.cx - 30), x2a = Math.round(rawpad.cx + 30), ry = Math.round(rawpad.cy);
  await page.send("Input.dispatchTouchEvent", { type: "touchStart", touchPoints: [{ x: x1a, y: ry, id: 20 }, { x: x2a, y: ry, id: 21 }] });
  await sleep(25);
  await page.send("Input.dispatchTouchEvent", { type: "touchMove", touchPoints: [{ x: x1a - 45, y: ry, id: 20 }, { x: x2a + 45, y: ry, id: 21 }] });
  await sleep(25);
  await page.send("Input.dispatchTouchEvent", { type: "touchEnd", touchPoints: [] });
  const rtm = await page.waitOutput(new RegExp(`rawtouch=n:2,p1:${x1a - 45},${ry},p2:${x2a + 45},${ry}`));
  assert(rtm, "raw 2-finger simultaneous move did not preserve both slots");
  await sleep(80);
  assert(!(await out(page)).includes("rawwheel="), "touch_region leaked synthetic pinch-to-wheel");

  // Pen/palm isolation: pen down sets POINTER_PEN without focusing textarea; simultaneous palm touch
  // does not release the pen stroke.
  await page.eval(`document.querySelector('#container canvas').dispatchEvent(new PointerEvent("pointerdown", { clientX: ${rawpad.cx}, clientY: ${rawpad.cy}, button: 0, buttons: 1, pointerId: 77, pointerType: "pen", bubbles: true })); true`);
  await page.waitOutput(/pad_down=1,pk=2/);
  assert((await page.eval("document.activeElement?.tagName || ''")) !== "TEXTAREA", "pen down focused textarea");
  await page.send("Input.dispatchTouchEvent", { type: "touchStart", touchPoints: [{ x: rawpad.cx + 40, y: rawpad.cy + 20, id: 30 }] });
  await sleep(30);
  await page.send("Input.dispatchTouchEvent", { type: "touchEnd", touchPoints: [] });
  await sleep(30);
  assert(!(await out(page)).includes("pad_down=0,pk=2"), "palm touch released active pen stroke");
  await page.eval(`document.querySelector('#container canvas').dispatchEvent(new PointerEvent("pointerup", { clientX: ${rawpad.cx}, clientY: ${rawpad.cy}, button: 0, buttons: 0, pointerId: 77, pointerType: "pen", bubbles: true })); true`);
  await page.waitOutput(/pad_down=0,pk=2/);

  // Close interception attaches/detaches window beforeunload listener; close_requested() stays false.
  // Move the pointer onto the button and let a frame draw after the pen stroke before clicking.
  await page.mouse("mouseMoved", ibtn.cx, ibtn.cy, "none", 0, 0);
  await sleep(100);
  await page.click(ibtn.cx, ibtn.cy);
  await page.waitOutput(/intercept=1,req=0/);
  const buOn = (await page.listenersOf("window")).filter(l => l === "beforeunload").length;
  assert(buOn >= 1, `expected beforeunload listener when intercept=true, got ${buOn}`);
  const prevOn = await page.eval("(() => { const ev = new Event('beforeunload', { cancelable: true }); window.dispatchEvent(ev); return ev.defaultPrevented; })()");
  assert(prevOn === true, `expected beforeunload defaultPrevented=true when intercept=true, got ${prevOn}`);
  await page.click(ibtn.cx, ibtn.cy);
  await page.waitOutput(/intercept=0,req=0/);
  const buOff = (await page.listenersOf("window")).filter(l => l === "beforeunload").length;
  assert(buOff === 0, `expected 0 beforeunload listeners when intercept=false, got ${buOff}`);
  const prevOff = await page.eval("(() => { const ev = new Event('beforeunload', { cancelable: true }); window.dispatchEvent(ev); return ev.defaultPrevented; })()");
  assert(prevOff === false, `expected beforeunload defaultPrevented=false when intercept=false, got ${prevOff}`);

  // Re-arm close interception, then call App:quit(): quit() must detach beforeunload cleanly.
  await page.click(ibtn.cx, ibtn.cy);
  await page.waitOutput(/intercept=1,req=0[\s\S]*intercept=0,req=0[\s\S]*intercept=1,req=0/);
  assert((await page.listenersOf("window")).filter(l => l === "beforeunload").length >= 1, "re-arming intercept did not attach beforeunload");
  await page.click(qbtn.cx, qbtn.cy);
  await page.waitOutput(/quit_called=1/);
  await sleep(60);
  const buQuit = (await page.listenersOf("window")).filter(l => l === "beforeunload").length;
  assert(buQuit === 0, `expected 0 beforeunload listeners after App:quit(), got ${buQuit}`);
  const prevQuit = await page.eval("(() => { const ev = new Event('beforeunload', { cancelable: true }); window.dispatchEvent(ev); return ev.defaultPrevented; })()");
  assert(prevQuit === false, `expected beforeunload defaultPrevented=false after App:quit(), got ${prevQuit}`);

  // Confined PANEL mount degrades cleanly to desktop defaults (coarse=0, safe=0,0,0,0).
  const panel = await open({ image: image("bw-probe"), modules: [BASE, WEBGL, PANEL], mount: "panel", args: ["mobile"] }, { width: 390, height: 700 });
  await panel.waitOutput(/meta=coarse:0,safe:0,0,0,0,glyphs:0,1/);
  await panel.close();

  return `coarse+safe_area flip ok (real env), touch-scroll+inertia ok (0 kb/clicks), slider=${sm[1]}, raw 2-finger ok (0 wheel), pen+palm ok, beforeunload ${buOn}->${buOff}->quit:${buQuit}, panel=0`;
});

await glCases({ run, image, mod, shots, sleep, assert, out, rectOf, colorCount, pixel, url });
await exampleCases({ run, h, deployed, webImage, webMod, shots, sleep, assert, out, rectOf, colorCount, pixel, decodePng });

await h.close();
const failed = results.filter(r => !r.ok);
const skipped = results.filter(r => r.skipped);
const unmatched = cases.filter(c => !selected.has(c));
for (const c of unmatched) console.log(`FAIL --case ${c}: no such case`);
const ran = results.length - skipped.length;
const skips = skipped.length ? `, ${skipped.length} skipped (${skipped.map(r => r.name).join(", ")})` : "";
console.log(`\n${ran - failed.length}/${ran} browser gates passed${skips}`);
process.exitCode = failed.length || unmatched.length ? 1 : 0;
