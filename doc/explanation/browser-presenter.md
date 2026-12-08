# The browser presenter

On the browser target, `cui.app` is the same API as natively, implemented in Titan over `titan.browser`. CUI itself, the C library with its layout, widgets and renderers, is compiled to WebAssembly unchanged. There is no handwritten JavaScript and no custom WebAssembly import: the page lends DOM objects through generated bindings, and everything the app does with them is a reflected call those bindings authorize. This page explains how frames reach the screen, how the loop sleeps, how input arrives, and what the page grants.

## Presenters

`App` picks one of two presenters at `create`.

**WebGL2** (default). A port of CUI's OpenGL ES 3 renderer (`render/cui_render_gl.c`) to reflected WebGL2 calls. It compiles CUI's own shader sources (`cui_gl_shader_source`, vendored patch 0005), binds the vertex attributes at the offsets `cui_vertex` defines, and draws each command with its scissor and texture as the C renderer does. The vertex, index and texture uploads read CUI's linear memory directly through the bounded pointer-source sinks of `titan.browser` (`webgl_buffer_data_ptr`, `webgl_tex_image_2d_ptr`, `webgl_tex_sub_image_2d_ptr`): no copy on the Titan side. Before every upload the presenter sets `UNPACK_ALIGNMENT` 1, row length and skips 0, and unbinds `PIXEL_UNPACK_BUFFER`, so the byte span the sink checks (`(h - 1) * stride + w * bpp`) is exactly the span WebGL reads.

**Canvas 2D** (fallback, or `CUI_RENDERER=software`). CUI's software renderer, with one thread so pixels are deterministic, draws into a buffer in linear memory. The presenter puts the damaged rectangle on the canvas with `canvas_put_image_data_u8` (the full `4 * W * H` buffer, with a dirty rectangle). Opaque frames are put as they are; overlay frames go through a straight-alpha staging buffer, converted only over the damaged rectangle.

Either way the clear colour is forced opaque, except in overlay mode, where it is transparent and the page shows through.

### Textures

CUI creates, updates and destroys textures through its renderer interface: the font atlas at the end of a frame, emoji and images during it, and destroys at the next `begin_frame` or at `close`. The interface's functions are state-scope trampolines. The App publishes its Lua state around every C call that can reach them (`cui_begin_frame`, `cui_end_frame`, `cui_set_renderer`, the image calls), and each trampoline adopts that publication to run the presenter's Titan code. A trampoline that finds no publication, as during finalization, is refused: it touches no Titan state and makes no host call.

Texture identifiers are never reused. A WebGL context loss starts a new epoch: identifiers from before the loss are stale, so their updates, destroys and draws do nothing. At `webglcontextrestored` the presenter rebuilds its program and buffers and reinstalls the interface, and CUI uploads its atlas again.

## The frame loop

`App:frame()` presents the previous frame, then decides whether the next one is due:

- input, a resize, `request_redraw` (from any Task) or a restored context: due now;
- CUI animating (`cui_needs_redraw`) or `continuous`: due at the next animation frame, so the loop opens a `listen_raf` registration and waits for its tick;
- otherwise CUI's next deadline (`cui_next_wakeup`): negative means sleep until something happens, zero or past means due now, positive arms a helper Task that sleeps until the deadline.

When nothing is due the owner Task suspends in the scheduler. Wakes come from the DOM listeners, the resize observer, the animation-frame registration, the deadline helper, and `request_redraw`/`quit`/`close` from other Tasks. The animation-frame registration is closed as soon as CUI stops animating, so an idle app costs no animation frames and no frames at all; a focused text field wakes about twice a second for its caret.

The frame body must not wait: `frame()` is the only suspension point, as natively. CUI callbacks (paint functions, input hooks, labels) must not wait either; on the browser even printing may wait, so collect what a callback wants to report and print it from the frame loop.

`quit` and `close` make `frame()` return false. A terminal host failure (a listener the browser aborted, a closing instance) is the one other way out: `frame()` raises `cui.Error` `app.abort` once and closes the App, and later calls raise `app.closed`. `wake_mode()` returns `"browser"`.

## Input

DOM listeners never call into CUI. They decode each event and append it to an ordered queue; `App:frame()` feeds the queue to CUI before it begins the frame, inside a publication when an input hook is installed. So input hooks run on the owner Task, in event order, never from a DOM callback.

The keyboard target is a hidden textarea under the caret. Keys with navigation defaults (arrows, Tab, Enter, Backspace, Home/End, Page Up/Down) are prevented declaratively; their text never reaches the textarea. Text has one authoritative path: each `input` event carries a snapshot of the textarea's value, and what an event inserted is that snapshot past the part already accounted for. The textarea is cleared only when every change is accounted for. This needs neither `beforeinput.data`, which is absent for pastes and replacements, nor any timing between composition and input events, so text can neither be dropped nor repeated. A composition commits once at `compositionend`, with the event's data or, without data, with what the textarea gained.

A paste is CUI's own paste: primary+V while the platform clipboard serves the pasted text. The keyboard's own primary+V is never forwarded, so a paste is inserted once. CUI reads the clipboard during the frame's widget pass, so each paste ends its frame's input and later entries wait for the next frame: several pastes before one paint all land, in order.

Pointer capture keeps moves and the release coming when the pointer leaves the canvas. `pointercancel`, a lost capture and blur release every held button exactly once; blur also releases held keys. If the queue overflows, queued input is dropped, held keys and buttons are released, and the app gets focus back when the textarea still has it.

## Authority

The image can reach only what the page composes into `create({ bindings, reflection })`. The generated modules (from `src/web/*.d.ts`) declare every member on its WebIDL owner and request exactly the global prototypes they need; the page approves each module's own `requestedGlobalAnchors`.

- `cui.bindings.mjs` grants drawing and input plumbing on elements the app already holds: no root, no document access.
- `cui-panel.bindings.mjs` adds event delivery from a page-owned canvas and textarea. Nothing in it reaches the document.
- `cui-page.bindings.mjs` is the trusted alternative: the app creates its own elements in a container, which needs `createElement` and `appendChild` on the document.
- Readback (`cui-capture.bindings.mjs`) and the system clipboard (`cui-clipboard.bindings.mjs`) are separate opt-ins.

A member outside the composition raises a capability error in the app; the browser enforces this, not titan-cui.

## Lifetimes

`close` releases everything, in order: the DOM listeners, the resize observer and animation-frame registration, the deadline helper; the textures queued for destruction, through the live renderer; the CUI context; the GL objects the presenter created; the elements the App created (page profile).

An App dropped without `close` is collected even while its listeners are registered: listener closures hold a small link record, never the App, and a weak map resolves the link. Its finalizer destroys the CUI context and admits the next `create`, but a finalizer may run inside any host call, so it never calls the host itself. It hands the App's registrations to a reaper Task, which closes them at the scheduler's next turn, whether or not the page delivers another event. The GL objects and created elements of an abandoned App are left to the page. `defer a:close()` is the supported path.

## Limits

- Screenshots under WebGL2 need the capture module. The page's own compositing (CSS, devicePixelRatio) is not part of an App screenshot.
- `App:file_dialog` returns `nil` and `open_url` returns `false`.
- `cui.files` is native-only; use bytes.
- Window management (`set_title`, `maximize`, ...) does nothing; the page owns its window.
