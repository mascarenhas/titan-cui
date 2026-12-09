// titan-cui example pages as deployed (`make browser-examples`; Phase 3 design §9.1,
// binding addendum §8), run by tests/browser/run.mjs. Each case loads a page from
// --web-root, checks that it renders with no console error or page exception, saves a
// screenshot and drives one scripted interaction. The pages are the shipped ones:
// instrumentation (animation-frame counting) is injected before the page's scripts,
// never written into them. Coordinates come from the examples' own layout, which is
// the same in the browser as in the native offscreen tests at the same size.

// Counts requestAnimationFrame calls (titan:raf schedules every animation frame with it).
const COUNT_RAF = `(() => {
  const real = window.requestAnimationFrame.bind(window);
  window.__raf = 0;
  window.requestAnimationFrame = cb => { window.__raf++; return real(cb); };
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
  await run("EX:orbital-hud:hud", () => withPage("orbital-hud", "hud.html", { width: 960, height: 600 }, { init: COUNT_RAF + TRACK_HUD_GL }, async page => {
    await page.waitFor("window.orbitalHud && window.orbitalHud.state === 'running'", 20000);
    await sleep(1500);
    const playing = await rafOver(page, 1000);
    assert(playing >= 10 && playing <= 240, `playing: ${playing} animation frames in 1 s`);
    const shot = await page.screenshot(join(shots, "ex-orbital-hud-hud.png"));
    const SKY = [0x10, 0x1a, 0x3a], BLUE = [38, 99, 235], GREEN = [33, 196, 94];
    let sky = 0;
    for (let x = 700; x < 940; x++) if (near(pixel(shot, x, 590), SKY, 3)) sky++;
    assert(sky > 200, `the page's scene is not under the panel's frame (${sky}/240 sky pixels)`);
    assert(!near(pixel(shot, 100, 300), SKY, 8), "no panel over the scene at (100,300)");
    const objects = await page.eval("window.__gl.hud.size");
    assert(objects > 0, "the panel made no GL objects");
    const listening = await page.listeners("#hud-target");
    assert(listening && listening.includes("pointerdown") && listening.includes("wheel"), `hit target listeners ${listening}`);
    // Inside the hit target: the panel's Play/Pause (the window's layout: a 16-point column).
    await page.click(ORBIT_PLAY.x, ORBIT_PLAY.y);
    await sleep(700);
    const paused = await rafOver(page, 1000);
    assert(paused === 0, `paused: ${paused} animation frames in 1 s`);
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
    // Detach: close() → main returns → release both callables → dispose.
    const hostObjects = await page.eval("window.__gl.host()");
    await page.eval("window.orbitalHud.detach()");
    assert(await page.eval("window.orbitalHud.state") === "detached", "not detached");
    assert(await page.eval("window.__gl.hud.size") === 0, "panel GL objects left after close");
    assert(await page.eval("window.__gl.host()") === hostObjects, "the panel deleted page GL objects");
    const left = await page.listeners("#hud-target");
    assert(left && left.length === 0, `hit target listeners after detach: ${left}`);
    const idle = await rafOver(page, 1000);
    assert(idle === 0, `animation frames after detach: ${idle}`);
    assert(await page.eval("!document.getElementById('scene').getContext('webgl2').isContextLost()"), "the page's context was lost");
    const alone = await page.screenshot(join(shots, "ex-orbital-hud-hud-detached.png"));
    assert(near(pixel(alone, EARTH.x, EARTH.y), GREEN, 12), "the page no longer draws its scene");
    assert(near(pixel(alone, 100, 300), SKY, 3) || near(pixel(alone, 100, 300), [229, 235, 255], 30), "the panel is still drawn after detach");
    return `playing ${playing} rAF/s, ${objects} panel GL objects, paused 0 rAF; host click repainted in ${repaint} frame(s); detached: 0 listeners, 0 panel objects, ${hostObjects} page objects kept, 0 rAF`;
  }));
}

// examples/web/orbital-hud/hud.html at 960x600: the Earth's center (the scene's middle right of the 340-point panel).
const EARTH = { x: 650, y: 300 };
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
