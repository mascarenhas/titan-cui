// titan-cui browser presenter: the confined panel mount profile (module `cui.panel`).
//
// The host page creates the canvas and the hidden IME textarea itself and
// hands both over as roots. This profile grants event observation and
// declarative default prevention on exactly those two elements, and nothing
// that reaches the document: no `ownerDocument`, no `createElement`, no
// `appendChild`. Compose it with the base `cui.bindings.mjs` grants.

/**
 * The canvas CUI draws into. Its CSS size is the host's layout; the presenter
 * sets only the backing-store size (and a CSS fallback size when the canvas
 * has none).
 * @titan-root roots.canvas
 * @titan-caps domObserve domPrevent
 */
declare const canvas: HTMLCanvasElement;

/**
 * A visually hidden textarea that receives keyboard focus, text input and IME
 * composition for the canvas.
 * @titan-root roots.textarea
 * @titan-caps domObserve domPrevent
 */
declare const textarea: HTMLTextAreaElement;

// Drawing and event members of both elements come from the base module.
declare interface HTMLCanvasElement {}
declare interface HTMLTextAreaElement {}
