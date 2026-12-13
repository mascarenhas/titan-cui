// titan-cui browser presenter: the WebGL2 grants (module `cui.webgl`).
//
// Generated into gen/browser/cui-webgl.bindings.mjs by tools/gen_bindings_js.lua.
// Compose it together with the base cui.bindings.mjs wherever the browser has
// WebGL2 (`globalThis.WebGL2RenderingContext`): its manifest anchors
// WebGL2RenderingContext.prototype, so createGenerated throws where that
// global is absent. There the canvas has no "webgl2" context and the App uses
// the Canvas 2D presenter with the base grants alone. Where WebGL2 exists but
// this module is not composed, the App cannot fall back (a canvas that handed
// out a "webgl2" context never gives out a "2d" one): `app.create` raises
// unless the page selects the software renderer (CUI_RENDERER=software).
// cui.web.attach_hud needs this module too.

declare interface WebGLTexture {}
declare interface WebGLBuffer {}
declare interface WebGLProgram {}
declare interface WebGLShader {}
declare interface WebGLVertexArrayObject {}
declare interface WebGLUniformLocation {}
declare interface WebGLFramebuffer {}
declare interface WebGLSampler {}

/**
 * WebGL2 presenter: the calls of CUI's OpenGL ES 3 renderer (cui_render_gl.c),
 * plus getError (App texture creation and updates, not frame geometry),
 * getParameter (texture size limit), and bindSampler (unit 0 samples with
 * the texture's own parameters). Build and restore check shader/link status.
 */
declare interface WebGL2RenderingContext {
  isContextLost(): boolean;
  getError(): number;
  getParameter(pname: number): number;
  bindSampler(unit: number, sampler: WebGLSampler | null): void;
  viewport(x: number, y: number, width: number, height: number): void;
  scissor(x: number, y: number, width: number, height: number): void;
  clearColor(red: number, green: number, blue: number, alpha: number): void;
  clear(mask: number): void;
  enable(cap: number): void;
  disable(cap: number): void;
  colorMask(red: boolean, green: boolean, blue: boolean, alpha: boolean): void;
  blendEquation(mode: number): void;
  blendFuncSeparate(srcRGB: number, dstRGB: number, srcAlpha: number, dstAlpha: number): void;
  bindFramebuffer(target: number, framebuffer: WebGLFramebuffer | null): void;
  pixelStorei(pname: number, param: number): void;
  activeTexture(texture: number): void;
  createTexture(): WebGLTexture | null;
  deleteTexture(texture: WebGLTexture | null): void;
  bindTexture(target: number, texture: WebGLTexture | null): void;
  texParameteri(target: number, pname: number, param: number): void;
  texImage2D(target: number, level: number, internalformat: number, width: number, height: number,
             border: number, format: number, type: number, pixels: Uint8Array | null): void;
  texSubImage2D(target: number, level: number, xoffset: number, yoffset: number, width: number,
                height: number, format: number, type: number, pixels: Uint8Array | null): void;
  createBuffer(): WebGLBuffer | null;
  deleteBuffer(buffer: WebGLBuffer | null): void;
  bindBuffer(target: number, buffer: WebGLBuffer | null): void;
  bufferData(target: number, srcData: Uint8Array | null, usage: number): void;
  createVertexArray(): WebGLVertexArrayObject | null;
  deleteVertexArray(vertexArray: WebGLVertexArrayObject | null): void;
  bindVertexArray(array: WebGLVertexArrayObject | null): void;
  enableVertexAttribArray(index: number): void;
  vertexAttribPointer(index: number, size: number, type: number, normalized: boolean, stride: number,
                      offset: number): void;
  createShader(type: number): WebGLShader | null;
  shaderSource(shader: WebGLShader, source: string): void;
  compileShader(shader: WebGLShader): void;
  getShaderParameter(shader: WebGLShader, pname: number): boolean;
  getShaderInfoLog(shader: WebGLShader): string | null;
  deleteShader(shader: WebGLShader | null): void;
  createProgram(): WebGLProgram | null;
  attachShader(program: WebGLProgram, shader: WebGLShader): void;
  bindAttribLocation(program: WebGLProgram, index: number, name: string): void;
  linkProgram(program: WebGLProgram): void;
  getProgramParameter(program: WebGLProgram, pname: number): boolean;
  getProgramInfoLog(program: WebGLProgram): string | null;
  deleteProgram(program: WebGLProgram | null): void;
  useProgram(program: WebGLProgram | null): void;
  getUniformLocation(program: WebGLProgram, name: string): WebGLUniformLocation | null;
  uniform1i(location: WebGLUniformLocation | null, x: number): void;
  uniform2f(location: WebGLUniformLocation | null, x: number, y: number): void;
  drawElements(mode: number, count: number, type: number, offset: number): void;
}
