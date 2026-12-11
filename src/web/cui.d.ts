// titan-cui browser presenter: the base reflection grants (module `cui`).
//
// Generated into gen/browser/cui.bindings.mjs by tools/gen_bindings_js.lua.
// The Titan wrappers titan-dts-gen also emits are never compiled: the
// presenter calls these members by name through `titan.browser` reflection,
// and this file is the complete list of what it may call.
//
// The base module declares no host roots. It authorizes drawing on, and
// event delivery from, the canvas and textarea the presenter is given by one
// of the mount profiles (cui-panel.d.ts, cui-page.d.ts), and the Canvas 2D
// presenter. It anchors nothing a browser without WebGL2 lacks: the WebGL2
// grants are cui-webgl.d.ts. Every member is declared on its WebIDL owner, so
// each generated prototype anchor is the object that actually defines the
// member.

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
  blur(): void;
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

// The WebGL2 context type getContext("webgl2") returns. Its members are
// granted by cui-webgl.d.ts, which pages compose only where WebGL2 exists.
declare interface WebGL2RenderingContext {}
