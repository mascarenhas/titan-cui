// titan-cui browser presenter: a HUD's own DOM hit target (module `cui.hud`).
//
// A page that embeds a `cui.web.Hud` over its own WebGL2 scene places one
// element exactly over the region the HUD renders into and lends only that
// element. Events there belong to the HUD: the app observes them and prevents
// their defaults synchronously through its `listen_dom_events` specs; events
// elsewhere never reach it. Pointer coordinates use the base module's
// `getBoundingClientRect`. No document reach. `cui.web.hud_target()` returns
// the root (nil when the page did not compose this module).

/**
 * The HUD's own DOM hit target: an element the host places exactly over the
 * region a cui.web.Hud renders into. Events there belong to the HUD, which
 * observes them and prevents their defaults synchronously through its
 * listener specs; events elsewhere never reach it. No document reach.
 * @titan-root roots.hudtarget
 * @titan-caps domObserve domPrevent
 */
declare const hudtarget: HTMLElement;
declare interface HTMLElement {}
