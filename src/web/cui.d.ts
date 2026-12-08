// titan-cui browser presenter: the base reflection grants (module `cui`).
//
// Generated into gen/browser/cui.bindings.mjs by tools/gen_bindings_js.lua.
// The Titan wrappers titan-dts-gen also emits are never compiled: the
// presenter calls these members by name through `titan.browser` reflection,
// and this file is the complete list of what it may call.
//
// The base module declares no host roots. It authorizes drawing on, and
// event delivery from, the canvas and textarea the presenter is given by one
// of the mount profiles (cui-panel.d.ts, cui-page.d.ts). Every member is
// declared on its WebIDL owner, so each generated prototype anchor is the
// object that actually defines the member.

/** Element: pointer capture on the canvas, and its position for pointer coordinates. */
declare interface Element {
  setPointerCapture(pointerId: number): void;
  releasePointerCapture(pointerId: number): void;
  getBoundingClientRect(): DOMRectReadOnly;
}

/** The canvas's client rectangle (a DOMRect inherits these from DOMRectReadOnly). */
declare interface DOMRectReadOnly {
  readonly left: number;
  readonly top: number;
}

/** HTMLElement: inline style and focus of the canvas and textarea. */
declare interface HTMLElement {
  readonly style: CSSStyleDeclaration;
  focus(options?: FocusOptionsLite): void;
  spellcheck: boolean;
  autocapitalize: string;
}

/** @titan-options */
declare interface FocusOptionsLite {
  preventScroll?: boolean;
}

declare interface CSSStyleDeclaration {
  setProperty(property: string, value: string | null, priority?: string): void;
}

/** The hidden IME textarea: committed text and its selection. */
declare interface HTMLTextAreaElement {
  value: string;
  autocomplete: string;
  readonly selectionStart: number;
  readonly selectionEnd: number;
}

declare interface HTMLCanvasElement {
  width: number;
  height: number;
  /** @titan-rename get_webgl2 */
  getContext(contextId: "webgl2", options?: ContextAttributesLite): WebGL2RenderingContext | null;
  /** @titan-rename get_2d */
  getContext(contextId: "2d", options?: ContextAttributesLite): CanvasRenderingContext2D | null;
}

/** @titan-options */
declare interface ContextAttributesLite {
  alpha?: boolean;
  antialias?: boolean;
  depth?: boolean;
  stencil?: boolean;
  premultipliedAlpha?: boolean;
  preserveDrawingBuffer?: boolean;
}

/** Canvas 2D presenter: software-rendered frames. */
declare interface CanvasRenderingContext2D {
  putImageData(imagedata: ImageData, dx: number, dy: number, dirtyX: number, dirtyY: number,
               dirtyWidth: number, dirtyHeight: number): void;
}

declare interface WebGLTexture {}
declare interface WebGLBuffer {}
declare interface WebGLProgram {}
declare interface WebGLShader {}
declare interface WebGLVertexArrayObject {}
declare interface WebGLUniformLocation {}
declare interface WebGLFramebuffer {}

/** WebGL2 presenter: the calls of CUI's OpenGL ES 3 renderer (cui_render_gl.c). */
declare interface WebGL2RenderingContext {
  isContextLost(): boolean;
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
