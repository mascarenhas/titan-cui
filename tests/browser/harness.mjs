// titan-cui browser test harness (test-only; never shipped).
//
// Serves a directory over HTTP, drives headless Chromium through the Chrome
// DevTools Protocol, and gives tests what titan-browser-run does not:
// screenshots, trusted input (mouse, keys, text, IME), DOM listener counts,
// and context loss. Console messages and page errors are collected; every
// test asserts there are none.
//
//   const h = await Harness.start({ root, chrome });
//   const page = await h.open("tests/browser/page.html", config);
//   ...
//   await h.close();
//
// Node 26+ (global WebSocket, fetch).

import { createServer } from "node:http";
import { spawn } from "node:child_process";
import { mkdtemp, readFile, rm, stat, writeFile, mkdir } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join, resolve, extname, dirname, sep } from "node:path";
import { inflateSync } from "node:zlib";

const MIME = {
  ".html": "text/html; charset=utf-8",
  ".mjs": "text/javascript; charset=utf-8",
  ".js": "text/javascript; charset=utf-8",
  ".json": "application/json",
  ".wasm": "application/wasm",
  ".map": "application/json",
  ".trace": "application/octet-stream",
  ".png": "image/png",
  ".css": "text/css",
  ".txt": "text/plain; charset=utf-8",
};

const sleep = ms => new Promise(r => setTimeout(r, ms));

/** Static server rooted at `root`, cross-origin isolated (the storage worker needs it). */
function serve(root, virtuals) {
  const server = createServer(async (req, res) => {
    try {
      const url = new URL(req.url, "http://localhost");
      const rel = decodeURIComponent(url.pathname).replace(/^\/+/, "");
      if (virtuals && virtuals.has(rel)) {
        res.writeHead(200, {
          "Content-Type": MIME[extname(rel)] ?? "application/octet-stream",
          "Cache-Control": "no-store",
          "Cross-Origin-Opener-Policy": "same-origin",
          "Cross-Origin-Embedder-Policy": "require-corp",
          "Cross-Origin-Resource-Policy": "same-origin",
        });
        res.end(virtuals.get(rel));
        return;
      }
      const path = resolve(root, "." + decodeURIComponent(url.pathname));
      if (path !== root && !path.startsWith(root + sep)) { res.writeHead(403); res.end(); return; }
      const info = await stat(path);
      if (!info.isFile()) { res.writeHead(404); res.end(); return; }
      const body = await readFile(path);
      res.writeHead(200, {
        "Content-Type": MIME[extname(path)] ?? "application/octet-stream",
        "Cache-Control": "no-store",
        "Cross-Origin-Opener-Policy": "same-origin",
        "Cross-Origin-Embedder-Policy": "require-corp",
        "Cross-Origin-Resource-Policy": "same-origin",
      });
      res.end(body);
    } catch {
      res.writeHead(404);
      res.end();
    }
  });
  return new Promise(ok => server.listen(0, "127.0.0.1", () => ok(server)));
}

class Cdp {
  constructor(ws) {
    this.ws = ws;
    this.next = 1;
    this.pending = new Map();
    this.listeners = [];
    ws.addEventListener("message", ev => {
      const msg = JSON.parse(ev.data);
      if (msg.id !== undefined) {
        const p = this.pending.get(msg.id);
        if (!p) return;
        this.pending.delete(msg.id);
        if (msg.error) p.reject(new Error(`${p.method}: ${msg.error.message}`));
        else p.resolve(msg.result);
      } else {
        for (const l of this.listeners) l(msg);
      }
    });
  }
  send(method, params = {}, sessionId = undefined) {
    const id = this.next++;
    const msg = { id, method, params };
    if (sessionId) msg.sessionId = sessionId;
    return new Promise((resolve, reject) => {
      this.pending.set(id, { resolve, reject, method });
      this.ws.send(JSON.stringify(msg));
    });
  }
  on(fn) { this.listeners.push(fn); }
}

/** A page under test: one CDP session. */
export class Page {
  constructor(h, sessionId, targetId) {
    this.h = h;
    this.sessionId = sessionId;
    this.targetId = targetId;
    this.console = [];
    this.errors = [];
    this.notes = [];
    this.closed = false;
  }
  send(method, params = {}) { return this.h.cdp.send(method, params, this.sessionId); }

  /** Evaluates `expression` in the page; returns its JSON value. */
  async eval(expression) {
    const r = await this.send("Runtime.evaluate", { expression, returnByValue: true, awaitPromise: true });
    if (r.exceptionDetails) {
      throw new Error(`page eval failed: ${r.exceptionDetails.exception?.description ?? r.exceptionDetails.text}`);
    }
    return r.result.value;
  }

  /** Polls `expression` until it is truthy (returns its value). */
  async waitFor(expression, timeout = 20000, what = expression) {
    const end = Date.now() + timeout;
    for (;;) {
      const v = await this.eval(expression);
      if (v) return v;
      if (this.errors.length) throw new Error(`page error while waiting for ${what}: ${this.errors.join("; ")}`);
      if (Date.now() > end) throw new Error(`timed out waiting for ${what}`);
      await sleep(50);
    }
  }

  /** Waits until the program printed a line matching `re`. */
  async waitOutput(re, timeout = 20000) {
    const end = Date.now() + timeout;
    for (;;) {
      const out = await this.eval("window.__cui ? window.__cui.out.join('') : ''");
      const m = out.match(re);
      if (m) return m;
      const st = await this.eval("window.__cui ? window.__cui.status : 'loading'");
      if (st === "failed") throw new Error(`program failed: ${await this.eval("window.__cui.failure")}`);
      if (this.errors.length) throw new Error(`page error while waiting for ${re}: ${this.errors.join("; ")}`);
      if (Date.now() > end) throw new Error(`timed out waiting for output ${re}; output so far:\n${out}`);
      await sleep(50);
    }
  }

  /** PNG screenshot of the CSS-pixel rectangle `clip` (whole viewport when omitted). */
  async screenshot(file, clip) {
    const params = { format: "png", captureBeyondViewport: false };
    if (clip) params.clip = { ...clip, scale: 1 };
    const r = await this.send("Page.captureScreenshot", params);
    const bytes = Buffer.from(r.data, "base64");
    if (file) {
      await mkdir(dirname(file), { recursive: true });
      await writeFile(file, bytes);
    }
    return decodePng(bytes);
  }

  async mouse(type, x, y, button = "left", clickCount = 1, buttons = undefined) {
    const params = { type, x, y, button, clickCount };
    if (buttons !== undefined) params.buttons = buttons;
    await this.send("Input.dispatchMouseEvent", params);
  }

  async click(x, y) {
    await this.mouse("mouseMoved", x, y, "none", 0, 0);
    await this.mouse("mousePressed", x, y, "left", 1, 1);
    await this.mouse("mouseReleased", x, y, "left", 1, 0);
  }

  async wheel(x, y, deltaX, deltaY) {
    await this.send("Input.dispatchMouseEvent", { type: "mouseWheel", x, y, deltaX, deltaY });
  }

  /** A trusted key press (keyDown with text when it produces text, then keyUp). */
  async key(key, code, opts = {}) {
    const { text, modifiers = 0, windowsVirtualKeyCode } = opts;
    const base = { key, code, modifiers };
    if (windowsVirtualKeyCode !== undefined) base.windowsVirtualKeyCode = windowsVirtualKeyCode;
    await this.send("Input.dispatchKeyEvent", { type: text ? "keyDown" : "rawKeyDown", ...base, text, unmodifiedText: text });
    await this.send("Input.dispatchKeyEvent", { type: "keyUp", ...base });
  }

  /** Inserts committed text as an IME or paste would (an `input` event, no key events). */
  async insertText(text) {
    await this.send("Input.insertText", { text });
  }

  /** IME composition update (`text` with the caret at its end). */
  async imeSetComposition(text) {
    await this.send("Input.imeSetComposition", { text, selectionStart: text.length, selectionEnd: text.length });
  }

  /** Event listeners registered on the element `selector` (DOMDebugger). */
  async listeners(selector) {
    return this.listenersOf(`document.querySelector(${JSON.stringify(selector)})`);
  }

  /** Event listeners registered on the object `expression` evaluates to (DOMDebugger). */
  async listenersOf(expression) {
    const r = await this.send("Runtime.evaluate", { expression });
    if (!r.result.objectId) return null;
    const l = await this.send("DOMDebugger.getEventListeners", { objectId: r.result.objectId });
    await this.send("Runtime.releaseObject", { objectId: r.result.objectId });
    return l.listeners.map(x => x.type);
  }

  /** Asserts no console error/warning call, no browser error log entry and no page exception so far. */
  assertClean() {
    const bad = this.console.filter(m => m.level === "error" || m.level === "warning");
    if (bad.length || this.errors.length) {
      throw new Error(`console/page errors:\n${[...bad.map(m => `${m.level}: ${m.text}`), ...this.errors].join("\n")}`);
    }
  }

  /** The program's outcome: `{ status, result, failure }` from window.__cui. */
  async outcome() {
    return this.eval("window.__cui ? { status: window.__cui.status, result: window.__cui.result, failure: window.__cui.failure } : null");
  }

  /** Disposes the instance and waits for that to finish (durable mounts flushed). */
  async dispose(timeout = 20000) {
    await this.eval(`Promise.race([window.__cui.dispose(), new Promise((_, no) => setTimeout(() => no(new Error("dispose timed out")), ${timeout}))])`);
  }

  /** Disposes the instance when the page has one (best effort), then closes the target. */
  async close() {
    if (this.closed) return;
    this.closed = true;
    try { if (await this.eval("Boolean(window.__cui && window.__cui.instance)")) await this.dispose(10000); } catch {}
    try { await this.h.cdp.send("Target.closeTarget", { targetId: this.targetId }); } catch {}
  }
}

export class Harness {
  static async start({ root, chrome, width = 1024, height = 768 }) {
    const h = new Harness();
    h.root = resolve(root);
    h.virtuals = new Map();
    h.server = await serve(h.root, h.virtuals);
    h.origin = `http://127.0.0.1:${h.server.address().port}`;
    h.profile = await mkdtemp(join(tmpdir(), "cui-cdp-"));
    h.proc = spawn(chrome, [
      "--remote-debugging-port=0", `--user-data-dir=${h.profile}`, "--no-first-run", "--no-default-browser-check",
      "--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist",
      "--disable-background-timer-throttling", "--disable-renderer-backgrounding",
      "--disable-backgrounding-occluded-windows", `--window-size=${width},${height}`, "about:blank",
    ], { stdio: ["ignore", "ignore", "pipe"] });
    h.stderr = "";
    h.proc.stderr.on("data", d => { h.stderr += d; });
    const portFile = join(h.profile, "DevToolsActivePort");
    let text;
    for (let i = 0; i < 200; i++) {
      try { text = await readFile(portFile, "utf8"); if (text.includes("\n")) break; } catch {}
      await sleep(50);
    }
    if (!text) throw new Error(`Chromium did not start: ${h.stderr}`);
    const [port, path] = text.trim().split("\n");
    const ws = new WebSocket(`ws://127.0.0.1:${port}${path}`);
    await new Promise((ok, fail) => { ws.onopen = ok; ws.onerror = () => fail(new Error("CDP connect failed")); });
    h.cdp = new Cdp(ws);
    h.pages = new Map();
    h.cdp.on(msg => {
      const page = msg.sessionId && h.pages.get(msg.sessionId);
      if (!page) return;
      if (msg.method === "Runtime.consoleAPICalled") {
        const text = msg.params.args.map(a => a.value ?? a.description ?? "").join(" ");
        const level = msg.params.type === "warning" ? "warning" : msg.params.type === "error" ? "error" : msg.params.type;
        page.console.push({ level, text });
      } else if (msg.method === "Runtime.exceptionThrown") {
        const d = msg.params.exceptionDetails;
        page.errors.push(d.exception?.description ?? d.text);
      } else if (msg.method === "Log.entryAdded") {
        // Browser-side log: errors fail a test (BW-9); warnings such as GPU driver
        // performance notes are recorded only.
        const e = msg.params.entry;
        if (e.level === "error") page.console.push({ level: "error", text: `[${e.source}] ${e.text}` });
        else if (e.level === "warning") page.notes.push(`[${e.source}] ${e.text}`);
      } else if (msg.method === "Inspector.targetCrashed") {
        page.errors.push("renderer crashed");
      }
    });
    return h;
  }

  /**
   * Opens `path` (under root) with `config` in the URL hash; viewport `width`x`height` at `dpr`.
   * `query` is appended as the URL's search string; `init` is script source evaluated in the
   * page before any of its own scripts (instrumentation for deployed pages).
   */
  async open(path, config = {}, { width = 800, height = 600, dpr = 1 } = {}, { query = "", init } = {}) {
    const { targetId } = await this.cdp.send("Target.createTarget", { url: "about:blank" });
    const { sessionId } = await this.cdp.send("Target.attachToTarget", { targetId, flatten: true });
    const page = new Page(this, sessionId, targetId);
    this.pages.set(sessionId, page);
    await page.send("Runtime.enable");
    await page.send("Log.enable");
    await page.send("Page.enable");
    if (init) await page.send("Page.addScriptToEvaluateOnNewDocument", { source: init });
    await page.send("Emulation.setDeviceMetricsOverride", { width, height, deviceScaleFactor: dpr, mobile: false });
    const search = query ? `?${query}` : "";
    await page.send("Page.navigate", { url: `${this.origin}/${path}${search}#${encodeURIComponent(JSON.stringify(config))}` });
    return page;
  }

  /** Serves `body` at `relPath` from memory for the duration of `fn` without touching the disk. */
  async withVirtual(relPath, body, fn) {
    const key = relPath.replace(/^\/+/, "");
    if (this.virtuals.has(key)) throw new Error(`virtual route already registered: ${key}`);
    this.virtuals.set(key, body);
    try { return await fn(); } finally { this.virtuals.delete(key); }
  }

  async close() {
    try { await this.cdp.send("Browser.close"); } catch {}
    await new Promise(r => { if (this.proc.exitCode !== null) r(); else { this.proc.once("exit", r); setTimeout(r, 3000); } });
    try { this.proc.kill("SIGKILL"); } catch {}
    this.server.close();
    await rm(this.profile, { recursive: true, force: true });
  }
}

// Minimal PNG decoder: 8-bit RGB/RGBA, non-interlaced (what Chromium writes).
export function decodePng(buf) {
  let off = 8;
  let width = 0, height = 0, colorType = 0;
  const idat = [];
  while (off < buf.length) {
    const len = buf.readUInt32BE(off);
    const type = buf.toString("latin1", off + 4, off + 8);
    const data = buf.subarray(off + 8, off + 8 + len);
    if (type === "IHDR") {
      width = data.readUInt32BE(0);
      height = data.readUInt32BE(4);
      if (data[8] !== 8 || data[12] !== 0) throw new Error("unsupported PNG");
      colorType = data[9];
    } else if (type === "IDAT") idat.push(data);
    else if (type === "IEND") break;
    off += 12 + len;
  }
  const bpp = colorType === 6 ? 4 : colorType === 2 ? 3 : 0;
  if (!bpp) throw new Error(`unsupported PNG color type ${colorType}`);
  const raw = inflateSync(Buffer.concat(idat));
  const stride = width * bpp;
  const out = Buffer.alloc(width * height * 4);
  let prev = Buffer.alloc(stride);
  for (let y = 0; y < height; y++) {
    const ft = raw[y * (stride + 1)];
    const line = Buffer.from(raw.subarray(y * (stride + 1) + 1, (y + 1) * (stride + 1)));
    for (let x = 0; x < stride; x++) {
      const a = x >= bpp ? line[x - bpp] : 0, b = prev[x], c = x >= bpp ? prev[x - bpp] : 0;
      let v = line[x];
      if (ft === 1) v += a;
      else if (ft === 2) v += b;
      else if (ft === 3) v += (a + b) >> 1;
      else if (ft === 4) { const p = a + b - c, pa = Math.abs(p - a), pb = Math.abs(p - b), pc = Math.abs(p - c); v += pa <= pb && pa <= pc ? a : pb <= pc ? b : c; }
      line[x] = v & 255;
    }
    for (let x = 0; x < width; x++) {
      out[(y * width + x) * 4] = line[x * bpp];
      out[(y * width + x) * 4 + 1] = line[x * bpp + 1];
      out[(y * width + x) * 4 + 2] = line[x * bpp + 2];
      out[(y * width + x) * 4 + 3] = bpp === 4 ? line[x * bpp + 3] : 255;
    }
    prev = line;
  }
  return { width, height, data: out };
}

/** Pixel (r, g, b, a) of a decoded image. */
export function pixel(img, x, y) {
  const i = (y * img.width + x) * 4;
  return [img.data[i], img.data[i + 1], img.data[i + 2], img.data[i + 3]];
}

/** Number of distinct colours in a decoded image (structure check: not a blank canvas). */
export function colorCount(img) {
  const seen = new Set();
  for (let i = 0; i < img.data.length; i += 4) {
    seen.add((img.data[i] << 16) | (img.data[i + 1] << 8) | img.data[i + 2]);
    if (seen.size > 4096) break;
  }
  return seen.size;
}
