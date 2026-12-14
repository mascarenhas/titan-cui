// titan-cui browser presenter: the trusted full-page mount profile (module `cui.page`).
//
// The presenter creates its own canvas and hidden IME textarea inside a host
// container element. That needs document authority, and this module grants
// it in full: `Node.ownerDocument` on any reachable node, `Document.createElement`
// (the literal "canvas"/"textarea" overloads below type the generated
// wrappers only; at run time the grant is the whole method), `Node.appendChild`
// and `Element.remove`. Use it for pages that trust the app with their
// document; embed untrusted panels with cui-panel.d.ts instead. Compose it
// with the base `cui.bindings.mjs` grants.

/**
 * The container the canvas and textarea are created in. A container with a
 * non-empty content box is filled; an unsized one gets the app's fallback size.
 * @titan-root roots.root
 * @titan-caps domObserve domPrevent
 */
declare const root: HTMLElement;

declare interface Node {
  readonly ownerDocument: Document | null;
  appendChild(node: Node): Node;
}

declare interface Element {
  remove(): void;
}

declare interface Document {
  /**
   * @titan-caps domObserve domPrevent
   */
  readonly defaultView: Window | null;
  /**
   * @titan-rename create_canvas
   * @titan-caps domObserve domPrevent
   */
  createElement(tagName: "canvas"): HTMLCanvasElement;
  /**
   * @titan-rename create_textarea
   * @titan-caps domObserve domPrevent
   */
  createElement(tagName: "textarea"): HTMLTextAreaElement;
  /**
   * @titan-rename create_div
   * @titan-caps domObserve domPrevent
   */
  createElement(tagName: "div"): HTMLDivElement;
}

declare interface MediaQueryList {
  readonly matches: boolean;
}

declare interface Window {
  /** @titan-own */
  matchMedia(query: string): MediaQueryList;
}

// Drawing and event members of these elements come from the base module.
declare interface HTMLCanvasElement {}
declare interface HTMLTextAreaElement {}
declare interface HTMLDivElement {}
