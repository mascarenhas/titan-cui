-- Browser notes for tools/gen_cui_bindings.lua (design §4.12, addendum §1).
--   neutral[sym] = the portable browser semantics of a hand binding whose C call is native-only
--                  (recorded as `native_only_c + browser-neutral:<semantics>` in gen/coverage.json);
--   views[view]  = a note printed on the generated reference entry of a call view.
local presenter = "app.browser.titan drives cui_begin_frame/cui_end_frame through its WebGL2 or Canvas 2D presenter"
return {
  neutral = {
    -- cui.app (app.native.titan wraps the platform window; app.browser.titan presents into a canvas)
    cui_app_create = "cui.app.create mounts a canvas instead: " .. presenter,
    cui_app_create_with_backdrop = "cui.app.create mounts a canvas; window materials do not exist (backdrop is ignored)",
    cui_app_destroy = "App:close retires the presenter, the DOM listeners and the Context",
    cui_app_ui = "App:ui returns the browser App's Context",
    cui_app_quit = "App:quit ends the frame loop",
    cui_app_screenshot = "App:screenshot reads the presenter's pixels",
    cui_app_size = "App:size reports the canvas size in CSS pixels",
    cui_app_set_size = "App:set_size resizes a fallback-sized canvas; a page-sized canvas keeps the page's layout",
    cui_app_set_title = "App:set_title is a no-op: the page owns its title",
    cui_app_is_software = "App:is_software is true when the Canvas 2D presenter draws",
    cui_app_backend = "App:backend names the presenter: webgl2 or canvas2d",
    cui_app_last_error = "creation failures raise cui.Error app.create with the browser's reason",
    cui_app_frame_begin = "App:frame begins the next frame with cui_begin_frame when the presenter is ready",
    cui_app_frame_present = "App:frame ends the frame and presents it through the WebGL2 or Canvas 2D presenter",
    cui_app_frame_wait = "App:frame sleeps on the Task scheduler (DOM events, animation frames, timers) instead",
    cui_app_poll_prepare = "the page's event loop wakes the frame loop: no host poll exists",
    cui_app_poll_dispatch = "DOM events are fed to CUI as input as they arrive: no host poll exists",
    cui_app_poll_cancel = "no host poll exists to cancel",
    cui_app_poll_supported = "App:wake_mode is always browser: the Task scheduler sleeps on DOM events, animation frames and timers",
    cui_app_maximize = "App:maximize is a no-op",
    cui_app_minimize = "App:minimize is a no-op",
    cui_app_restore = "App:restore is a no-op",
    cui_app_window_state = "App:window_state is always WINDOW_NORMAL",
    cui_app_follow_system_theme = "App:follow_system_theme is a no-op (no authority over the page's color scheme)",
    cui_app_set_backdrop = "App:set_backdrop returns false (window materials do not exist)",
    cui_app_backdrop = "App:backdrop is always BACKDROP_NONE",
    cui_app_backdrop_opacity = "App:backdrop_opacity is always 0",
    cui_app_set_backdrop_opacity = "App:set_backdrop_opacity validates 0..255 and does nothing",
    cui_app_custom_title_bar = "App:custom_title_bar is always false (the page has no title bar)",
    cui_app_set_custom_title_bar = "App:set_custom_title_bar returns false",
    cui_app_set_position = "App:set_position is a no-op (the page lays the canvas out)",
    cui_app_placement = "App:placement reports the canvas box at 0, 0 with has_position false",
    cui_app_file_dialog = "App:file_dialog returns nil (no file dialog authority is granted)",
    cui_app_set_intercept_close = "App:set_intercept_close attaches/detaches a window beforeunload listener under cui-page (no-op under cui-panel)",
    cui_app_close_requested = "App:close_requested is always false in the browser (the browser's own beforeunload prompt confirms closing)",
    cui_app_open_url = "app.open_url returns false (opening windows from deferred events is not allowed)",
    -- cui.files (native-only module: paths name host files)
    cui_font_load_file = "cui.files is native-only; load font bytes with theme.load_font",
    cui_image_load = "cui.files is native-only; decode pixels yourself and use draw.create_image",
    cui_write_png = "cui.files is native-only; App:screenshot and Context:render_rgba return the pixels",
  },
  views = {},
}
