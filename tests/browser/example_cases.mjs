// titan-cui example pages as deployed (`make browser-examples`; Phase 3 design §9.1,
// binding addendum §8), run by tests/browser/run.mjs. Each case loads a page from
// --web-root, checks that it renders with no console error or page exception, saves a
// screenshot and drives one scripted interaction. The pages are the shipped ones:
// instrumentation (animation-frame counting) is injected before the page's scripts,
// never written into them. Coordinates come from the examples' own layout, which is
// the same in the browser as in the native offscreen tests at the same size.

import { readFile } from "node:fs/promises";
import { dirname, join as joinPath, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "../..");

// Counts requestAnimationFrame calls (titan:raf schedules every animation frame with it).
const COUNT_RAF = `(() => {
  const real = window.requestAnimationFrame.bind(window);
  window.__raf = 0;
  window.requestAnimationFrame = cb => { window.__raf++; return real(cb); };
})();`;

// Detaches the HUD the moment the page defines its handle, while the program is still
// starting (before it has handed over its callables), and records the state it saw.
const DETACH_EARLY = `(() => {
  let hud;
  Object.defineProperty(window, "orbitalHud", {
    configurable: true,
    get: () => hud,
    set: v => { hud = v; queueMicrotask(() => { window.__detachState = v.state; v.detach(); }); },
  });
})();`;

// Records, for every wheel and keydown that reaches the window, whether its default
// was prevented on the way (by the HUD's listener on its hit target).
const RECORD_DEFAULTS = `(() => {
  window.__wheel = [];
  window.__keys = [];
  addEventListener("wheel", e => window.__wheel.push(e.defaultPrevented), { passive: true });
  addEventListener("keydown", e => window.__keys.push(e.code + ":" + e.defaultPrevented));
})();`;

// Tracks the WebGL objects the HUD program's image creates (its frames are on the stack)
// apart from the page's own, so a test can check which side deleted what.
const TRACK_HUD_GL = `(() => {
  Error.stackTraceLimit = 64;
  const P = WebGL2RenderingContext.prototype;
  const hud = new Set();
  let host = 0;
  window.__gl = { hud, host: () => host };
  const fromHud = () => /orbital-hud-hud\\.(mjs|wasm)/.test(new Error().stack);
  for (const kind of ["Buffer", "Texture", "VertexArray", "Program", "Shader", "Sampler", "Framebuffer", "Renderbuffer"]) {
    const create = P["create" + kind], remove = P["delete" + kind];
    P["create" + kind] = function (...args) {
      const o = create.apply(this, args);
      if (o) { if (fromHud()) hud.add(o); else host++; }
      return o;
    };
    P["delete" + kind] = function (o, ...args) { if (!hud.delete(o) && o) host--; return remove.call(this, o, ...args); };
  }
})();`;

export async function exampleCases({ run, h, deployed, shots, sleep, assert, colorCount, pixel }) {
  const join = (...parts) => parts.join("/");
  const raf = page => page.eval("window.__raf");
  const rafOver = async (page, ms) => { const r0 = await raf(page); await sleep(ms); return (await raf(page)) - r0; };
  const near = ([r, g, b], [r2, g2, b2], tol) => Math.abs(r - r2) <= tol && Math.abs(g - g2) <= tol && Math.abs(b - b2) <= tol;
  const diff = (a, b) => { let n = 0; for (let i = 0; i < a.data.length; i += 4) if (!near([a.data[i], a.data[i + 1], a.data[i + 2]], [b.data[i], b.data[i + 1], b.data[i + 2]], 24)) n++; return n; };
  // Opens a deployed page; `fn(page)` runs against it and the page is always closed.
  const withPage = async (example, file, view, opts, fn) => {
    const page = await h.open(await deployed(example, file), {}, view, opts);
    try {
      const note = await fn(page);
      page.assertClean();
      return note;
    } finally { await page.close(); }
  };

  // hello-cui: the panel page renders; a click on the button updates its counter.
  await run("EX:hello-cui:index", () => withPage("hello-cui", "index.html", { width: 480, height: 360 }, {}, async page => {
    await sleep(2500);
    const before = await page.screenshot(join(shots, "ex-hello-cui.png"));
    assert(colorCount(before) > 20, "hello-cui drew nothing");
    // examples/hello-cui at 480x360: the "Click me" button's center.
    await page.click(HELLO_BUTTON.x, HELLO_BUTTON.y);
    await sleep(600);
    const after = await page.screenshot();
    const changed = diff(before, after);
    assert(changed > 30, `the counter did not change after a click (${changed} pixels)`);
    return `rendered; a click changed ${changed} pixels (the counter)`;
  }));

  // caffeine-instrument, full page: the default day renders, idles, and a click on the
  // chart at 16:00 pours a fourth cup, which turns the verdict into a warning (drawn in
  // the accent color on the dot-matrix display).
  await run("EX:caffeine-instrument:index", () => withPage("caffeine-instrument", "index.html", { width: 900, height: 700 }, { init: COUNT_RAF }, async page => {
    await sleep(2500);
    const idle = await rafOver(page, 1000);
    assert(idle === 0, `still: ${idle} animation frames in 1 s`);
    const before = await page.screenshot(join(shots, "ex-caffeine-instrument.png"));
    assert(colorCount(before) > 20, "caffeine-instrument drew nothing");
    const accentIn = img => { let n = 0; for (let y = VERDICT.y0; y < VERDICT.y1; y++) for (let x = 30; x < 870; x++) if (near(pixel(img, x, y), CAFFEINE_ACCENT, 30)) n++; return n; };
    assert(accentIn(before) === 0, "the default verdict is a time, not a warning");
    await page.click(CHART_16H.x, CHART_16H.y);
    await sleep(900);
    const after = await page.screenshot(join(shots, "ex-caffeine-instrument-poured.png"));
    const warned = accentIn(after);
    assert(warned > 200, `the verdict did not turn into a warning (${warned} accent pixels)`);
    return `rendered, idle; a click at 16:00 poured a cup and the verdict warns (${warned} accent pixels)`;
  }));

  // async-dashboard, full page, live: samples arrive every 500 ms and each redraws the
  // page (a redraw requested from another Task presents without waiting for an animation
  // frame), never a running animation loop; Ctrl+K opens the palette, "pause" + Enter
  // pauses the feed, and then the page takes no animation frames and does not change.
  await run("EX:async-dashboard:index", () => withPage("async-dashboard", "index.html", { width: 1100, height: 720 }, { init: COUNT_RAF }, async page => {
    await sleep(2500);
    const a = await page.screenshot(join(shots, "ex-async-dashboard.png"));
    assert(colorCount(a) > 20, "async-dashboard drew nothing");
    const live = await rafOver(page, 2000);
    assert(live <= 40, `live: ${live} animation frames in 2 s (four samples)`);
    const b = await page.screenshot();
    const moved = diff(a, b);
    assert(moved > 50, `the samples did not redraw the page (${moved} pixels)`);
    // Focus the app (an empty spot in the sidebar), then the palette.
    await page.click(100, 600);
    // Ctrl down, K, Ctrl up: the release of Control is what clears CUI's modifier state.
    await page.send("Input.dispatchKeyEvent", { type: "rawKeyDown", key: "Control", code: "ControlLeft", modifiers: 2, windowsVirtualKeyCode: 17 });
    await page.key("k", "KeyK", { modifiers: 2, windowsVirtualKeyCode: 75 });
    await page.send("Input.dispatchKeyEvent", { type: "keyUp", key: "Control", code: "ControlLeft", modifiers: 0, windowsVirtualKeyCode: 17 });
    await sleep(500);
    await page.screenshot(join(shots, "ex-async-dashboard-palette.png"));
    await page.insertText("pause");
    await sleep(300);
    await page.key("Enter", "Enter", { windowsVirtualKeyCode: 13 });
    await sleep(1500);
    const paused = await rafOver(page, 2000);
    assert(paused === 0, `paused: ${paused} animation frames in 2 s`);
    const c = await page.screenshot(join(shots, "ex-async-dashboard-paused.png"));
    await sleep(1200);
    const still = diff(c, await page.screenshot());
    assert(still === 0, `the paused page changed (${still} pixels)`);
    return `live ${live} rAF in 2 s, samples redrew ${moved} pixels; Ctrl+K "pause" Enter: 0 rAF in 2 s, page still`;
  }));

  // workbench-studio, full page: the scripted assistant plays its answer (each event
  // presents one frame, no animation loop), then the page is still; the editor shows
  // Titan keywords in the highlight color, and the Diff tab shows the edit.
  await run("EX:workbench-studio:index", () => withPage("workbench-studio", "index.html", { width: 1280, height: 900 }, { init: COUNT_RAF }, async page => {
    await sleep(7500);
    const a = await page.screenshot(join(shots, "ex-workbench-studio.png"));
    const KEYWORD = [198, 153, 248];
    let kw = 0;
    for (let y = 62; y < 330; y++) for (let x = 280; x < 820; x++) if (near(pixel(a, x, y), KEYWORD, 12)) kw++;
    assert(kw > 250, `Titan keywords are not highlighted in the browser (${kw} pixels)`);
    const idle = await rafOver(page, 2000);
    assert(idle <= 2, `finished: ${idle} animation frames in 2 s`);
    await page.click(313, 30);
    await sleep(800);
    const b = await page.screenshot(join(shots, "ex-workbench-studio-diff.png"));
    const changed = diff(a, b);
    assert(changed > 5000, `the Diff tab did not open (${changed} pixels)`);
    // Drag main.titan (row 2 of the file tree) onto the tests folder (row 5): the rows
    // between them are redrawn in their new order; README.md (row 7) stays put.
    const row = k => 87 + 32 * (k - 1);
    await page.mouse("mouseMoved", 110, row(2), "none", 0, 0);
    await sleep(50);
    await page.mouse("mousePressed", 110, row(2), "left", 1, 1);
    for (let k = 1; k <= 12; k++) {
      await sleep(30);
      await page.mouse("mouseMoved", 110 - 20 * k / 12, row(2) + (row(5) - row(2)) * k / 12, "left", 0, 1);
    }
    await sleep(100);
    await page.mouse("mouseReleased", 90, row(5), "left", 1, 0);
    await sleep(600);
    const c = await page.screenshot(join(shots, "ex-workbench-studio-moved.png"));
    let moved = 0, kept = 0;
    for (let y = row(2) - 12; y < row(6) + 12; y++) for (let x = 40; x < 200; x++) if (!near(pixel(b, x, y), pixel(c, x, y), 24)) moved++;
    for (let y = row(7) - 12; y < row(7) + 12; y++) for (let x = 40; x < 200; x++) if (!near(pixel(b, x, y), pixel(c, x, y), 24)) kept++;
    assert(moved > 300, `the tree did not change after the drag (${moved} pixels)`);
    assert(kept === 0, `README.md moved (${kept} pixels)`);
    return `keyword pixels ${kw}, finished ${idle} rAF in 2 s, Diff tab changed ${changed} pixels; tree drag redrew ${moved} pixels, README.md row unchanged`;
  }));

  // orbital-hud, full page: playing frames are paced by animation frames (they are
  // requested through the frame's own context); paused, the page takes none.
  await run("EX:orbital-hud:index", () => withPage("orbital-hud", "index.html", { width: 960, height: 600 }, { init: COUNT_RAF }, async page => {
    await sleep(2500);
    const playing = await rafOver(page, 1000);
    assert(playing >= 10 && playing <= 240, `playing: ${playing} animation frames in 1 s`);
    const a = await page.screenshot(join(shots, "ex-orbital-hud.png"));
    assert(colorCount(a) > 20, "orbital-hud drew nothing");
    await sleep(300);
    const b = await page.screenshot();
    assert(diff(a, b) > 0, "the satellite does not move while playing");
    await page.click(ORBIT_PLAY.x, ORBIT_PLAY.y);   // Pause
    await sleep(700);
    const paused = await rafOver(page, 1000);
    assert(paused === 0, `paused: ${paused} animation frames in 1 s`);
    const c = await page.screenshot();
    await sleep(500);
    assert(diff(c, await page.screenshot()) === 0, "the picture changes while paused");
    await page.click(ORBIT_PLAY.x, ORBIT_PLAY.y);   // Play
    await sleep(500);
    const resumed = await rafOver(page, 1000);
    assert(resumed >= 10, `resumed: ${resumed} animation frames in 1 s`);
    return `playing ${playing} rAF/s, paused ${paused}, resumed ${resumed}`;
  }));

  // orbital-hud ?snapshot: the paused state the screenshots show.
  await run("EX:orbital-hud:snapshot", () => withPage("orbital-hud", "index.html", { width: 960, height: 600 }, { query: "snapshot", init: COUNT_RAF }, async page => {
    await sleep(2500);
    const img = await page.screenshot(join(shots, "ex-orbital-hud-snapshot.png"));
    assert(colorCount(img) > 20, "the snapshot drew nothing");
    const idle = await rafOver(page, 1000);
    assert(idle === 0, `a snapshot takes ${idle} animation frames in 1 s`);
    return "rendered; idle";
  }));

  // orbital-hud in a fixed 480x360 panel of an article: the panel keeps its size, wheel
  // input over it goes to the app, and the article still scrolls elsewhere.
  await run("EX:orbital-hud:panel", () => withPage("orbital-hud", "panel.html", { width: 800, height: 600 }, { query: "snapshot" }, async page => {
    await sleep(2500);
    const box = await page.eval("(() => { const b = document.querySelector('#orbit canvas').getBoundingClientRect(); return [b.left, b.top, b.width, b.height]; })()");
    assert(box[2] === 480 && box[3] === 360, `panel canvas ${box[2]}x${box[3]}`);
    const img = await page.screenshot(join(shots, "ex-orbital-hud-panel.png"));
    assert(colorCount(img) > 20, "the panel drew nothing");
    await page.wheel(box[0] + 400, box[1] + 200, 0, 300);
    await sleep(400);
    const inside = await page.eval("window.scrollY");
    assert(inside === 0, `wheel over the panel scrolled the article to ${inside}`);
    await page.wheel(box[0] + 400, box[1] + box[3] + 60, 0, 300);
    await sleep(400);
    const outside = await page.eval("window.scrollY");
    assert(outside > 0, "wheel over the article did not scroll it");
    return `480x360; wheel over the panel kept scrollY 0, over the article scrolled to ${outside}`;
  }));

  // orbital-hud --overlay: the page's star field shows through wherever the app draws nothing.
  await run("EX:orbital-hud:overlay", () => withPage("orbital-hud", "overlay.html", { width: 960, height: 600 }, { query: "snapshot" }, async page => {
    await sleep(2500);
    const img = await page.screenshot(join(shots, "ex-orbital-hud-overlay.png"));
    const SKY = [0x10, 0x1a, 0x3a];
    // A strip along the bottom of the orbit view, below the ellipse.
    let sky = 0, total = 0;
    for (let x = 400; x < 940; x++) for (let y = 580; y < 596; y++) { total++; if (near(pixel(img, x, y), SKY, 2)) sky++; }
    assert(sky > total * 0.9, `the page's sky shows through in ${sky} of ${total} pixels`);
    const panel = pixel(img, 120, 300);
    assert(!near(panel, SKY, 8), `the panel is not drawn over the sky at (120,300): ${panel}`);
    return `sky visible in ${sky}/${total} pixels around the orbit; the panel drawn over it`;
  }));

  // orbital-hud's HUD over the page's WebGL2 scene (binding addendum §8): the program
  // paces its frames on animation frames; a click in the panel's hit target toggles
  // play, a click outside reaches the page; detaching leaves no listener, animation
  // frame or panel GL object behind, and the page's context and scene live on.
  // orbital-hud's panel as a HUD over the page's WebGL2 scene (binding addendum §8.1,
  // §8.2): paced by animation frames only while something changes; input inside the hit
  // target is the panel's, outside it the page's; keyboard input only while the panel
  // has focus; no frames while the panel has no area or the context is lost; a lost
  // drag does not stick; detach leaves no listener, animation frame, panel GL object or
  // hit target behind.
  await run("EX:orbital-hud:hud", () => withPage("orbital-hud", "hud.html", { width: 960, height: 600 }, { init: COUNT_RAF + TRACK_HUD_GL + RECORD_DEFAULTS }, async page => {
    const SKY = [0x10, 0x1a, 0x3a], BLUE = [38, 99, 235], GREEN = [33, 196, 94];
    const eval_ = expr => page.eval(expr);
    const panelShown = img => !near(pixel(img, 100, 300), SKY, 8);
    // Play/Pause, then the pointer leaves the panel (once the click has been taken: a
    // press, release and leave in one frame's input is no click).
    const clickPlayAndLeave = async () => {
      await page.click(ORBIT_PLAY.x, ORBIT_PLAY.y);
      await sleep(300);
      await page.mouse("mouseMoved", EARTH.x, EARTH.y, "none", 0, 0);
    };
    await page.waitFor("window.orbitalHud && window.orbitalHud.state === 'running'", 20000);
    await sleep(1500);
    const playing = await rafOver(page, 1000);
    assert(playing >= 10 && playing <= 240, `playing: ${playing} animation frames in 1 s`);
    const shot = await page.screenshot(join(shots, "ex-orbital-hud-hud.png"));
    let sky = 0;
    for (let x = 700; x < 940; x++) if (near(pixel(shot, x, 590), SKY, 3)) sky++;
    assert(sky > 200, `the page's scene is not under the panel's frame (${sky}/240 sky pixels)`);
    assert(panelShown(shot), "no panel over the scene at (100,300)");
    const objects = await eval_("window.__gl.hud.size");
    assert(objects > 0, "the panel made no GL objects");
    const listening = await page.listeners("#hud-target");
    for (const type of ["pointerdown", "lostpointercapture", "wheel", "keydown", "focus", "blur"]) {
      assert(listening && listening.includes(type), `hit target listeners ${listening}: no ${type}`);
    }
    await page.wheel(100, 300, 0, 40);
    await sleep(200);
    assert(await eval_("window.__wheel.at(-1)") === true, "a wheel over the panel kept its default");
    // Inside the hit target: the panel's Play/Pause (the window's layout: a 16-point column).
    await page.click(ORBIT_PLAY.x, ORBIT_PLAY.y);
    await sleep(700);
    const paused = await rafOver(page, 1000);
    assert(paused === 0, `paused: ${paused} animation frames in 1 s`);

    // A drag on the eccentricity slider that loses its pointer capture is cancelled: the
    // knob stays where the drag left it when the pointer moves on with its button down.
    const knob0 = knobX(await page.screenshot());
    assert(knob0 > 40, "no eccentricity knob");
    await page.mouse("mouseMoved", knob0, E_SLIDER_Y, "none", 0, 0);
    await page.mouse("mousePressed", knob0, E_SLIDER_Y, "left", 1, 1);
    for (let k = 1; k <= 6; k++) { await page.mouse("mouseMoved", knob0 + 5 * k, E_SLIDER_Y, "left", 0, 1); await sleep(30); }
    await sleep(300);
    const dragged = knobX(await page.screenshot());
    assert(Math.abs(dragged - (knob0 + 30)) <= 4, `the drag did not move the knob: ${knob0} → ${dragged}`);
    await eval_("document.getElementById('hud-target').releasePointerCapture(1), true");
    await sleep(200);
    for (let k = 1; k <= 8; k++) { await page.mouse("mouseMoved", dragged + 10 * k, E_SLIDER_Y, "left", 0, 1); await sleep(30); }
    await sleep(300);
    const after_loss = knobX(await page.screenshot());
    assert(Math.abs(after_loss - dragged) <= 2, `the lost drag stuck: the knob followed the pointer ${dragged} → ${after_loss}`);
    await page.mouse("mouseReleased", dragged + 80, E_SLIDER_Y, "left", 1, 0);

    // Outside it: the page's own handler recolors the Earth and asks for one frame. The
    // pointer leaves the panel first (its hover fades out over a few dozen frames).
    await page.mouse("mouseMoved", EARTH.x, EARTH.y, "none", 0, 0);
    await sleep(1000);
    const settled = await rafOver(page, 500);
    assert(settled === 0, `the panel did not settle after the pointer left it: ${settled} animation frames`);
    const before = pixel(await page.screenshot(), EARTH.x, EARTH.y);
    assert(near(before, BLUE, 12), `the Earth is not blue before the click: ${before}`);
    const r0 = await raf(page);
    await page.click(EARTH.x, EARTH.y);
    await sleep(600);
    const after = pixel(await page.screenshot(join(shots, "ex-orbital-hud-hud-host-click.png")), EARTH.x, EARTH.y);
    assert(near(after, GREEN, 12), `the page's click did not recolor the Earth: ${after}`);
    const repaint = (await raf(page)) - r0;
    assert(repaint >= 1 && repaint <= 4, `the host's request took ${repaint} animation frames`);
    const still = await rafOver(page, 1000);
    assert(still === 0, `the panel did not see the page's click, and stays paused: ${still} animation frames`);

    // Keyboard: the page's keys keep their defaults while the panel lacks focus; Tab
    // focuses the hit target, Tab again the panel's first control (Play), Space plays and
    // pauses; Escape gives focus back and the panel no longer sees Space.
    const key = async (k, code, vk, text) => { await page.key(k, code, { windowsVirtualKeyCode: vk, text }); await sleep(250); };
    await key(" ", "Space", 32, " ");
    assert(await eval_("window.__keys.at(-1)") === "Space:false", "the page's Space was prevented");
    assert(await rafOver(page, 600) === 0, "Space played the panel without focus");
    await key("Tab", "Tab", 9);
    assert(await eval_("document.activeElement.id") === "hud-target", "Tab did not focus the panel");
    await key("Tab", "Tab", 9);
    assert(await eval_("window.__keys.at(-1)") === "Tab:true", "the panel's Tab kept its default");
    await key(" ", "Space", 32, " ");
    assert(await eval_("window.__keys.at(-1)") === "Space:true", "the panel's Space kept its default");
    await sleep(400);
    const keyed = await rafOver(page, 1000);
    assert(keyed >= 10, `Tab, Space did not play the orbit: ${keyed} animation frames in 1 s`);
    await key(" ", "Space", 32, " ");
    await sleep(700);
    assert(await rafOver(page, 1000) === 0, "Space did not pause the orbit");
    await key("Escape", "Escape", 27);
    assert(await eval_("document.activeElement.id") !== "hud-target", "Escape left the panel focused");
    await key(" ", "Space", 32, " ");
    assert(await eval_("window.__keys.at(-1)") === "Space:false", "Space after Escape was prevented");
    assert(await rafOver(page, 800) === 0, "the panel saw Space after Escape");

    // No area: no animation frames, playing or not; the first resize back takes one frame
    // (paused) or resumes the animation (playing).
    const target = "document.getElementById('hud-target')";
    await clickPlayAndLeave();
    await sleep(800);
    const replaying = await rafOver(page, 1000);
    await page.screenshot(join(shots, "ex-orbital-hud-hud-replay.png"));
    assert(replaying >= 10, `Play did not play the orbit again: ${replaying} animation frames in 1 s`);
    await eval_(`${target}.style.width = '0px', true`);
    await sleep(500);
    const hidden_playing = await rafOver(page, 1000);
    assert(hidden_playing === 0, `playing with no panel area: ${hidden_playing} animation frames in 1 s`);
    await eval_(`${target}.style.width = '', true`);
    await sleep(500);
    const restored_playing = await rafOver(page, 1000);
    assert(restored_playing >= 10, `the restored panel did not resume playing: ${restored_playing} animation frames`);
    assert(panelShown(await page.screenshot()), "the restored panel is not drawn");
    await clickPlayAndLeave();
    await sleep(1200);
    assert(await rafOver(page, 500) === 0, "not paused");
    await eval_(`${target}.style.width = '0px', true`);
    await sleep(500);
    assert(await rafOver(page, 1000) === 0, "paused with no panel area: animation frames");
    const r1 = await raf(page);
    await eval_(`${target}.style.width = '', true`);
    await sleep(800);
    const one = (await raf(page)) - r1;
    assert(one >= 1 && one <= 3, `the first resize back took ${one} animation frames`);

    // A lost context: no frames while it is lost (playing), the panel back after the
    // restore with a new Hud's GL objects.
    await clickPlayAndLeave();
    await sleep(800);
    await eval_("window.__lose = document.getElementById('scene').getContext('webgl2').getExtension('WEBGL_lose_context'), window.__lose.loseContext(), true");
    await sleep(500);
    const lost = await rafOver(page, 1000);
    assert(lost === 0, `playing with a lost context: ${lost} animation frames in 1 s`);
    await eval_("window.__lose.restoreContext(), true");
    await sleep(1500);
    const back = await rafOver(page, 1000);
    assert(back >= 10, `the orbit did not resume after the restore: ${back} animation frames`);
    const restored = await page.screenshot(join(shots, "ex-orbital-hud-hud-restored.png"));
    assert(panelShown(restored), "no panel after the restore");
    assert(await eval_("window.__gl.hud.size") === objects, "the restored panel's GL objects");
    await clickPlayAndLeave();
    await sleep(1200);

    // Detach: close() → main returns → release both callables → dispose → hit target retired.
    const hostObjects = await eval_("window.__gl.host()");
    await eval_("window.orbitalHud.detach()");
    assert(await eval_("window.orbitalHud.state") === "detached", "not detached");
    assert(await eval_("window.__gl.hud.size") === 0, "panel GL objects left after close");
    assert(await eval_("window.__gl.host()") === hostObjects, "the panel deleted page GL objects");
    const left = await page.listeners("#hud-target");
    assert(left && left.length === 0, `hit target listeners after detach: ${left}`);
    const idle = await rafOver(page, 1000);
    assert(idle === 0, `animation frames after detach: ${idle}`);
    assert(await eval_("!document.getElementById('scene').getContext('webgl2').isContextLost()"), "the page's context was lost");
    // Without the panel, the page's scene centers the Earth in the whole canvas.
    const alone = await page.screenshot(join(shots, "ex-orbital-hud-hud-detached.png"));
    const earth = pixel(alone, CANVAS_CENTER.x, CANVAS_CENTER.y);
    assert(near(earth, GREEN, 12), `the page no longer draws its scene: ${earth}`);
    assert(!panelShown(alone) || near(pixel(alone, 100, 300), [229, 235, 255], 30), "the panel is still drawn after detach");
    // The former panel region is the scene's: the topmost element there, the page's click
    // handler, unprevented wheels, and no focusable hit target.
    assert(await eval_("document.elementFromPoint(100, 300).id") === "scene", "the hit target still covers the panel region");
    await page.click(100, 300);
    await sleep(400);
    const recolored = pixel(await page.screenshot(), CANVAS_CENTER.x, CANVAS_CENTER.y);
    assert(near(recolored, BLUE, 12), `a click in the former panel region did not reach the page: ${recolored}`);
    await page.wheel(100, 300, 0, 40);
    await sleep(200);
    assert(await eval_("window.__wheel.at(-1)") === false, "a wheel in the former panel region was prevented");
    assert(await eval_(`${target}.hidden && ${target}.tabIndex === -1`), "the hit target is still focusable");
    return `playing ${playing} rAF/s, ${objects} panel GL objects; lost drag cancelled (knob ${dragged} → ${after_loss}); `
      + `keyboard only while focused (Tab, Space played ${keyed} rAF/s); no area 0 rAF playing and paused, ${one} frame back; `
      + `lost context 0 rAF, restored ${back} rAF/s; detached: 0 listeners, 0 panel objects, ${hostObjects} page objects kept, `
      + `0 rAF, the region's clicks and wheels the page's`;
  }));

  // The page detaches while the program is still starting: the teardown waits for it,
  // closes it and leaves the page alone, with nothing of the panel left.
  await run("EX:orbital-hud:hud:early", () => withPage("orbital-hud", "hud.html", { width: 960, height: 600 }, { init: COUNT_RAF + TRACK_HUD_GL + DETACH_EARLY }, async page => {
    await page.waitFor("window.orbitalHud && window.orbitalHud.state === 'detached'", 20000);
    const seen = await page.eval("window.__detachState");
    assert(seen === "starting", `detach was not asked for while starting (${seen})`);
    const left = await page.listeners("#hud-target");
    assert(left && left.length === 0, `hit target listeners after an early detach: ${left}`);
    assert(await page.eval("window.__gl.hud.size") === 0, "panel GL objects left after an early detach");
    const idle = await rafOver(page, 1000);
    assert(idle === 0, `animation frames after an early detach: ${idle}`);
    assert(await page.eval("document.getElementById('hud-target').hidden"), "the hit target was not retired");
    assert(await page.eval("document.elementFromPoint(100, 300).id") === "scene", "the region is not the scene's");
    // The program never drew, so the page's scene is its sky and stars (no orbit yet).
    const img = await page.screenshot(join(shots, "ex-orbital-hud-hud-early.png"));
    let sky = 0;
    for (let x = 0; x < 360; x++) if (near(pixel(img, x, 300), [0x10, 0x1a, 0x3a], 3)) sky++;
    assert(sky > 300, `the page does not draw its scene over the former panel region (${sky}/360 sky pixels)`);
    return "detached while starting: 0 listeners, 0 panel GL objects, 0 rAF, hit target retired, the page draws";
  }));

  // A page that does not compose cui-hud.bindings.mjs: cui.web.hud_target() is nil, the
  // program fails with its diagnostic, and the page takes its region back. Served from
  // memory next to the deployed page (same relative base) without writing to disk (P3C-5).
  await run("EX:orbital-hud:hud:no-target", async () => {
    const page_path = await deployed("orbital-hud", "hud.html");
    const source = await readFile(joinPath(ROOT, page_path), "utf8");
    const variant = source
      .replace('import * as hudBindings from "./cui/cui-hud.bindings.mjs";\n', "")
      .replace(/^ {2}hudBindings\.createGenerated\(.*\n/m, "");
    assert(variant !== source && !variant.includes("hudBindings"), "hud.html no longer composes cui-hud the way this case removes it");
    const variant_path = page_path.replace(/hud\.html$/, `hud.no-target.${process.pid}.${Date.now()}.html`);
    return await h.withVirtual(variant_path, variant, async () => {
      const page = await h.open(variant_path, {}, { width: 960, height: 600 }, { init: COUNT_RAF + TRACK_HUD_GL });
      try {
        await page.waitFor("window.orbitalHud && window.orbitalHud.state === 'failed'", 20000);
        const errors = page.console.filter(m => m.level === "error");
        assert(errors.length === 1 && errors[0].text.includes("compose cui-hud.bindings.mjs"),
          `not the program's diagnostic: ${errors.map(m => m.text.split("\n")[0]).join(" | ")}`);
        assert(await page.eval("window.__gl.hud.size") === 0, "panel GL objects without a hit target");
        assert(await page.eval("document.getElementById('hud-target').hidden"), "the hit target was not retired");
        assert(await page.eval("document.elementFromPoint(100, 300).id") === "scene", "the region is not the scene's");
        const idle = await rafOver(page, 1000);
        assert(idle === 0, `animation frames after the failure: ${idle}`);
        const img = await page.screenshot(join(shots, "ex-orbital-hud-hud-no-target.png"));
        let sky = 0;
        for (let x = 0; x < 360; x++) if (near(pixel(img, x, 300), [0x10, 0x1a, 0x3a], 3)) sky++;
        assert(sky > 300, `the page does not draw its scene over the former panel region (${sky}/360 sky pixels)`);
        page.console = page.console.filter(m => m !== errors[0]);
        page.assertClean();
        return `failed with its diagnostic ("${errors[0].text.split("\n")[0].slice(0, 90)}…"); region and scene the page's`;
      } finally {
        await page.close();
      }
    });
  });
}

// The eccentricity slider's knob: the brightest pixels on its track row (y = 150 in the
// HUD's layout, x 32..328), as their mean x.
const E_SLIDER_Y = 150;
function knobX(img) {
  let sum = 0, n = 0;
  for (let y = E_SLIDER_Y - 4; y <= E_SLIDER_Y + 4; y++) {
    for (let x = 28; x < 336; x++) {
      const i = (y * img.width + x) * 4;
      if (img.data[i] > 235 && img.data[i + 1] > 235 && img.data[i + 2] > 235) { sum += x; n++; }
    }
  }
  return n ? Math.round(sum / n) : -1;
}

// examples/web/orbital-hud/hud.html at 960x600: the Earth's center (the scene's middle right of the 340-point panel).
const EARTH = { x: 650, y: 300 };
// The same page once the panel is gone: the scene's Earth at the canvas's center.
const CANVAS_CENTER = { x: 480, y: 300 };
// examples/hello-cui at 480x360 points: the "Click me" button's center.
const HELLO_BUTTON = { x: 80, y: 172 };
// examples/orbital-hud at 960x600 points: the Play/Pause button's center (view_test's `s.play`).
const ORBIT_PLAY = { x: 70, y: 88 };
// examples/caffeine-instrument at 900x700 points: the chart at 16:00 (the plot spans
// x 38..828 for 06:00..06:00), and the verdict display's band.
const CHART_16H = { x: 367, y: 330 };
const VERDICT = { y0: 640, y1: 680 };
// CUI's blue accent on the dark theme (the selected cup's dots).
const CAFFEINE_ACCENT = [107, 163, 255];
