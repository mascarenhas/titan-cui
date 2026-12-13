// titan-cui browser gates for the WebGL2 presenter's resource ownership and
// the shared-context contract (test-only; tests/browser/run.mjs runs them).
//
//   GL-3:stream       each App frame uploads vertices and indices without
//                     polling getError; a thrown upload still raises app.present
//   GL-3:refusals     BW-3 failure oracle: a createTexture the host refuses and
//                     a texture GL itself refuses (beyond the real
//                     MAX_TEXTURE_SIZE) both raise texture.create, leave the
//                     host's live texture count unchanged, and the App runs on;
//                     a valid image then adds one texture and its close removes it
//   GL-7:epochs       create during a context loss, then restore: the image made
//                     before the loss and the one made during it report is_lost,
//                     update and close as no-ops, are never drawn, and got no GL
//                     object; one made after the restore draws
//   GL-7:restore-fails a restore whose rebuild the host refuses midway deletes
//                     every object it made (host count unchanged) and the App
//                     reports app.present once, then app.closed
//   GL-2:no-webgl2    a browser without WebGL2 (no constructor, no context)
//                     mounts the Canvas 2D presenter from the base grants alone
//   GL-5b:host-state  a HUD over a host context with a mipmapping sampler on
//                     unit 0 and zero sample coverage draws its text, leaves the
//                     documented exit state (no sampler, coverage off), keeps the
//                     host's pending GL error, restores the texture exit state
//                     after a failed update, and deletes exactly its own objects
//
// The host side is instrumented by tests/browser/gl_host.mjs (page preload).

import { readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const HERE = dirname(fileURLToPath(import.meta.url));

export async function glCases({ run, image, mod, shots, sleep, assert, out, rectOf, colorCount, pixel, url }) {
  const BASE = mod("cui"), WEBGL = mod("cui-webgl"), PAGE = mod("cui-page");
  const PRELOAD = url(join(HERE, "gl_host.mjs"));
  const live = page => page.eval("JSON.parse(JSON.stringify(window.__gl.live))");
  const err = page => page.eval("window.__cui.err.join('')");
  const clickNext = async (page, rect) => { await page.click(rect.cx, rect.cy); };
  const countColor = (img, test) => {
    let n = 0;
    for (let i = 0; i < img.data.length; i += 4) if (test(img.data[i], img.data[i + 1], img.data[i + 2])) n++;
    return n;
  };
  const isRed = (r, g, b) => r > 220 && g < 40 && b < 40;
  const isGreen = (r, g, b) => g > 220 && r < 40 && b < 40;
  const isBlue = (r, g, b) => b > 220 && r < 40 && g < 40;

  await run("GL-3:stream", async open => {
    const page = await open({ image: image("bw-gl_probe"), modules: [BASE, WEBGL, PAGE], mount: "page", container: "viewport",
                              preload: PRELOAD, gl: { stream: true }, args: ["stream"] }, { width: 480, height: 360 });
    assert((await page.waitOutput(/backend=(\w+)/))[1] === "webgl2", "not the WebGL2 presenter");
    const failure = (await page.waitOutput(/frame-error=([\w.]+)/))[1];
    const frames = await page.eval("window.__gl.frames");
    assert(frames.length === 4 && failure === "app.present", `bufferData failure on frame ${frames.length}: ${failure}`);
    for (const [i, f] of frames.entries()) {
      assert(f.vertices.length === 1 && f.vertices[0] > 0 && f.indices.length === 1 && f.indices[0] > 0 &&
             f.polls === 0 && (i === 3 ? f.draws === 0 : f.draws > 0), `frame ${i + 1}: ${JSON.stringify(f)}`);
    }
    assert(frames[2].vertices[0] !== frames[1].vertices[0], "the geometry size did not change");
    return "3 draws with changing geometry: 2 bufferData, 0 getError per frame; thrown index upload raised app.present";
  });

  await run("GL-3:refusals", async open => {
    // The presenter believes the limit is 16384; GL keeps its real one.
    const page = await open({ image: image("bw-gl_probe"), modules: [BASE, WEBGL, PAGE], mount: "page", container: "viewport",
                              preload: PRELOAD, gl: { track: true, maxTexture: 16384 }, args: ["steps", "16384"] },
                            { width: 480, height: 360 });
    assert((await page.waitOutput(/backend=(\w+)/))[1] === "webgl2", "not the WebGL2 presenter");
    const next = rectOf(await page.waitOutput(/next=([\d,]+)/));
    await sleep(300);
    const before = await live(page);
    const createdBefore = await page.eval("window.__gl.created.texture");
    await page.eval("window.__gl.refuse = 1");
    await clickNext(page, next);
    const refused = (await page.waitOutput(/refused=([\w.]+)/))[1];
    assert(refused === "texture.create", `host-refused createTexture raised ${refused}`);
    const afterRefusal = await live(page);
    assert(afterRefusal.texture === before.texture, `textures ${before.texture} → ${afterRefusal.texture} after a refused create`);
    assert(await page.eval("window.__gl.created.texture") === createdBefore, "a refused create still made a texture");
    const real = await page.eval("window.__gl.realMaxTexture");
    await clickNext(page, next);
    const oversize = (await page.waitOutput(/oversize=([\w.]+)/))[1];
    const afterOversize = await live(page);
    let glRefusal;
    if (real < 16384) {
      assert(oversize === "texture.create", `16384x1 texture past MAX_TEXTURE_SIZE ${real} raised ${oversize}`);
      assert(afterOversize.texture === before.texture, `textures ${before.texture} → ${afterOversize.texture} after GL refused one`);
      assert(await page.eval("window.__gl.created.texture") === createdBefore + 1, "GL refusal path made no texture to roll back");
      glRefusal = `GL refused 16384x1 (real MAX_TEXTURE_SIZE ${real}), rolled back`;
    } else {
      glRefusal = `real MAX_TEXTURE_SIZE ${real}: no size CUI accepts is refused by GL (oversize=${oversize})`;
    }
    await clickNext(page, next);
    assert((await page.waitOutput(/valid=([\w.]+)/))[1] === "ok", "a valid image after the refusals failed");
    await sleep(300);
    const withImage = await live(page);
    assert(withImage.texture === before.texture + 1, `textures ${before.texture} → ${withImage.texture} with one image`);
    await clickNext(page, next);
    await page.waitOutput(/closed=ok/);
    await sleep(200);
    await page.mouse("mouseMoved", next.cx + 60, next.cy + 60, "none", 0, 0); // a frame destroys the closed image
    await sleep(500);
    const end = await live(page);
    assert(end.texture === before.texture, `textures ${before.texture} → ${end.texture} after the image closed`);
    assert(!/callback\.refused|uncaught/.test(await err(page)), `errors: ${await err(page)}`);
    return `host refusal raised texture.create (textures ${before.texture} → ${afterRefusal.texture}); ${glRefusal}; `
      + `valid image +1, close −1`;
  });

  await run("GL-7:epochs", async open => {
    const page = await open({ image: image("bw-gl_probe"), modules: [BASE, WEBGL, PAGE], mount: "page", container: "viewport",
                              preload: PRELOAD, gl: { track: true }, args: ["epochs"] }, { width: 480, height: 360 });
    assert((await page.waitOutput(/a=(\w+)/))[1] === "ok", "image A failed");
    const next = rectOf(await page.waitOutput(/next=([\d,]+)/));
    await sleep(400);
    const shotBefore = await page.screenshot(join(shots, "gl-epochs-before.png"));
    const greenBefore = countColor(shotBefore, isGreen);
    assert(greenBefore > 1500, `image A not drawn before the loss (${greenBefore} green pixels)`);
    await page.eval("window.__lose = document.querySelector('#container canvas').getContext('webgl2').getExtension('WEBGL_lose_context'); window.__lose.loseContext(); true");
    await sleep(400);
    const createdLost = await page.eval("window.__gl.created.texture");
    await clickNext(page, next);
    const b = await page.waitOutput(/b=(\w+) b-lost-during=(\w+)/);
    assert(b[1] === "ok" && b[2] === "true", `image B during the loss: ${b[0]}`);
    assert(await page.eval("window.__gl.created.texture") === createdLost, "a texture was created while the context was lost");
    await page.eval("window.__lose.restoreContext(); true");
    await sleep(800);
    await clickNext(page, next);
    const c = await page.waitOutput(/c=(\w+) a-lost=(\w+) b-lost=(\w+) c-lost=(\w+)/);
    assert(c[1] === "ok" && c[2] === "true" && c[3] === "true" && c[4] === "false", `after the restore: ${c[0]}`);
    assert((await page.waitOutput(/b-update=([\w.]+)/))[1] === "ok", "updating a stale image raised");
    await clickNext(page, next);
    assert((await page.waitOutput(/b-close=([\w.]+)/))[1] === "ok", "closing a stale image raised");
    await sleep(400);
    const shot = await page.screenshot(join(shots, "gl-epochs-restored.png"));
    const red = countColor(shot, isRed), green = countColor(shot, isGreen), blue = countColor(shot, isBlue);
    assert(red > 1500, `image C (made after the restore) not drawn: ${red} red pixels`);
    assert(green === 0 && blue === 0, `stale images drawn after the restore: ${green} green, ${blue} blue pixels`);
    // A stale image drawn with no texture would show as a dark square in the image row.
    const rowTop = next.y + next.h + 12;
    let dark = 0;
    for (let y = rowTop; y < rowTop + 48; y++) for (let x = 0; x < 480; x++) {
      const [pr, pg, pb] = pixel(shot, x, y);
      if (pr < 60 && pg < 60 && pb < 60) dark++;
    }
    assert(dark === 0, `stale images drawn untextured: ${dark} dark pixels in the image row`);
    assert(colorCount(shot) > 20, "nothing drawn after the restore");
    assert(!/callback\.refused|uncaught/.test(await err(page)), `errors: ${await err(page)}`);
    return `B made while lost got no texture and is_lost; after the restore A and B lost (update/close no-ops, `
      + `not drawn: 0 green/blue/dark px), C drawn (${red} red px)`;
  });

  await run("GL-7:restore-fails", async open => {
    const page = await open({ image: image("bw-gl_probe"), modules: [BASE, WEBGL, PAGE], mount: "page", container: "viewport",
                              preload: PRELOAD, gl: { track: true }, args: ["restorefail"] }, { width: 480, height: 360 });
    await page.waitOutput(/a=ok/);
    await sleep(400);
    await page.eval("window.__lose = document.querySelector('#container canvas').getContext('webgl2').getExtension('WEBGL_lose_context'); window.__lose.loseContext(); true");
    await sleep(400);
    const before = await live(page);
    // The rebuild makes two shaders, the program, the vertex array and one buffer before the refusal.
    await page.eval("window.__gl.refuseKind = { kind: 'buffer', skip: 1 }; window.__lose.restoreContext(); true");
    const failure = (await page.waitOutput(/frame-error=([\w.]+)/))[1];
    assert(failure === "app.present", `failed restore raised ${failure}`);
    const after = (await page.waitOutput(/after=([\w.]+)/))[1];
    assert(after === "app.closed" || after === "false", `the App after a failed restore: ${after}`);
    assert(await page.eval("window.__gl.refuseKind === null"), "the rebuild never reached the refused buffer");
    const end = await live(page);
    for (const kind of ["shader", "program", "vao", "buffer", "texture"]) {
      assert(end[kind] === before[kind], `${kind}s ${before[kind]} → ${end[kind]} after the failed rebuild`);
    }
    return `refused 2nd buffer: app.present then ${after}; shaders, program, vertex array and buffer deleted `
      + `(host counts unchanged: ${JSON.stringify(end)})`;
  });

  await run("GL-2:no-webgl2", async open => {
    const page = await open({ image: image("bw-gl_probe"), modules: [BASE, PAGE], mount: "page", container: "viewport",
                              preload: PRELOAD, gl: { noWebGL2: true }, args: ["plain"] }, { width: 480, height: 360 });
    const backend = (await page.waitOutput(/backend=(\w+)/))[1];
    assert(await page.eval("typeof WebGL2RenderingContext === 'undefined'"), "WebGL2RenderingContext still defined");
    assert(backend === "canvas2d", `backend ${backend} without WebGL2`);
    await page.waitOutput(/frames=2/);
    await sleep(300);
    const img = await page.screenshot(join(shots, "gl-no-webgl2.png"));
    assert(colorCount(img) > 20, "the Canvas 2D presenter drew nothing");
    return "no WebGL2 constructor or context: base + page grants mount Canvas 2D and draw";
  });

  await run("GL-5b:host-state", async open => {
    const page = await open({ image: image("bw-gl_hud"), modules: [BASE, WEBGL], mount: "hud", container: "sized",
                              preload: PRELOAD, gl: { track: true, hostState: true, failSub: true } },
                            { width: 640, height: 480 });
    await page.waitOutput(/hud=rendered objects=(\d+)/);
    await sleep(200);
    const host = await page.eval(`(() => { const gl = window.__hudgl; return {
      samples: gl.getParameter(gl.SAMPLES), sampler: gl.getParameter(gl.SAMPLER_BINDING) === null,
      coverage: gl.isEnabled(gl.SAMPLE_COVERAGE), alphaCoverage: gl.isEnabled(gl.SAMPLE_ALPHA_TO_COVERAGE),
      program: gl.getParameter(gl.CURRENT_PROGRAM) === null, vao: gl.getParameter(gl.VERTEX_ARRAY_BINDING) === null,
      texture: gl.getParameter(gl.TEXTURE_BINDING_2D) === null, blend: gl.isEnabled(gl.BLEND),
      scissor: gl.isEnabled(gl.SCISSOR_TEST), unit: gl.getParameter(gl.ACTIVE_TEXTURE) === gl.TEXTURE0,
      error: gl.getError() }; })()`);
    assert(host.sampler && !host.coverage && !host.alphaCoverage, `exit state ${JSON.stringify(host)}`);
    assert(host.program && host.vao && host.texture && !host.blend && !host.scissor && host.unit && host.error === 0,
           `exit state ${JSON.stringify(host)}`);
    const img = await page.screenshot(join(shots, "gl-hud-host-state.png"), { x: 0, y: 0, width: 320, height: 200 });
    const [r, g, b] = pixel(img, 310, 190);
    assert(r > 240 && g < 20 && b < 20, `host scene not kept at (310,190): ${r},${g},${b}`);
    let label = 0, button = 0;
    for (let y = 0; y < 80; y++) for (let x = 0; x < 200; x++) {
      const [pr, pg, pb] = pixel(img, x, y);
      if (pr > 200 && pg > 200 && pb > 200) label++;
      if (pr < 80 && pg < 80 && pb < 80) button++;
    }
    assert(button > 500, `HUD button masked by the host's sample coverage (${button} dark pixels)`);
    assert(label > 30, `HUD text unreadable through the host's sampler (${label} light pixels)`);
    // A host error flag stays the host's: texture creation on the shared context does not read it.
    await page.eval("window.__hudgl.enable(0xFFFF); true");
    await page.waitOutput(/img=ok/);
    const kept = await page.eval("window.__hudgl.getError()");
    assert(kept === 0x0500, `host's pending INVALID_ENUM consumed (getError ${kept})`);
    await page.eval("window.__gl.failSub = true");
    const update = (await page.waitOutput(/update=([\w.]+)/))[1];
    await page.eval("window.__gl.failSub = false");
    assert(update === "texture.update", `failed texSubImage2D raised ${update}`);
    const after = await page.eval(`(() => { const gl = window.__hudgl; return {
      texture: gl.getParameter(gl.TEXTURE_BINDING_2D) === null, rowLength: gl.getParameter(gl.UNPACK_ROW_LENGTH),
      alignment: gl.getParameter(gl.UNPACK_ALIGNMENT), unit: gl.getParameter(gl.ACTIVE_TEXTURE) === gl.TEXTURE0,
      unpackBuffer: gl.getParameter(gl.PIXEL_UNPACK_BUFFER_BINDING) === null }; })()`);
    assert(after.texture && after.rowLength === 0 && after.alignment === 1 && after.unit && after.unpackBuffer,
           `texture exit state after a failed update ${JSON.stringify(after)}`);
    await page.waitOutput(/hud=closed objects=0/);
    const end = await live(page);
    assert(end.texture === 1 && end.buffer === 0 && end.program === 0 && end.vao === 0 && end.shader === 0,
           `objects left after close (the host's own texture is 1): ${JSON.stringify(end)}`);
    assert(await page.eval("window.__hudgl.isTexture(window.__hostTexture)"), "host texture deleted by the Hud");
    return `host sampler + zero coverage (${host.samples} samples): text ${label} px, exit state no sampler/coverage off; `
      + `host error kept; failed update leaves texture unbound, row length 0; close leaves only the host texture`;
  });

  // Wait for `re` in the app's output, moving the mouse meanwhile (a still App frames only on
  // input); returns the last match.
  const settle = async (page, re, what) => {
    const all = new RegExp(re.source, "g");
    for (let i = 0; i < 60; i++) {
      const found = [...(await out(page)).matchAll(all)];
      if (found.length) return found[found.length - 1];
      await page.mouse("mouseMoved", 400 + (i % 2) * 10, 320, "none", 0, 0);
      await sleep(150);
    }
    throw new Error(`no ${what} in the output: ${await out(page)}`);
  };
  // The canvas shows the target flipped at (10,10) and as stored at (110,10), 64 x 64 each:
  // shown the right way up it is red on top and blue below.
  const halves = async (page, view, file) => {
    const img = await page.screenshot(join(shots, file));
    const at = (x, y) => pixel(img, view.x + x, view.y + y);
    const checks = [[42, 20, isRed, "flipped top red"], [42, 64, isBlue, "flipped bottom blue"],
                    [142, 20, isBlue, "stored top blue"], [142, 64, isRed, "stored bottom red"]];
    for (const [x, y, test, what] of checks) {
      const [r, g, b] = at(x, y);
      assert(test(r, g, b), `${what}: ${r},${g},${b} at (${view.x + x},${view.y + y})`);
    }
  };
  const RENDERER = image("bw-gl-share-renderer.bindings");

  await run("GL-8:share", async open => {
    const page = await open({ image: image("bw-gl_share"), modules: [BASE, WEBGL, PAGE, RENDERER], mount: "page",
                              container: "viewport" }, { width: 480, height: 360 });
    const first = await page.waitOutput(/backend=(\w+) epoch=(\d+) owns=(\w+)/);
    assert(first[1] === "webgl2" && Number(first[2]) > 0 && first[3] === "true", `sharing: ${first[0]}`);
    const tickets = (await page.waitOutput(/tickets=([\w-]+)/))[1];
    assert(tickets === "ok", `ticket rules failed at ${tickets}`);
    const painted = await settle(page, /painted=(\d+) previous=(\d+)/, "first paint");
    const e1 = Number(painted[1]);
    assert(e1 === Number(first[2]) && painted[2] === "0", `first target: ${painted[0]}`);
    const view = rectOf(await settle(page, /view=([\d,]+)/, "view"));
    await sleep(300);
    await halves(page, view, "gl-share-first.png");
    await page.eval("window.__lose = document.querySelector('#container canvas').getContext('webgl2').getExtension('WEBGL_lose_context'); window.__lose.loseContext(); true");
    const lost = await settle(page, /lost epoch=0 target=(\w+) texture=([\w.]+) create=([\w.]+) acquire=([\w.]+)/, "loss report");
    assert(lost[1] === "true" && lost[2] === "image.lost" && lost[3] === "gl.unavailable" && lost[4] === "gl.unavailable",
           `while lost: ${lost[0]}`);
    await page.eval("window.__lose.restoreContext(); true");
    const again = await settle(page, new RegExp(`painted=(\\d+) previous=${e1}\\b`), "paint after the restore");
    const e2 = Number(again[1]);
    assert(e2 > 0 && e2 !== e1, `after the restore: ${again[0]} (first epoch ${e1})`);
    assert(/stale texture=image\.lost/.test(await out(page)), "the old target's texture was not reported lost");
    await sleep(300);
    await halves(page, view, "gl-share-restored.png");
    assert(!/callback\.refused|uncaught/.test(await err(page)), `errors: ${await err(page)}`);
    return `epoch ${e1}: tickets ok, lent target drawn by the page's renderer, shown flipped; lost: image.lost, `
      + `gl.unavailable; restored: new epoch ${e2}, new target drawn`;
  });

  await run("GL-8:no-renderer-grant", async open => {
    // CUI's own grants hold none of a renderer's framebuffer calls (zero new WebGL grants).
    const grants = readFileSync(join(HERE, "../../gen/browser/cui-webgl.bindings.mjs"), "utf8");
    for (const call of ["createFramebuffer", "framebufferTexture2D", "deleteFramebuffer"]) {
      assert(!grants.includes(`"${call}"`), `cui-webgl.bindings.mjs grants ${call}`);
    }
    const page = await open({ image: image("bw-gl_share"), modules: [BASE, WEBGL, PAGE], mount: "page",
                              container: "viewport", args: ["nogrant"] }, { width: 480, height: 360 });
    const tickets = (await page.waitOutput(/tickets=([\w-]+)/))[1];
    assert(tickets === "ok", `ticket rules failed at ${tickets}`);
    const renderer = (await settle(page, /renderer=([\w.]+)/, "renderer result"))[1];
    assert(renderer === "browser", `a renderer without its own grants: ${renderer}`);
    await settle(page, /view=([\d,]+)/, "view");
    assert(!/callback\.refused|uncaught/.test(await err(page)), `errors: ${await err(page)}`);
    return "createFramebuffer denied with CUI's grants alone (none in cui-webgl.bindings.mjs); the App runs on";
  });
}
