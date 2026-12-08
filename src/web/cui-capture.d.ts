// titan-cui browser presenter: framebuffer readback (module `cui.capture`).
//
// `App:screenshot()` under WebGL2 reads the canvas back. Readback is a
// separate host opt-in: without this module the presenter's `readPixels`
// call is denied and `screenshot` raises `app.screenshot`. The Canvas 2D
// presenter needs no grant (it already holds the pixels).

declare interface WebGL2RenderingContext {
  readPixels(x: number, y: number, width: number, height: number, format: number, type: number,
             dstData: Uint8Array | null): void;
}
