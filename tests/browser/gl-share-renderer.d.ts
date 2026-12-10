// Test-only grants for tests/browser/apps/gl_share.titan: the WebGL2 calls a renderer sharing
// the App's context makes beyond CUI's own grants (src/web/cui-webgl.d.ts), which must have
// none of them. tests/browser/build.sh generates bw-gl-share-renderer.bindings.mjs from it.

declare interface WebGLTexture {}
declare interface WebGLFramebuffer {}

declare interface WebGL2RenderingContext {
  createFramebuffer(): WebGLFramebuffer | null;
  deleteFramebuffer(framebuffer: WebGLFramebuffer | null): void;
  framebufferTexture2D(target: number, attachment: number, textarget: number, texture: WebGLTexture | null,
                       level: number): void;
}
