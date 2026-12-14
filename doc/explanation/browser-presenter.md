# The browser presenter

On the browser target, `cui.app` is the same API as natively, implemented in Titan over `titan.browser`. CUI itself, the C library with its layout, widgets and renderers, is compiled to WebAssembly unchanged. The presenter adds no handwritten binding shim or custom WebAssembly imports; the host page still writes its own HTML and JavaScript composition to lend DOM objects through generated bindings, and everything the app does with them is a reflected call those bindings authorize. This page explains how frames reach the screen, how the loop sleeps, how input arrives, and what the page grants.

## Presenters

`App` picks one of two presenters at `create`.

**WebGL2** (default). A port of CUI's OpenGL ES 3 renderer (`render/cui_render_gl.c`) to reflected WebGL2 calls. It compiles CUI's own shader sources (`cui_gl_shader_source`), binds the vertex attributes at the offsets `cui_vertex` defines, and draws each command with its scissor and texture as the C renderer does. The vertex, index and texture uploads read CUI's linear memory directly through the bounded pointer-source sinks of `titan.browser` (`webgl_buffer_data_ptr`, `webgl_tex_image_2d_ptr`, `webgl_tex_sub_image_2d_ptr`): no copy on the Titan side. Before every upload the presenter sets `UNPACK_ALIGNMENT` 1, row length and skips 0, and unbinds `PIXEL_UNPACK_BUFFER`, so the byte span the sink checks (`(h - 1) * stride + w * bpp`) is exactly the span WebGL reads.

For each nonempty frame the App and Hud replace the vertex and index buffers with two `bufferData` calls. Neither polls `getError` around those calls: reading the flag can block the browser's main thread until the GPU process replies. A failure reported only through a GL flag, including an allocation failure, can leave a stale or missing frame until the next successful upload. A thrown upload error still raises `app.present` in the App. The browser reports context loss separately through `webglcontextlost`.

**Canvas 2D** (fallback, or `CUI_RENDERER=software`). CUI's software renderer, with one thread so pixels are deterministic, draws into a buffer in linear memory. The presenter puts the damaged rectangle on the canvas with `canvas_put_image_data_u8` (the full `4 * W * H` buffer, with a dirty rectangle). Opaque frames are put as they are; overlay frames go through a straight-alpha staging buffer, converted only over the damaged rectangle.

Either way the presenter picks the clear color: CUI's theme background made opaque, or, in overlay mode, transparent so the page shows through.

Both presenters are Titan. The only C the browser build adds besides CUI is a header declaring the two structs CUI reaches through `void *user` pointers and the vertex layout checks; command, scissor and pixel arithmetic, the clear color and the platform hooks are typed Titan, and every value is checked in Titan's 64-bit integers before it narrows to a GL integer.

### Textures

CUI creates, updates and destroys textures through its renderer interface: the font atlas at the end of a frame, emoji and images during it, and destroys at the next `begin_frame` or at `close`. The interface's functions are state-scope trampolines. The App publishes its Lua state around every C call that can reach them (`cui_begin_frame`, `cui_end_frame`, `cui_set_renderer`, the image calls), and each trampoline adopts that publication to run the presenter's Titan code. A trampoline that finds no publication, as during finalization, is refused: it touches no Titan state and makes no host call.

Texture identifiers are never reused. A WebGL context loss makes every identifier handed out so far stale, and so does the restore: an image made while the context was lost never had a GL texture. A stale texture's updates and destroys do nothing, and a draw command that names one is skipped. `Image:is_lost()` reports it: every image while the context is lost, and every image made before the restore afterwards. At `webglcontextrestored` the presenter rebuilds its program and buffers and reinstalls the interface, and CUI uploads its atlas again; the app recreates its lost images.

Every operation that makes GL objects (the program and buffers, a texture, the rebuild after a restore) commits all of them or deletes each one it made exactly once before it raises. On the App's own context the presenter checks texture creation and updates with `getError`, draining earlier flags first. A texture the browser refuses raises `texture.create`, and the App runs on. Build and restore check shader compilation and program linking; a failed rebuild after a restore leaves no object behind and ends the App (`app.present`, then `app.closed`).

### The host's context

`cui.web.attach_hud` draws into a WebGL2 context the page owns. The presenter never reads or clears the host's error state there (it checks textures against `MAX_TEXTURE_SIZE` instead), and it sets the GL state listed below (the host keeps the draw buffer `BACK` and transform feedback inactive): framebuffer, viewport and scissor, blending, depth, stencil, culling, rasterizer discard and both sample-coverage modes off, texture unit 0 with no sampler object, the unpack state. [The `cui.web` reference](../reference/cui-web.md#gl-state-contract) lists what it leaves behind.

## The frame loop

`App:frame()` presents the previous frame, then decides whether the next one is due:

- input, a resize, `request_redraw` (from any Task, on the App or on its Context) or a restored context: due now;
- CUI animating (`cui_needs_redraw`) or `continuous`: due at the next animation frame, so the loop opens a `listen_raf` registration and waits for its tick;
- otherwise CUI's next deadline (`cui_next_wakeup`): negative means sleep until something happens, zero or past means due now, positive arms a helper Task that sleeps until the deadline.

When nothing is due the owner Task suspends in the scheduler. Wakes come from the DOM listeners, the resize observer, the animation-frame registration, the deadline helper, and `request_redraw`/`quit`/`close` and `ui:request_redraw()`/`ui:request_wakeup(s)` from other Tasks. A wakeup asked for through the Context re-plans the sleep to the earliest deadline. Each frame passes CUI the whole time since the previous one (CUI caps only its animation step), so timers and the clock keep real time across long sleeps. The animation-frame registration is closed as soon as CUI stops animating, so an idle app costs no animation frames and no frames at all; a focused text field wakes about twice a second for its caret.

The frame body must not wait: `frame()` is the only suspension point, as natively. CUI callbacks (paint functions, input hooks, labels) must not wait either; on the browser even printing may wait, so collect what a callback wants to report and print it from the frame loop.

`quit` and `close` make `frame()` return false. A terminal host failure (a listener the browser aborted, a closing instance) raises `cui.Error` `app.abort` once and closes the App, and later calls raise `app.closed`; ordinary frame, host, owner, and callback errors (`app.present`, `app.owner`, callback errors) may also raise from `frame()`. `wake_mode()` returns `"browser"`.

## Input

DOM listeners never call into CUI. They decode each event and append it to an ordered queue; `App:frame()` feeds the queue to CUI before it begins the frame, inside a publication when an input hook is installed. So input hooks run on the owner Task, in event order, never from a DOM callback.

The keyboard target is a hidden textarea under the caret. Keys with navigation defaults (arrows, Tab, Enter, Backspace, Home/End, Page Up/Down) are prevented declaratively; their text never reaches the textarea. Text has one authoritative path: each `input` event carries a snapshot of the textarea's value; what an event inserted is that snapshot past `base`, the part already accounted for, and a snapshot that lost text replays the loss as Backspace presses, cut at a character boundary. A composition commits once, at `compositionend`, with the event's data (or, without data, what the textarea gained); a trailing non-composing `input` snapshot of the same text then adds nothing. The App empties the textarea between frames, never from a listener: a listener batch can still hold snapshots taken before a clear, while the frame loop runs only after every dispatched event was delivered. A virtual keyboard's deletion on the empty textarea arrives as `beforeinput` only and becomes a Backspace (or Delete) press.

A paste is CUI's own paste: primary+V while the platform clipboard serves the pasted text. The keyboard's own primary+V is never forwarded, so a paste is inserted once. CUI reads the clipboard during the frame's widget pass, so each paste ends its frame's input and later entries wait for the next frame: several pastes before one paint all land, in order.

CUI applies one frame's input by kind rather than arrival order (caret moves, then copy, cut and paste, then deletions, then the frame's text, with every shortcut read against the frame's final modifiers). Pointer and wheel listeners also synchronize modifier state (`KEY_NONE`) whenever their modifier flags differ from the last queued state so unfocused modified clicks, drags, and wheel bursts report accurate `ui:key_mods()`. The frame loop ends a frame early at any entry CUI would apply out of order: an edit key after text, a different edit key or modifier set after an edit key, a modifier change after a shortcut, mouse button press/release, or scroll (preserving release-time modifiers for that frame), a mouse button after text or an edit key, or a paste after anything ordered. A text longer than CUI's 255-byte frame buffer is split at a character boundary across frames.

Pointer capture keeps moves and the release coming when the pointer leaves the canvas. `pointercancel`, a lost capture, and blur release every held button and cancel active touch slots exactly once; blur also releases held keys. If the queue overflows, queued input is dropped, held keys, buttons, and touch slots are cleared, and the app gets focus back when the textarea still has it.

### Multi-touch, pen isolation, and the virtual keyboard

Pointer events distinguish `pointerType` (`"mouse"`, `"touch"`, and `"pen"`):

- **Real multi-touch slots.** Touch events map each active `pointerId` into CUI's 10 touch slots (`cui_input_touch`, `cui_input_touch_move`, `cui_input_touch_cancel`) rather than emulating mouse events. The `pointermove` listener uses `coalesce = "none"` so simultaneous fingers never overwrite each other in the browser's single-slot event coalescer; instead, the presenter's input queue coalesces consecutive mouse moves and per-slot touch moves up to the last frame barrier. Touch slot releases and pointer-kind changes insert frame barriers so slot reuse never creates teleport velocity spikes.
- **Pen and palm isolation.** Pen pointer events emit `cui.POINTER_PEN` and mouse pointer events emit `cui.POINTER_MOUSE` (wheel and pointer-leave events do not change `last_pointer_kind()`), and the presenter tracks the owning `pointerId` for held buttons so a simultaneous palm touch cannot hijack or prematurely release a pen stroke. Touch events report `cui.POINTER_TOUCH` unless a mouse or pen button is held; while a non-touch button is held, C updates raw touch slots without synthesizing pointer presses or overwriting the active `POINTER_MOUSE` or `POINTER_PEN` kind.
- **Virtual keyboard discipline.** Neither touch nor pen `pointerdown` focuses the hidden `<textarea>`, so scroll gestures, slider drags, button taps, and canvas touches never open the on-screen keyboard. After each frame when `ui:last_pointer_kind()` is `POINTER_TOUCH` or `POINTER_PEN` (leaving `POINTER_MOUSE` untouched for desktop shortcuts and Tab), the presenter focuses the textarea only when `wants_keyboard()` rises or a committed tap landed on the focused edit widget, and blurs it when `wants_keyboard()` becomes false with no buttons or touch slots held. Because that focus call runs on the post-frame turn rather than synchronously inside `pointerup`, it works on Android Chrome and Chromium (under transient user activation) and is unverified on iOS Safari.
- **Close interception.** Under `cui-page`, `App:set_intercept_close(true)` attaches a `beforeunload` listener with `preventDefault()` and detaches it on `set_intercept_close(false)`, `quit()`, or `close()`. `App:close_requested()` always returns `false` in the browser because the browser's own prompt serves as the confirmation dialog.

## Authority

The image can reach only what the page composes into `create({ bindings, reflection })`. The generated modules (from `src/web/*.d.ts`) declare every member on its WebIDL owner and request exactly the global prototypes they need; the page approves each module's own `requestedGlobalAnchors`.

- `cui.bindings.mjs` grants drawing and input plumbing on elements the app already holds, and the Canvas 2D presenter: no root, no document access, nothing a browser without WebGL2 lacks.
- `cui-webgl.bindings.mjs` grants the WebGL2 presenter's calls, including `WebGL2RenderingContext.getParameter` (polymorphic across WebGL query parameters, used for `MAX_TEXTURE_SIZE`); on a shared host context (`cui.web.attach_hud`), that GL handle is therefore a same-trust boundary for all granted WebGL2 calls and queries. The page composes it wherever `globalThis.WebGL2RenderingContext` exists (its manifest anchors that prototype, so it cannot be composed elsewhere). Without WebGL2 the canvas gives no `"webgl2"` context and the App uses Canvas 2D; on a WebGL2 browser without the module, `create` raises `app.create`, since a canvas that handed out a WebGL2 context never gives out a 2D one. `CUI_RENDERER=software` selects Canvas 2D there.
- `cui-panel.bindings.mjs` adds event delivery from a page-owned canvas and textarea. Nothing in it reaches the document or `window` (`has_coarse_pointer()` returns `false`, `safe_area()` returns zeros, and `set_intercept_close()` is a no-op).
- `cui-page.bindings.mjs` is the trusted alternative: the app creates its own elements in a container (`createElement` and `appendChild` on the document) and reads `Document.defaultView` for `Window.matchMedia` (cached in one `MediaQueryList` for `has_coarse_pointer()`) and `beforeunload` (`set_intercept_close()`). To measure `env(safe-area-inset-*)` live across resizes and 180° landscape flips, it mounts two hidden `position: fixed` `<div>` probes watched with `ResizeObserver`. New reflection calls degrade cleanly against older copied bindings files.
- Readback (`cui-capture.bindings.mjs`) and the system clipboard (`cui-clipboard.bindings.mjs`) are separate opt-ins.

A member outside the composition raises a capability error in the app; Titan's browser reflection bridge enforces the grants, not titan-cui.

## Lifetimes

`close` releases everything, in order: the DOM listeners (including any `beforeunload` listener), the resize observers (canvas and safe-area probes), the cached `MediaQueryList`, the animation-frame registration, and the deadline helper; the textures queued for destruction, through the live renderer; the CUI context; the GL objects the presenter created; the elements the App created (canvas, textarea, and safe-area probe divs under the page profile).

An App dropped without `close` is collected even while its listeners are registered: listener closures hold a small link record, never the App, and a weak map resolves the link; the WebGL2 presenter never references its App or Context either. Its finalizer destroys the CUI context and admits the next `create`, but a finalizer may run inside any host call, so it never calls the host itself. Each App's registrations live in a holder allocated with the App, together with a reaper Task armed at `create` and parked until needed (with a hold-only rollback if setup fails before the App takes ownership). On normal abandonment the finalizer wakes the reaper (nothing in it allocates), and the reaper closes all host registrations and detaches the owner Task's terminal listener at the scheduler's next turn, with no DOM event and no new `create`. If waking the reaper itself fails inside a finalizer, the holder is parked as stranded and retired when the owner Task ends or on the next `create`, whichever comes first. Explicit `close` releases every resource even when one release raises, then raises that first failure. The GL objects and created elements of an abandoned App are left to the page. `defer a:close()` is the supported path.

## Limits

- Screenshots under WebGL2 need the capture module. The page's own compositing (CSS, devicePixelRatio) is not part of an App screenshot.
- `App:file_dialog` returns `nil` and `open_url` returns `false`.
- `cui.files` is native-only; use bytes.
- Window management (`set_title`, `maximize`, ...) does nothing; the page owns its window.
