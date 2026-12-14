-- Curated generator data for tools/gen_cui_bindings.lua (design §3.2). Data only: every key
-- is known to the generator, every name must exist in gen/cui-api.json / gen/cui-abi.json,
-- and an entry that changes nothing is an error. Citations are vendor/cui paths.
return {
  ------------------------------------------------------------------------------ enums (Phase 1)

  -- CUI header → Titan module that owns its enum constants (§6.2).
  header_module = {
    ["include/cui/cui.h"] = "cui",
    ["include/cui/cui_app.h"] = "cui.app",
  },

  -- Enums with a Titan replacement or no public meaning.
  skip_enums = {
    cui_size_kind = "replaced by cui.Size",
    cui_texture_format = "renderer internal",
    cui_sw_format = "renderer internal",
  },

  -- Unnamed-enum constants of the host event-loop embedding (cui.app uses them privately).
  skip_constants = {
    CUI_APP_POLL_READABLE = "host event-loop embedding (private to cui.app)",
    CUI_APP_POLL_WRITABLE = "host event-loop embedding (private to cui.app)",
    CUI_APP_POLL_ERROR = "host event-loop embedding (private to cui.app)",
    CUI_APP_POLL_STOPPED = "host event-loop embedding (private to cui.app)",
    CUI_APP_POLL_BEGIN = "host event-loop embedding (private to cui.app)",
    CUI_APP_POLL_WAIT = "host event-loop embedding (private to cui.app)",
  },

  -- Macros that are not enum members but belong with the enum constants.
  extra_constants = {
    { name = "CUI_MOD_PRIMARY", type = "Mod", doc = "The primary shortcut modifier: Command on macOS, Ctrl elsewhere." },
  },

  ------------------------------------------------------------------------------ classification (§2)

  -- §2.5: excluded C symbols (every view of the symbol follows).
  excluded = {
    cui_textf = "variadic: bound as the non-variadic cui_text; format in Titan",
    cui_log_append = "variadic: bound as the non-variadic cui_log_append_text; format in Titan",
    cui_table_cell_textf = "variadic: bound as the non-variadic cui_table_cell_text; format in Titan",
    cui_terminal_printf = "variadic: bound as the non-variadic cui_terminal_write; format in Titan",
    cui_log_appendv = "variadic: takes a va_list; bound as cui_log_append_text",
    cui_voice_orb_ex = "deprecated: superseded upstream by cui_voice_wave",
    cui_gpu_create = "gpu-backend-not-built: the D3D12/Vulkan/Metal renderers are not compiled",
    cui_gpu_destroy = "gpu-backend-not-built: the D3D12/Vulkan/Metal renderers are not compiled",
    cui_gpu_iface = "gpu-backend-not-built: the D3D12/Vulkan/Metal renderers are not compiled",
    cui_gpu_render = "gpu-backend-not-built: the D3D12/Vulkan/Metal renderers are not compiled",
    cui_gpu_render_capture = "gpu-backend-not-built: the D3D12/Vulkan/Metal renderers are not compiled",
    cui_app_run = "subsumed: App:run plus cui.app.create",
    cui_app_run_with_backdrop = "subsumed: App:run plus cui.app.create{backdrop = ...}",
    cui_app_frame = "subsumed: the Phase 2 split pump (frame_present/frame_wait/frame_begin)",
    cui_app_set_live_frame = "subsumed: cui.app owns live-resize presentation internally",
    cui_image_load_memory = "deferred: upstream 084e6f3 in-memory image decoder deferred past 0.4.0",
    cui_table_group_row_ex = "deferred: upstream 084e6f3 table group rows deferred past 0.4.0",
    cui_app_native_window = "platform-handle: a raw HWND/NSWindow/X11 Window has no portable Titan meaning",
    cui_app_wake = "c-host-threading: Titan Tasks wake the App through App:wake",
    cui_app_waker_acquire = "c-host-threading: Titan Tasks wake the App through App:wake",
    cui_app_waker_release = "c-host-threading: Titan Tasks wake the App through App:wake",
    cui_app_waker_wake = "c-host-threading: Titan Tasks wake the App through App:wake",
    cui_state = "raw-state: untyped C state blocks; Titan code keeps state in Titan values",
    cui_state_on_free = "raw-state: untyped C state blocks; Titan code keeps state in Titan values",
    cui_canvas = "subsumed: cui_canvas_ex (draw.canvas)",
    cui_gl_create = "renderer-internal: cui.app owns the renderer",
    cui_gl_destroy = "renderer-internal: cui.app owns the renderer",
    cui_gl_iface = "renderer-internal: cui.app owns the renderer",
    cui_gl_render = "renderer-internal: cui.app owns the renderer",
    cui_gl_read_pixels = "renderer-internal: cui.app owns the renderer",
    cui_gl_is_software = "renderer-internal: cui.app owns the renderer",
    cui_gl_of = "renderer-internal: shared through Context:gl_epoch and cui.draw (create_target, gl_loader, gl_texture_name)",
    cui_gl_loader_of = "renderer-internal: shared as draw.gl_loader (native); the browser lends draw.gl_context",
    cui_gl_texture_name = "renderer-internal: shared as draw.gl_texture_name (native); the browser lends draw.gl_texture",
    cui_gl_abandon = "renderer-internal: Hud:abandon and the Hud finalizer",
    cui_fs_list = "native-fs: directory listing is titan.fs; file browsers take a list callback",
    cui_avatar_upload = "texture-ownership: destroys the caller's texture and loads a dropped file with cui_image_load (src/cui_pickers.c:1599-1602), bypassing draw.Image ownership; use inputs.dropzone, files.load_image and social.avatar",
  },

  -- Duplicates that are not exclusions (C-only twins, non-_ex views).
  subsumed = {
    cui_spinner = "cui_spinner_ex",
  },

  -- Uncategorized calls by catalog section: generated module, `hand:<m>` or `private:<m>`.
  tier1_sections = {
    ["AI interfaces"] = "ai",
    ["Board"] = "planning",
    ["Capture"] = "inputs",
    ["Context and frame"] = "hand:cui",
    ["Custom drawing"] = "hand:draw",
    ["Data display"] = "data",
    ["Data grid"] = "data",
    ["Dialogs, sheets, toasts, alerts"] = "overlay",
    ["Docking"] = "data",
    ["Draw data (consumed by renderers)"] = "private:cui",
    ["Fonts"] = "hand:theme",
    ["Identity"] = "hand:cui",
    ["Input (called by the platform layer)"] = "hand:cui",
    ["Layout"] = "hand:layout",
    ["OpenGL renderer"] = "private:cui",
    ["Query builder"] = "devtools",
    ["Terminal"] = "data",
    ["The app window"] = "hand:app",
    ["Theme"] = "hand:theme",
    ["Tree table and path bar"] = "data",
    ["software renderer"] = "private:cui",
  },

  -- Calls whose category or section would place them elsewhere (§2.4).
  module_of = {
    -- toast family (category feedback / uncategorized) lives with the other overlays
    cui_toast = "overlay",
    cui_toast_action_clicked = "overlay",
    cui_line_chart = "charts",
    -- categorized calls bound by hand
    cui_card = "hand:layout",
    cui_spacer = "hand:layout",
    cui_color_of = "hand:theme",
    cui_image_create = "hand:draw",
    cui_image_update = "hand:draw",
    cui_image_destroy = "hand:draw",
    cui_image_load = "hand:files",
    cui_app_file_dialog = "hand:app",
    cui_id_scope = "hand:cui",
    cui_push_id_int = "hand:cui",
    cui_make_id = "hand:cui",
    cui_get_clipboard_text = "hand:cui",
    cui_set_clipboard_text = "hand:cui",
    cui_shortcut = "hand:cui",
    cui_time = "hand:cui",
    -- uncategorized calls outside their section's module
    cui_virtual_list = "hand:layout",
    cui_draw_emoji = "hand:draw",
    cui_emoji_supported = "hand:theme",
    cui_emoji_font_load_memory = "hand:theme",
    cui_frame_alloc = "private:cui",
    cui_frame_strdup = "private:cui",
    cui_touch_tapped_edit = "private:cui",
    cui_focus_id = "hand:cui",
    cui_focused_id = "hand:cui",
    cui_window_focused = "hand:cui",
    cui_font_load_file = "hand:files",
    cui_write_png = "hand:files",
  },

  -- §2.2 concept pages with no call link of their own.
  page_links = {
    ["prefix-and-suffix"] = { "cui_input", note = "cui_input opts `prefix`/`suffix`" },
    ["undo-toast"] = { "cui_toast", "cui_toast_action_clicked", note = "a toast with an action button" },
    ["voice-recorder"] = { "cui_chat_composer", "cui_voice_wave", note = "chat composer voice fields + voice wave" },
  },

  -- Data and opts structs no generated call reaches: `<class>: <reason>` (hand, private, unreferenced).
  structs = {
    cui_allocator = "private: the custom allocator of cui_ctx_desc (Context creation, hand)",
    cui_app_desc = "hand: cui.app.create builds it",
    cui_app_poll = "hand: the host event-loop embedding of cui.app",
    cui_canvas_result = "hand: draw.canvas",
    cui_corners = "hand: draw.rect corner radii",
    cui_ctx_desc = "hand: Context.offscreen and the App Contexts",
    cui_draw_cmd = "private: renderer draw data (presenters)",
    cui_draw_data = "private: renderer draw data (presenters)",
    cui_vertex = "private: renderer draw data (presenters)",
    cui_file_entry = "hand: cui.FileEntry, the result of file list callbacks",
    cui_input_event = "hand: cui.InputEvent (input hooks, injection)",
    cui_platform_iface = "private: the platform seam of the presenters",
    cui_renderer_iface = "private: the renderer seam of the presenters",
    cui_shadow = "hand: a member of the theme (theme module)",
    cui_theme = "hand: the theme module",
    cui_strings = "hand: theme.Strings (S-R, cui_set_strings)",
    cui_text_metrics = "hand: Context:measure_text",
    cui_window_placement = "hand: App:placement",
    cui_window_frame = "unreferenced: no function takes it (native window chrome internals)",
    cui_x11_window = "unreferenced: no function takes it (X11 backend internals)",
    cui_log_line = "state: the line storage of data.LogBuffer (read through LogBuffer:line as data.LogLine)",
    cui_terminal_line = "state: the line storage of data.TerminalBuffer",
  },

  -- Typedefs that are neither scalars, hand values, callbacks nor opaque handles.
  typedefs = {
    cui_gl_loader = "private: renderer-internal (cui.app owns the OpenGL renderer)",
    cui_input_hook_fn = "hand: Context:set_input_hook",
    cui_input_route_fn = "hand: Context input routing (dispatch.titan)",
    cui_paint_fn = "hand: draw.canvas",
  },

  -- Retention (§4.10): pointers a call keeps after it returns. Every other pointer parameter is
  -- used during the call only (`call`); arena copies (strings, input arrays) live the whole frame.
  -- `frame`: kept until the scope's end (a writable borrow copied back at end, or a rooted state);
  -- `state`: kept across frames (a state type, rooted for the frame by its widget).
  retention = {
    -- writable pointers a begin reads and writes before it returns; nothing keeps them
    cui_accordion_begin = { params = { open = { verdict = "call", cite = "cui_data.c:43-45 toggled in begin only" } } },
    cui_tree_begin = { params = { open = { verdict = "call", cite = "cui_data.c:121-160 toggled in begin only" } } },
    cui_dialog_begin = { params = { open = { verdict = "call", cite = "cui_overlay.c:702 cui__modal_begin writes it synchronously" } } },
    cui_sheet_begin = { params = { open = { verdict = "call", cite = "cui_overlay.c:702 cui__modal_begin writes it synchronously" } } },
    cui_dock_panel_begin_ex = { params = { open = { verdict = "call", cite = "cui_dock.c:1012-1040 read into p->open by value" } } },
    cui_expandable_card_begin = { params = { open = { verdict = "call", cite = "cui_disclosure.c:182,254 begin only" } } },
    cui_veil_begin_ex = { params = { revealed = { verdict = "call", cite = "cui_disclosure.c:772 read and written in begin only" } } },
    cui_board_item_begin_ex = { params = { rect = { verdict = "call", cite = "cui_nodes.c:2276-2287 gestures applied in begin" } } },
    cui_board_menu_begin = { params = { target = { verdict = "call", cite = "cui_nodes.c:2521-2560 filled in begin only" } } },
    cui_node_begin_ex = { params = {
      x = { verdict = "call", cite = "cui_nodes.c:956 moved in begin; :990 b->nx = *x copies the value" },
      y = { verdict = "call", cite = "cui_nodes.c:956 moved in begin; :990 b->ny = *y copies the value" },
    } },
    cui_path_bar_menu_begin = { params = { segment = { verdict = "call", cite = "cui_treetable.c:1226-1235 begin only" } } },
    cui_tree_table_menu_begin = { params = { node = { verdict = "call", cite = "cui_treetable.c:829 *node = st->menu_node in begin" } } },
    cui_table_begin_ex = { params = { sort = { verdict = "call", cite = "cui_data.c:395-420 the header in begin clicks it" } } },
    cui_reorder_begin = { params = { order = { verdict = "frame", cite = "cui_extras.c:733 b->order = order; end writes it" } } },
    cui_carousel_begin = { params = { index = { verdict = "frame", cite = "cui_media.c:40 b->index = index; read at :134" } } },
    cui_data_grid_begin_ex = { params = {
      columns = { verdict = "copied", cite = "cui_grid.c:90 b->cols = cols reads the frame-arena copy until end" },
      first = { verdict = "call", cite = "cui_grid.c:100-200 the visible range, written in begin" },
      last = { verdict = "call", cite = "cui_grid.c:100-200 the visible range, written in begin" },
      sort = { verdict = "call", cite = "cui_grid.c:240 the header in begin clicks it; rows never read b->o.sort" },
      selected = { verdict = "frame", cite = "cui_grid.c:90 b->o = *o; rows write it at :319-369" },
      cursor = { verdict = "frame", cite = "cui_grid.c:90 b->o = *o; rows write it at :334" },
      anchor = { verdict = "frame", cite = "cui_grid.c:90 b->o = *o; rows write it at :335" },
    } },
    cui_tree_table_begin_ex = { params = {
      nodes = { verdict = "frame", cite = "cui_treetable.c:576 b->nodes = nodes; end relinks and flags" },
      sort = { verdict = "copied", cite = "cui_treetable.c:612 written by begin's header; end re-reads the arena copy (:813)" },
      cursor = { verdict = "frame", cite = "cui_treetable.c:578 b->o = *o; end writes it at :812" },
    } },
    cui_board_begin_ex = { params = { view = { verdict = "state", cite = "cui_nodes.c:2059-2062 frame builder keeps view" } } },
    cui_node_editor_begin_ex = { params = { view = { verdict = "state", cite = "cui_nodes.c:819-823 frame builder keeps view" } } },
  },

  -- State types (§4.6): records owning C storage that CUI keeps across calls or frames.
  state_types = {
    cui_node_view = {
      name = "NodeView", new = "fields", setters = { "x", "y", "zoom" }, readonly = {},
      doc = "Pan and zoom of a node editor, board or canvas, kept between frames (CUI writes it while panning).",
    },
    cui_log_buffer = {
      name = "LogBuffer", new = "cui_log_init",
      ops = { cui_log_append_text = "append", cui_log_clear = "clear", cui_log_get = "line" },
      setters = { "now" }, readonly = { "count", "total" },
      doc = "A ring of log lines in storage it owns (`data.log_view`); appending never allocates.",
    },
    cui_terminal_buffer = {
      name = "TerminalBuffer", new = "cui_terminal_init",
      ops = { cui_terminal_write = "write", cui_terminal_clear = "clear" },
      setters = {}, readonly = { "count", "total" },
      doc = "Terminal output with ANSI colors in storage it owns (`data.terminal`); writing never allocates.",
    },
  },

  ------------------------------------------------------------------------------ scopes (§3.3)

  -- Manual (name-paired, macro-less) families need an audited policy. `payload` names which
  -- call returns the family's values; begin booleans of `always` families are payload.
  scope_policy = {
    board = { open = "if_true", payload = "none", cite = "src/cui_nodes.c:2058,2160 (false: no view or nested; end tolerates it, :2165)" },
    card_stack = { open = "always", payload = "end", cite = "src/cui_media.c:292,357 (inert box without state), :391-393" },
    data_grid = { open = "if_true", payload = "none", cite = "src/cui_grid.c:79-291 (returns true); include/cui/cui.h:1519-1526 ends only on true" },
    kanban = { open = "always", payload = "end", cite = "src/cui_planning.c:53 (void begin), :296 (end reports the move)" },
    kanban_card = { open = "always", payload = "begin", cite = "src/cui_planning.c:168-170 (false opens an inert box; true = clicked)" },
    kanban_column = { open = "always", payload = "begin", cite = "src/cui_planning.c:101-123 (returns the '+' click), :269-271 (end always pops)" },
    node = { open = "always", payload = "begin", cite = "src/cui_nodes.c:941-952,1020 (false opens an inert box; true = selected), :1023-1029" },
    node_editor = { open = "if_true", payload = "none", cite = "src/cui_nodes.c:817,894 (false: no view or nested; end tolerates it, :899)" },
    path_bar_menu = { open = "if_true", payload = "none", cite = "src/cui_treetable.c:1226-1235 (true while the menu shows; end closes the popup)" },
    reorder = { open = "always", payload = "end", cite = "src/cui_extras.c:730 (void begin), :853-858 (end: order changed)" },
    swipe_item = { open = "always", payload = "end", cite = "src/cui_actions.c:724 (void begin), :814-821 (end: chosen action)" },
    tree_table = { open = "always", payload = "end", cite = "src/cui_treetable.c:563 (void begin); end returns the events" },
  },

  -- Generated modules whose emission waits for curation (H2); classification is complete.
  pending_modules = {
    -- navigation = "H2", data = "H2", planning = "H2", devtools = "H2", ai = "H2", social = "H2",
  },

  ------------------------------------------------------------------------------ callbacks (§4.7)

  -- C callback types: Titan closure type, root trampoline and userdata constructor (I-1).
  callbacks = {
    cui_axis_label_fn = { titan = "function(float): string", tramp = "label_tramp", user = "axis_user" },
    cui_file_list_fn = { titan = "function(string, boolean): {cui.FileEntry}", tramp = "file_list_tramp",
                         user = "file_list_user" },
    ["const char * (*)(void *, int)"] = { titan = "function(integer): string", tramp = "tree_label_tramp",
                                          user = "tree_user", shared_user = "tree", slot = 1 },
    ["bool (*)(void *, int, int)"] = { titan = "function(integer, integer): boolean", tramp = "tree_drop_tramp",
                                       user = "tree_user", shared_user = "tree", slot = 2 },
    ["int (*)(void *, int, int)"] = { titan = "function(integer, integer): integer", tramp = "compare_tramp",
                                      user = "compare_user" },
  },

  -- C operations that invoke a callback stored by an earlier call of their family.
  callback_ops = {
    cui_tree_table_end = { kind = "label", cite = "src/cui_treetable.c:774-785 -> :523-526 (drag ghost label)" },
  },

  ------------------------------------------------------------------------------ marshalling (§4)

  -- Index slots (§4.9): `{ kind = "index", origin = 0 }` is shifted to 1-based (0 = none).
  index = {
    -- Phase 1 seeds
    ["cui_segmented.index"] = { kind = "index", origin = 0 },
    ["cui_select.index"] = { kind = "index", origin = 0 },
    ["cui_tabs.index"] = { kind = "index", origin = 0 },
    ["cui_radio_group.index"] = { kind = "index", origin = 0 },
    ["cui_pagination.page"] = { kind = "index", origin = 0 },
    -- controls, inputs, overlay
    ["cui_aspect_picker.index"] = { kind = "index", origin = 0 },
    ["cui_option_action.index"] = { kind = "index", origin = 0 },
    ["cui_radio_cards.index"] = { kind = "index", origin = 0 },
    ["cui_wheel_picker.index"] = { kind = "index", origin = 0 },
    ["cui_dropped_file.index"] = { kind = "index", origin = 0 },
    ["cui_command_palette.return"] = { kind = "index", origin = 0 },  -- cui.h:1302-1303 chosen command or -1
    ["cui_tour.step"] = { kind = "index", origin = 0 },
    ["cui_text_format.style"] = { kind = "index", origin = 0 },        -- index into the styles
    ["cui_dropzone.return"] = { kind = "count" },                      -- files dropped, -1 = clicked (cui.h:3182-3185)
    ["cui_palette_strip.return"] = { kind = "code" },                  -- CUI_WELL_* (cui.h palette strip)
    ["cui_split_button.return"] = { kind = "code" },                   -- 0 main, 1 + i = item i (1-based already), -1
    ["cui_radio_cards_opts.columns"] = { kind = "count" },
    ["cui_time_opts.minute_step"] = { kind = "count" },
    ["cui_wheel_opts.rows"] = { kind = "count" },
    -- charts
    ["cui_candlestick.return"] = { kind = "index", origin = 0 },       -- candle under the crosshair or -1
    ["cui_heatmap.return"] = { kind = "index", origin = 0 },           -- clicked cell row * cols + col or -1 (cui_viz.c:320)
    ["cui_heatmap.rows"] = { kind = "count" },
    ["cui_heatmap.cols"] = { kind = "count" },
    ["cui_sankey.return"] = { kind = "index", origin = 0 },            -- node i, node_count + link j, or -1
    ["cui_sankey_link.from"] = { kind = "index", origin = 0 },
    ["cui_sankey_link.to"] = { kind = "index", origin = 0 },
    ["cui_treemap_opts.selected"] = { kind = "index", origin = 0 },
    ["cui_radial_gauge_opts.ticks"] = { kind = "count" },              -- -1 hides the end labels
    ["cui_waffle_opts.columns"] = { kind = "count" },
    ["cui_waffle_opts.rows"] = { kind = "count" },
    -- instruments
    ["cui_dot_chart_result.hovered"] = { kind = "index", origin = 0 },
    ["cui_event_track_opts.selected"] = { kind = "index", origin = 0 },
    ["cui_event_track_result.added"] = { kind = "index", origin = 0 },
    ["cui_event_track_result.removed"] = { kind = "index", origin = 0 },
    ["cui_event_track_result.selected"] = { kind = "index", origin = 0 },
    ["cui_toolbar_cycle.index"] = { kind = "index", origin = 0 },
    ["cui_toolbar_radio.index"] = { kind = "index", origin = 0 },
    -- H2: ai, data, devtools, navigation, planning, social (ids are caller-chosen; offsets are byte
    -- offsets, 0 = start; `line` numbers and origin-1 indexes are 1-based in CUI already)
    ["cui_api_explorer_opts.selected"] = { kind = "index", origin = 0 },
    ["cui_api_explorer_result.selected"] = { kind = "index", origin = 0 },
    ["cui_api_explorer_result.try_it"] = { kind = "index", origin = 0 },
    ["cui_blame.line_commit"] = { kind = "index", origin = 0 },
    ["cui_blame_opts.first_line"] = { kind = "line" },
    ["cui_blame_result.clicked"] = { kind = "index", origin = 0 },
    ["cui_blame_result.hovered"] = { kind = "index", origin = 0 },
    ["cui_board_activated.item_id"] = { kind = "id" },
    ["cui_board_item.item_id"] = { kind = "id" },
    ["cui_board_item_deleted.item_id"] = { kind = "id" },
    ["cui_board_label_changed.link_id"] = { kind = "id" },
    ["cui_board_link.from_item"] = { kind = "id" },
    ["cui_board_link.link_id"] = { kind = "id" },
    ["cui_board_link.to_item"] = { kind = "id" },
    ["cui_board_link_created.from_item"] = { kind = "id" },
    ["cui_board_link_created.to_item"] = { kind = "id" },
    ["cui_board_link_dropped.from_item"] = { kind = "id" },
    ["cui_board_link_removed.link_id"] = { kind = "id" },
    ["cui_board_selected.item_id"] = { kind = "id" },
    ["cui_board_target.item"] = { kind = "id" },
    ["cui_board_target.link"] = { kind = "id" },
    ["cui_breadcrumb.return"] = { kind = "index", origin = 0 },
    ["cui_card_stack_end.return"] = { kind = "code" },
    ["cui_carousel.index"] = { kind = "index", origin = 0 },
    ["cui_code_editor_goto.column"] = { kind = "index", origin = 1 },
    ["cui_code_editor_opts.tab_size"] = { kind = "count" },
    ["cui_code_editor_result.anchor"] = { kind = "offset" },
    ["cui_code_editor_result.bracket"] = { kind = "offset" },
    ["cui_code_editor_result.bracket_match"] = { kind = "offset" },
    ["cui_code_editor_result.column"] = { kind = "index", origin = 1 },
    ["cui_code_editor_result.cursor"] = { kind = "offset" },
    ["cui_code_editor_result.find_index"] = { kind = "index", origin = 1 },
    ["cui_code_editor_result.find_matches"] = { kind = "count" },
    ["cui_code_editor_select.anchor"] = { kind = "offset" },
    ["cui_code_editor_select.cursor"] = { kind = "offset" },
    ["cui_commit.parent"] = { kind = "index", origin = 0 },
    ["cui_commit_graph_opts.selected"] = { kind = "index", origin = 0 },
    ["cui_commit_graph_result.activated"] = { kind = "index", origin = 0 },
    ["cui_commit_graph_result.clicked"] = { kind = "index", origin = 0 },
    ["cui_commit_graph_result.hovered"] = { kind = "index", origin = 0 },
    ["cui_composer_opts.model"] = { kind = "index", origin = 0 },
    ["cui_composer_opts.removed"] = { kind = "index", origin = 0 },
    ["cui_coverage_result.activated"] = { kind = "index", origin = 0 },
    ["cui_curve_opts.selected"] = { kind = "index", origin = 0 },
    ["cui_curve_result.added"] = { kind = "index", origin = 0 },
    ["cui_curve_result.removed"] = { kind = "index", origin = 0 },
    ["cui_curve_result.selected"] = { kind = "index", origin = 0 },
    ["cui_data_grid_begin.first"] = { kind = "index", origin = 0 },
    ["cui_data_grid_begin.last"] = { kind = "end" },
    ["cui_data_grid_begin.row_count"] = { kind = "count" },
    ["cui_data_grid_row.row"] = { kind = "index", origin = 0, none = false },
    ["cui_diagnostic.column"] = { kind = "index", origin = 1 },
    ["cui_diff_opts.current"] = { kind = "index", origin = 0 },
    ["cui_diff_result.added"] = { kind = "count" },
    ["cui_diff_result.current"] = { kind = "index", origin = 0 },
    ["cui_diff_result.removed"] = { kind = "count" },
    ["cui_diff_row.change"] = { kind = "index", origin = 0 },
    ["cui_diff_row.new_line"] = { kind = "index", origin = 0 },
    ["cui_diff_row.old_line"] = { kind = "index", origin = 0 },
    ["cui_diff_stats.added"] = { kind = "count" },
    ["cui_diff_stats.removed"] = { kind = "count" },
    ["cui_diff_view_rows.first"] = { kind = "index", origin = 0, min = 1 },  -- cui_diff.c:1062 writes nothing before 0
    ["cui_doc_tabs.selected"] = { kind = "index", origin = 0 },
    ["cui_doc_tabs_result.close"] = { kind = "index", origin = 0 },
    ["cui_doc_tabs_result.move_from"] = { kind = "index", origin = 0 },
    ["cui_doc_tabs_result.move_to"] = { kind = "index", origin = 0 },
    ["cui_feature_flags_result.env"] = { kind = "index", origin = 0 },
    ["cui_feature_flags_result.flag"] = { kind = "index", origin = 0 },
    ["cui_flame_graph.selected"] = { kind = "index", origin = 0 },
    ["cui_flame_result.hovered"] = { kind = "index", origin = 0 },
    ["cui_flame_result.zoomed"] = { kind = "index", origin = 0 },
    ["cui_flame_span.depth"] = { kind = "count" },
    ["cui_gantt.return"] = { kind = "index", origin = 0 },
    ["cui_gantt_task.depends_on"] = { kind = "index", origin = 0 },
    ["cui_gradient_opts.selected"] = { kind = "index", origin = 0 },
    ["cui_gradient_result.added"] = { kind = "index", origin = 0 },
    ["cui_gradient_result.removed"] = { kind = "index", origin = 0 },
    ["cui_gradient_result.selected"] = { kind = "index", origin = 0 },
    ["cui_graph_edge.from"] = { kind = "index", origin = 0 },
    ["cui_graph_edge.to"] = { kind = "index", origin = 0 },
    ["cui_graph_opts.selected"] = { kind = "index", origin = 0 },
    ["cui_graph_result.activated"] = { kind = "index", origin = 0 },
    ["cui_graph_result.clicked"] = { kind = "index", origin = 0 },
    ["cui_graph_result.hovered"] = { kind = "index", origin = 0 },
    ["cui_grid_opts.anchor"] = { kind = "index", origin = 0 },
    ["cui_grid_opts.cursor"] = { kind = "index", origin = 0 },
    ["cui_hex_view_opts.bytes_per_row"] = { kind = "count" },
    ["cui_kanban_card_begin.card_id"] = { kind = "id" },
    ["cui_kanban_column_begin.card_count"] = { kind = "count" },
    ["cui_kanban_move.card"] = { kind = "id" },
    ["cui_kanban_move.from_column"] = { kind = "index", origin = 0 },
    ["cui_kanban_move.to_column"] = { kind = "index", origin = 0 },
    ["cui_kanban_move.to_index"] = { kind = "index", origin = 0 },
    ["cui_keymap_binding.category"] = { kind = "index", origin = 0 },
    ["cui_markdown_result.task_offset"] = { kind = "offset" },
    ["cui_model_picker.selected"] = { kind = "index", origin = 0 },
    ["cui_month_opts.first_weekday"] = { kind = "code" },
    ["cui_month_result.event"] = { kind = "index", origin = 0 },
    ["cui_node_begin.node_id"] = { kind = "id" },
    ["cui_node_deleted.node_id"] = { kind = "id" },
    ["cui_node_input.pin_id"] = { kind = "id" },
    ["cui_node_link.from_pin"] = { kind = "id" },
    ["cui_node_link.link_id"] = { kind = "id" },
    ["cui_node_link.to_pin"] = { kind = "id" },
    ["cui_node_link_created.from_pin"] = { kind = "id" },
    ["cui_node_link_created.to_pin"] = { kind = "id" },
    ["cui_node_link_removed.link_id"] = { kind = "id" },
    ["cui_node_output.pin_id"] = { kind = "id" },
    ["cui_pagination.page_count"] = { kind = "count" },
    ["cui_path_bar_menu_begin.segment"] = { kind = "index", origin = 0 },
    ["cui_path_bar_result.clicked"] = { kind = "index", origin = 0 },
    ["cui_pipeline_job.stage"] = { kind = "index", origin = 0 },
    ["cui_pipeline_opts.selected"] = { kind = "index", origin = 0 },
    ["cui_pipeline_result.clicked"] = { kind = "index", origin = 0 },
    ["cui_pipeline_result.hovered"] = { kind = "index", origin = 0 },
    ["cui_problems_result.activated"] = { kind = "index", origin = 0 },
    ["cui_problems_result.selected"] = { kind = "index", origin = 0 },
    ["cui_prompt_suggestions_opts.columns"] = { kind = "count" },
    ["cui_prop_enum.index"] = { kind = "index", origin = 0 },
    ["cui_query_node.field"] = { kind = "index", origin = 0 },
    ["cui_regex_match.group_end"] = { kind = "offset" },
    ["cui_regex_match.group_start"] = { kind = "offset" },               -- byte offsets (element g is group g)
    ["cui_regex_match.groups"] = { kind = "count" },
    ["cui_response_actions_opts.vote"] = { kind = "code" },
    ["cui_stack_frame.column"] = { kind = "index", origin = 1 },
    ["cui_stack_frame.source_first"] = { kind = "line" },
    ["cui_stack_trace_result.clicked"] = { kind = "index", origin = 0 },
    ["cui_stepper.current"] = { kind = "index", origin = 0 },
    ["cui_tab_bar.selected"] = { kind = "index", origin = 0 },
    ["cui_table_reveal_row.row"] = { kind = "index", origin = 0 },
    ["cui_table_sort.column"] = { kind = "index", origin = 0 },
    ["cui_test_explorer_result.activated"] = { kind = "index", origin = 0 },
    ["cui_test_explorer_result.run"] = { kind = "index", origin = 0 },
    ["cui_test_explorer_result.selected"] = { kind = "index", origin = 0 },
    ["cui_time_histogram_result.hovered"] = { kind = "index", origin = 0 },
    ["cui_timeline_editor_opts.current_key"] = { kind = "index", origin = 0 },
    ["cui_timeline_editor_opts.current_track"] = { kind = "index", origin = 0 },
    ["cui_timeline_editor_result.added_key"] = { kind = "index", origin = 0 },
    ["cui_timeline_editor_result.added_track"] = { kind = "index", origin = 0 },
    ["cui_timeline_editor_result.clip"] = { kind = "index", origin = 0 },
    ["cui_timeline_editor_result.clip_track"] = { kind = "index", origin = 0 },
    ["cui_timeline_editor_result.current_key"] = { kind = "index", origin = 0 },
    ["cui_timeline_editor_result.current_track"] = { kind = "index", origin = 0 },
    ["cui_timeline_editor_result.hovered_key"] = { kind = "index", origin = 0 },
    ["cui_timeline_editor_result.hovered_track"] = { kind = "index", origin = 0 },
    ["cui_timeline_editor_result.removed_clips"] = { kind = "count" },
    ["cui_timeline_editor_result.removed_keys"] = { kind = "count" },
    ["cui_timeline_editor_result.toggled"] = { kind = "index", origin = 0 },
    ["cui_timeline_track.key_capacity"] = { kind = "count" },
    ["cui_trace_result.hovered"] = { kind = "index", origin = 0 },
    ["cui_trace_result.hovered_link"] = { kind = "index", origin = 0 },
    ["cui_trace_span.depth"] = { kind = "count" },
    ["cui_trace_span.track"] = { kind = "index", origin = 0 },
    ["cui_trace_view.selected"] = { kind = "index", origin = 0 },
    ["cui_tree_move.return"] = { kind = "index", origin = 0 },
    ["cui_tree_move.root"] = { kind = "index", origin = 0 },
    ["cui_tree_move.target"] = { kind = "index", origin = 0 },
    ["cui_tree_move.move"] = { kind = "index", origin = 0 },
    ["cui_reorder_begin.order"] = { kind = "index", origin = 0 },      -- item indexes in display order
    ["cui_tree_node.first_child"] = { kind = "index", origin = 0 },
    ["cui_tree_node.next_sibling"] = { kind = "index", origin = 0 },
    ["cui_tree_node.parent"] = { kind = "index", origin = 0 },
    ["cui_tree_sort.return"] = { kind = "index", origin = 0 },
    ["cui_tree_sort.root"] = { kind = "index", origin = 0 },
    ["cui_tree_table_depth.return"] = { kind = "count" },
    ["cui_tree_table_events.activated"] = { kind = "index", origin = 0 },
    ["cui_tree_table_events.collapsed"] = { kind = "index", origin = 0 },
    ["cui_tree_table_events.drop_target"] = { kind = "index", origin = 0 },
    ["cui_tree_table_events.drop_where"] = { kind = "code" },
    ["cui_tree_table_events.expanded"] = { kind = "index", origin = 0 },
    -- int returns (every one curated): clicked or active item -> 1-based; flags, codes, handles,
    -- counts and values stay as C returns them
    ["cui_activity_rings.return"] = { kind = "index", origin = 0 },
    ["cui_agent_plan.return"] = { kind = "index", origin = 0 },
    ["cui_bar_list.return"] = { kind = "index", origin = 0 },
    ["cui_calendar_heatmap.return"] = { kind = "index", origin = 0 },
    ["cui_checklist.return"] = { kind = "index", origin = 0 },
    ["cui_funnel.return"] = { kind = "index", origin = 0 },
    ["cui_prompt_suggestions.return"] = { kind = "index", origin = 0 },
    ["cui_radar_chart.return"] = { kind = "index", origin = 0 },
    ["cui_reactions.return"] = { kind = "index", origin = 0 },
    ["cui_scatter_chart.return"] = { kind = "index", origin = 0 },
    ["cui_source_list.return"] = { kind = "index", origin = 0 },
    ["cui_speed_dial.return"] = { kind = "index", origin = 0 },
    ["cui_split_bar.return"] = { kind = "index", origin = 0 },
    ["cui_treemap.return"] = { kind = "index", origin = 0 },
    ["cui_waffle.return"] = { kind = "index", origin = 0 },
    ["cui_toc.return"] = { kind = "index", origin = 0 },
    ["cui_chat_composer.return"] = { kind = "code" },
    ["cui_comment.return"] = { kind = "code" },
    ["cui_gradient_slider.return"] = { kind = "code" },
    ["cui_now_playing.return"] = { kind = "code" },
    ["cui_response_actions.return"] = { kind = "code" },
    ["cui_voice_note.return"] = { kind = "code" },
    ["cui_voice_session.return"] = { kind = "code" },
    ["cui_tour.return"] = { kind = "code" },
    ["cui_canvas_controls.return"] = { kind = "code" },
    ["cui_format_bar.return"] = { kind = "code" },
    ["cui_inline_edit.return"] = { kind = "code" },
    ["cui_input.return"] = { kind = "code" },
    ["cui_option_action.return"] = { kind = "code" },
    ["cui_seed_field.return"] = { kind = "code" },
    ["cui_step_slider.return"] = { kind = "code" },
    ["cui_selection_bar.return"] = { kind = "code" },
    ["cui_search.return"] = { kind = "code" },
    ["cui_textarea.return"] = { kind = "code" },
    ["cui_toast.return"] = { kind = "code" },
    ["cui_swipe_item_end.return"] = { kind = "code" },
    ["cui_regex_search.return"] = { kind = "code" },
    ["cui_pattern_meter.return"] = { kind = "count" },
    ["cui_diff_compute.return"] = { kind = "count" },
    ["cui_diff_view_rows.return"] = { kind = "count" },
    ["cui_signature_points.return"] = { kind = "count" },
    ["cui_url_params.return"] = { kind = "count" },
    ["cui_voice_resample.return"] = { kind = "count" },
    ["cui_password_strength.return"] = { kind = "value" },
    ["cui_date_to_days.return"] = { kind = "value" },
    -- every int slot is curated (index base, or what it counts or encodes)
    ["cui_aspect.h"] = { kind = "value" },
    ["cui_aspect.w"] = { kind = "value" },
    ["cui_aspect_picker_opts.base"] = { kind = "value" },
    ["cui_avatar_group.max_visible"] = { kind = "count" },
    ["cui_bar_list_opts.max_rows"] = { kind = "count" },
    ["cui_blame_commit.time"] = { kind = "value" },
    ["cui_blame_opts.now"] = { kind = "value" },
    ["cui_cal_event.day"] = { kind = "value" },
    ["cui_card_stack_begin.count"] = { kind = "count" },
    ["cui_card_stack_item.depth"] = { kind = "count" },
    ["cui_card_stack_opts.visible"] = { kind = "count" },
    ["cui_carousel.count"] = { kind = "count" },
    ["cui_citation.number"] = { kind = "count" },
    ["cui_code_editor_goto.line"] = { kind = "index", origin = 1 },  -- 1 based in C already
    ["cui_code_editor_result.length"] = { kind = "count" },
    ["cui_code_editor_result.line"] = { kind = "index", origin = 1 },  -- 1 based in C already
    ["cui_code_editor_result.line_count"] = { kind = "count" },
    ["cui_code_opts.highlight_from"] = { kind = "index", origin = 1 },  -- 1 based in C already
    ["cui_code_opts.highlight_to"] = { kind = "index", origin = 1 },  -- 1 based in C already
    ["cui_comment_opts.depth"] = { kind = "count" },
    ["cui_comment_opts.likes"] = { kind = "count" },
    ["cui_composer_opts.max_lines"] = { kind = "count" },
    ["cui_coverage_file.branches"] = { kind = "count" },
    ["cui_coverage_file.branches_hit"] = { kind = "count" },
    ["cui_coverage_file.functions"] = { kind = "count" },
    ["cui_coverage_file.functions_hit"] = { kind = "count" },
    ["cui_coverage_file.lines"] = { kind = "count" },
    ["cui_coverage_file.lines_hit"] = { kind = "count" },
    ["cui_cron_next.after"] = { kind = "value" },
    ["cui_cron_next.utc_offset"] = { kind = "value" },
    ["cui_cropper.image_h"] = { kind = "value" },
    ["cui_cropper.image_w"] = { kind = "value" },
    ["cui_curve_editor.capacity"] = { kind = "count" },
    ["cui_date.day"] = { kind = "value" },
    ["cui_date.month"] = { kind = "value" },
    ["cui_date.year"] = { kind = "value" },
    ["cui_date_from_days.days"] = { kind = "value" },
    ["cui_diagnostic.line"] = { kind = "index", origin = 1 },  -- 1 based in C already
    ["cui_diff_hunk.new_count"] = { kind = "count" },
    ["cui_diff_hunk.new_start"] = { kind = "line" },  -- 0 based line
    ["cui_diff_hunk.old_count"] = { kind = "count" },
    ["cui_diff_hunk.old_start"] = { kind = "line" },  -- 0 based line (design §4.9: lines are coordinates)
    ["cui_diff_opts.context"] = { kind = "count" },
    ["cui_diff_range.length"] = { kind = "count" },
    ["cui_diff_range.start"] = { kind = "offset" },  -- byte offset
    ["cui_diff_result.changes"] = { kind = "count" },
    ["cui_diff_result.folds"] = { kind = "count" },
    ["cui_diff_result.hidden"] = { kind = "count" },
    ["cui_diff_row.hidden"] = { kind = "count" },
    ["cui_diff_stats.hunks"] = { kind = "count" },
    ["cui_diff_stats.new_lines"] = { kind = "count" },
    ["cui_diff_stats.old_lines"] = { kind = "count" },
    ["cui_dock_item_opts.badge"] = { kind = "count" },
    ["cui_dot_chart.count"] = { kind = "count" },
    ["cui_emoji_picker_opts.tone"] = { kind = "code" },
    ["cui_event_track.capacity"] = { kind = "count" },
    ["cui_expandable_text_opts.lines"] = { kind = "count" },
    ["cui_file_browser_opts.max_entries"] = { kind = "count" },
    ["cui_gantt.days"] = { kind = "value" },
    ["cui_gantt_opts.today"] = { kind = "value" },
    ["cui_gantt_task.end"] = { kind = "value" },
    ["cui_gantt_task.start"] = { kind = "value" },
    ["cui_gradient_editor.capacity"] = { kind = "count" },
    ["cui_grid_column.priority"] = { kind = "count" },
    ["cui_heading.level"] = { kind = "count" },
    ["cui_hex_result.hovered"] = { kind = "offset" },  -- a byte offset, -1 for none (design §4.9: offsets pass through)
    ["cui_http_method_name.method"] = { kind = "code" },
    ["cui_http_reason.status"] = { kind = "code" },
    ["cui_image_viewer.image_h"] = { kind = "value" },
    ["cui_image_viewer.image_w"] = { kind = "value" },
    ["cui_json_opts.expand_depth"] = { kind = "count" },
    ["cui_json_opts.max_nodes"] = { kind = "count" },
    ["cui_kanban_column_opts.limit"] = { kind = "count" },
    ["cui_key_combo.mods"] = { kind = "code" },
    ["cui_keymap_opts.mods"] = { kind = "code" },
    ["cui_keymap_result.conflicts"] = { kind = "count" },
    ["cui_kv_editor.capacity"] = { kind = "count" },
    ["cui_markdown_opts.length"] = { kind = "count" },
    ["cui_markdown_result.task_line"] = { kind = "index", origin = 1 },  -- 1 based in C already
    ["cui_money_opts.decimals"] = { kind = "count" },
    ["cui_multi_select_opts.max_chips"] = { kind = "count" },
    ["cui_net_request.status"] = { kind = "code" },
    ["cui_number_opts.decimals"] = { kind = "count" },
    ["cui_otp_input.length"] = { kind = "count" },
    ["cui_pin_opts.type"] = { kind = "code" },
    ["cui_presence.max_visible"] = { kind = "count" },
    ["cui_presence_pill_opts.max_visible"] = { kind = "count" },
    ["cui_problems_result.shown"] = { kind = "count" },
    ["cui_prop_int.value"] = { kind = "value" },
    ["cui_query_builder.capacity"] = { kind = "count" },
    ["cui_query_node.depth"] = { kind = "count" },
    ["cui_query_node.op"] = { kind = "code" },
    ["cui_query_op_name.op"] = { kind = "code" },
    ["cui_query_opts.max_depth"] = { kind = "count" },
    ["cui_radio.option"] = { kind = "code" },
    ["cui_radio.value"] = { kind = "code" },
    ["cui_range_calendar.months"] = { kind = "count" },
    ["cui_rating.max"] = { kind = "count" },
    ["cui_rating.value"] = { kind = "value" },
    ["cui_reaction.count"] = { kind = "count" },
    ["cui_regex_match.end"] = { kind = "offset" },
    ["cui_regex_match.start"] = { kind = "offset" },  -- byte offset (cui_regex.c:497)
    ["cui_regex_search.flags"] = { kind = "code" },
    ["cui_regex_search.from"] = { kind = "offset" },  -- byte offset to search from
    ["cui_regex_tester_opts.flags"] = { kind = "code" },
    ["cui_regex_tester_result.matches"] = { kind = "count" },
    ["cui_reorder_item.position"] = { kind = "index", origin = 0 },  -- display row, cui.h:1377-1383
    ["cui_request_bar.method"] = { kind = "code" },
    ["cui_response_status.status"] = { kind = "code" },
    ["cui_result_card_opts.image_h"] = { kind = "value" },
    ["cui_result_card_opts.image_w"] = { kind = "value" },
    ["cui_ruler_opts.major_every"] = { kind = "count" },
    ["cui_schedule_opts.next_count"] = { kind = "count" },
    ["cui_schedule_opts.now"] = { kind = "value" },
    ["cui_schedule_result.next"] = { kind = "value" },
    ["cui_selection_bar.count"] = { kind = "count" },
    ["cui_stack_frame.line"] = { kind = "index", origin = 1 },  -- 1 based in C already
    ["cui_step_slider.max"] = { kind = "count" },
    ["cui_step_slider.min"] = { kind = "value" },
    ["cui_step_slider.value"] = { kind = "value" },
    ["cui_tab_bar_item.badge"] = { kind = "count" },
    ["cui_tag_opts.max_tags"] = { kind = "count" },
    ["cui_test_explorer_result.failed"] = { kind = "count" },
    ["cui_test_explorer_result.passed"] = { kind = "count" },
    ["cui_test_explorer_result.skipped"] = { kind = "count" },
    ["cui_test_explorer_result.total"] = { kind = "count" },
    ["cui_test_item.depth"] = { kind = "count" },
    ["cui_text_mark.color"] = { kind = "code" },
    ["cui_text_mark.end"] = { kind = "offset" },
    ["cui_text_mark.start"] = { kind = "offset" },  -- byte offset
    ["cui_theme_switcher.mode"] = { kind = "code" },
    ["cui_time_dial.hour"] = { kind = "value" },
    ["cui_time_dial.minute"] = { kind = "value" },
    ["cui_time_histogram.buckets"] = { kind = "count" },
    ["cui_time_picker.hour"] = { kind = "value" },
    ["cui_time_picker.minute"] = { kind = "value" },
    ["cui_timeline_editor_opts.ruler"] = { kind = "code" },
    ["cui_timeline_track.depth"] = { kind = "count" },
    ["cui_toast_action_clicked.handle"] = { kind = "id" },
    ["cui_toast_dismiss.handle"] = { kind = "id" },
    ["cui_toc_item.level"] = { kind = "count" },
    ["cui_trace_link.from"] = { kind = "index", origin = 0 },  -- index into the spans
    ["cui_trace_link.to"] = { kind = "index", origin = 0 },  -- index into the spans
    ["cui_tree_cell.depth"] = { kind = "count" },
    ["cui_tree_move.where"] = { kind = "code" },
    ["cui_feature_flag.rollout"] = { kind = "value" },                  -- a percent per environment, not a position
    ["cui_tree_table_events.load"] = { kind = "index", origin = 0 },      -- node lists: one 0-based node per element
    ["cui_tree_table_events.dropped"] = { kind = "index", origin = 0 },
    ["cui_tree_table_menu.node"] = { kind = "index", origin = 0 },
    ["cui_tree_table_opts.cursor"] = { kind = "index", origin = 0 },
    ["cui_tree_table_opts.root"] = { kind = "index", origin = 0 },
    ["cui_tree_table_row.return"] = { kind = "index", origin = 0 },
    ["cui_uptime_result.day"] = { kind = "index", origin = 0 },
    ["cui_uptime_result.service"] = { kind = "index", origin = 0 },
    ["cui_waterfall_opts.selected"] = { kind = "index", origin = 0 },
    ["cui_waterfall_result.activated"] = { kind = "index", origin = 0 },
    ["cui_waterfall_result.clicked"] = { kind = "index", origin = 0 },
    ["cui_waterfall_result.hovered"] = { kind = "index", origin = 0 },
    ["cui_week_calendar.return"] = { kind = "index", origin = 0 },
  },

  -- Pointer extents (§4.3) beyond the adjacency rule.
  extent = {
    -- Phase 1 seeds: icons parallel to the items
    ["cui_segmented_opts.icons"] = { len = "parallel:items" },
    ["cui_select_opts.icons"] = { len = "parallel:items" },
    ["cui_tabs_opts.icons"] = { len = "parallel:items" },
    -- single scalar out-pointers next to a count (not arrays)
    ["cui_pagination.page"] = { scalar = true },
    -- controls, inputs, overlay
    ["cui_multi_select.selected"] = { len = "param:count", dir = "inout" },
    ["cui_multi_select_opts.icons"] = { len = "parallel:items" },
    ["cui_toggle_group.values"] = { len = "param:count", dir = "inout" },
    ["cui_toggle_group_opts.icons"] = { len = "parallel:labels" },
    ["cui_palette_strip.colors"] = { len = "param:count", dir = "inout" },
    ["cui_split_button_opts.item_icons"] = { len = "parallel:items" },
    -- labels[*value - min] after C turns max <= min into min + 1 (cui_creative.c:597-598,627)
    ["cui_step_slider_opts.labels"] = { len = "span:min,max", at_least = 2 },
    ["cui_emoji_picker_opts.group_names"] = { len = "fixed:10" },
    ["cui_fader_opts.meter"] = { len = "param:meter_channels" },
    ["cui_gradient_slider_opts.color_out"] = { dir = "out", single = true, cite = "cui.h:4212, cui_creative.c:523 (*o->color_out = c)" },
    -- cui.h:1340 "code must hold length + 1 bytes"; a length <= 0 draws nothing and never touches code
    -- (cui_extras.c:311)
    ["cui_otp_input.code"] = { cap = "min:length + 1", when = "length > 0" },
    ["cui_signature_points.points"] = { dir = "borrowed", len = "return" },   -- state points, copied at once
    ["cui_signature_points.stroke_ends"] = { dir = "borrowed", len = "out:stroke_count" },  -- static buffer
    -- charts
    ["cui_calendar_heatmap.values"] = { len = "param:days" },
    ["cui_sankey_opts.node_colors"] = { len = "parallel:nodes" },
    ["cui_scatter_series.points"] = { len = "param:count" },
    ["cui_candlestick_opts.labels"] = { len = "parallel:candles" },
    ["cui_donut_chart.values"] = { len = "param:count" },
    ["cui_heatmap.values"] = { len = "product:rows,cols" },
    ["cui_heatmap_opts.col_labels"] = { len = "param:cols" },
    ["cui_heatmap_opts.row_labels"] = { len = "param:rows" },
    ["cui_radar_chart.axes"] = { len = "param:axis_count" },
    -- instruments
    ["cui_dot_series.values"] = { len = "param:count" },                -- the dot_chart call's `count`
    ["cui_level_meter.levels"] = { len = "param:channels" },
    ["cui_toolbar_radio_opts.labels"] = { len = "parallel:icons" },
    ["cui_event_track.times"] = { len = "count_ptr:count", cap = "param:capacity", dir = "inout" },
    -- one value beside an unrelated count or size: cited single-record verdicts (fact-check F78)
    ["cui_flame_graph.view"] = { single = true, cite = "cui.h:4036-4042 (one viewport: *view), cui_flame.c:759" },
    ["cui_trace_view.view"] = { single = true, cite = "cui.h:4754-4761 (time range and scroll in *view), cui_flame.c:1929-1930" },
    ["cui_hex_view.sel"] = { single = true, cite = "cui.h:3977-3978 (one cui_hex_selection; NULL keeps it in the view)" },
    ["cui_month_calendar.month"] = { single = true, cite = "cui.h:2852-2857 (the shown month, *month)" },
    -- writable record spans: C edits the list and its length within `capacity` (fact-check F78)
    ["cui_curve_editor.keys"] = { len = "count_ptr:count", cap = "param:capacity", dir = "inout" },      -- cui_curves.c:690-701
    ["cui_gradient_editor.stops"] = { len = "count_ptr:count", cap = "param:capacity", dir = "inout" },  -- cui_curves.c:1156-1167
    ["cui_kv_editor.pairs"] = { len = "count_ptr:count", cap = "param:capacity", dir = "inout" },        -- cui_devtools.c:94-105
    ["cui_query_builder.nodes"] = { len = "count_ptr:count", cap = "param:capacity", dir = "inout" },    -- cui_devtools.c:1284-1303
    ["cui_selection_bar_opts.selected"] = { len = "param:item_count", dir = "inout" },
    -- H2
    ["cui_markdown_apply_task.text"] = { cap = "min:1" },                -- edits one byte in place (cui_markdown.c:1385)
    ["cui_blame.lines"] = { len = "param:line_count" },
    ["cui_blame.line_commit"] = { len = "parallel:lines" },             -- a commit index per line
    ["cui_hex_view.data"] = { len = "bytes:size" },
    ["cui_kanban_end.move"] = { dir = "out" },                           -- written when a card was dropped
    ["cui_grid_opts.selected"] = { len = "param:row_count", dir = "inout" },   -- cui.h:1542 one bool per row
    -- cui_regex.c:500-503: slot 0 is the whole match (start/end), slots 1..groups the groups
    ["cui_regex_match.group_start"] = { first = 1 },
    ["cui_regex_match.group_end"] = { first = 1 },
    ["cui_regex_match.group_name"] = { first = 1 },
    ["cui_prop_vec2.value"] = { len = "param:components", dir = "inout" },    -- cui.h:5689 fixed views: 2, 3, 4 floats
    ["cui_prop_vec3.value"] = { len = "param:components", dir = "inout" },
    ["cui_prop_vec4.value"] = { len = "param:components", dir = "inout" },
    ["cui_diff_view_rows.rows"] = { len = "param:cap", dir = "out", written = "$r - first + 1", total = "$r" }, -- returns the total
    ["cui_data_grid_begin.first"] = { dir = "out" },                          -- cui.h:1549 returns the visible range
    ["cui_data_grid_begin.last"] = { dir = "out" },
    ["cui_url_params.pairs"] = { len = "param:cap", dir = "out", written = "$r" },     -- returns the pairs written
    ["cui_voice_resample.out"] = { len = "param:columns", dir = "out", written = "$r" }, -- returns the number written
    ["cui_cron_next.next"] = { dir = "out" },
    ["cui_regex_search.text"] = { len = "bytes:len" },
    ["cui_regex_search.m"] = { dir = "out", single = true, cite = "cui.h:4782-4789 (one cui_regex_match), cui_regex.c:497" },
    ["cui_diff_compute.old_text"] = { len = "bytes:old_len" },
    ["cui_diff_compute.new_text"] = { len = "bytes:new_len" },
    ["cui_diff_compute.hunks"] = { len = "param:cap", dir = "out", written = "$r", total = "$r" },  -- returns how many exist
    ["cui_diff_compute.stats"] = { dir = "out", single = true, cite = "cui.h:2034-2041 (one cui_diff_stats), cui_diff.c:620" },
    ["cui_diff_words.old_line"] = { len = "bytes:old_len" },
    ["cui_diff_words.new_line"] = { len = "bytes:new_len" },
    ["cui_diff_words.old_ranges"] = { len = "param:cap", dir = "out", written = "out:old_count" },
    ["cui_diff_words.new_ranges"] = { len = "param:cap", dir = "out", written = "out:new_count" },
    -- key_capacity 0: no room, a double click adds no key (cui.h:4378, cui_timeline.c:613)
    ["cui_timeline_track.keys"] = { len = "param:key_count", cap = "param:key_capacity", dir = "inout", zero = "read_only" },
    ["cui_timeline_track.key_selected"] = { len = "parallel:keys", cap = "param:key_capacity", dir = "inout",
      zero = "read_only" },
    ["cui_timeline_track.clips"] = { len = "param:clip_count", dir = "inout" },
    ["cui_histogram_series.counts"] = { len = "param:buckets" },        -- the time_histogram call's `buckets`
    ["cui_keymap_opts.categories"] = { len = "param:category_count" },
    ["cui_month_opts.day_names"] = { len = "fixed:7" },
    ["cui_month_opts.month_names"] = { len = "fixed:12" },
    ["cui_query_match.values"] = { len = "parallel:fields" },           -- values[i] for field i (cui.h:4551)
    ["cui_tree_table_events.dropped"] = { len = "param:drop_count" },
    ["cui_voice_session_opts.owners"] = { len = "parallel:levels" },
    ["cui_voice_wave_opts.owners"] = { len = "parallel:levels" },
  },

  -- `bool f(..., T *out)` returning the value or nil (binding addendum §4: cron_next never yields 0).
  nil_on_false = { cui_cron_next = "cui.h:4578 false when no time matches" },

  -- Views without a `cui_ctx *` (§4.14): plain functions, Titan-owned temporaries.
  helper = {
    cui_cron_next = "pure: next match of a cron expression",
    cui_curve_eval = "pure: evaluates curve keys",
    cui_diff_compute = "pure: line diff into caller rows",
    cui_diff_words = "pure: word diff of two lines",
    cui_flame_sort = "pure: sorts spans in place",
    cui_gradient_eval = "pure: color at a position of gradient stops",
    cui_http_method_name = "pure: static name",
    cui_http_reason = "pure: static reason phrase",
    cui_log_append_text = "state: appends to a LogBuffer",
    cui_log_clear = "state: clears a LogBuffer",
    cui_log_get = "state: reads a line of a LogBuffer",
    cui_log_init = "state: LogBuffer construction",
    cui_markdown_apply_task = "pure: toggles a task box in markdown text",
    cui_query_match = "pure: evaluates a query against a record",
    cui_query_op_name = "pure: static operator name",
    cui_query_text = "pure: query as text",
    cui_regex_search = "pure: regex search of a subject",
    cui_terminal_clear = "state: clears a TerminalBuffer",
    cui_terminal_init = "state: TerminalBuffer construction",
    cui_terminal_write = "state: writes to a TerminalBuffer",
    cui_trace_sort = "pure: sorts spans in place",
    cui_tree_move = "pure: relinks tree nodes in place",
    cui_tree_sort = "pure: sorts sibling lists through a comparator",
    cui_url_params = "pure: parses query parameters",
    cui_url_set_params = "pure: writes query parameters into a URL buffer",
    cui_voice_resample = "pure: resamples levels",
    cui_date_today = "pure: today's date from the C clock",
    cui_date_to_days = "pure",
    cui_date_from_days = "pure",
    cui_key_name = "pure: static name of a key",
    cui_path_has_extension = "pure",
  },

  -- printf sinks (§4.15): `args` is the cui.check_format kind; `printf = false` = not a format.
  format_kind = {
    ["cui_slider_opts.format"] = { args = "double" },                 -- cui_controls.c:356-358
    ["cui_scrub_opts.format"] = { args = "double" },                  -- cui_actions.c:945,963
    ["cui_knob_opts.format"] = { args = "double" },                   -- cui_dials.c:32-33,159
    ["cui_fader_opts.format"] = { args = "double" },                  -- cui_dials.c:366
    ["cui_ruler_opts.format"] = { args = "double" },                  -- cui_pickers.c:1046,1068
    ["cui_histogram_opts.format"] = { args = "double" },              -- cui_pickers.c:1182,1196
    ["cui_gradient_slider_opts.format"] = { args = "double" },        -- cui_creative.c:461-464
    ["cui_step_slider_opts.format"] = { args = "int" },               -- cui_creative.c:627 "%d", *value
    ["cui_counter_opts.format"] = { args = "double" },                -- cui_media.c:455 snprintf(fmt, value)
    ["cui_curve_opts.x_format"] = { args = "double" },                -- cui_curves.c cui__cv_fmt(fmt, rd, x)
    ["cui_curve_opts.y_format"] = { args = "double" },                -- cui_curves.c cui__cv_fmt(fmt, rd, y)
    ["cui_prop_opts.format"] = { args = "double" },                   -- cui_tools.c:276,290 -> cui_scrub_ex
    ["cui_selection_bar_opts.count_format"] = { args = "int" },       -- cui_canvas.c:1153 "%d selected"
    ["cui_tour_opts.count_format"] = { args = "int,int" },            -- cui_tour.c:135 "%d of %d"
    -- cui__fmt_value(ui, fmt, (double)v) (cui_charts.c:33-35)
    ["cui_chart_opts.format"] = { args = "double" },
    ["cui_bar_list_opts.format"] = { args = "double" },
    ["cui_calendar_heatmap_opts.format"] = { args = "double" },
    ["cui_candlestick_opts.format"] = { args = "double" },
    ["cui_funnel_opts.format"] = { args = "double" },
    ["cui_heatmap_opts.format"] = { args = "double" },
    ["cui_pattern_meter_opts.format"] = { args = "double" },
    ["cui_radar_opts.format"] = { args = "double" },
    ["cui_radial_gauge_opts.format"] = { args = "double" },
    ["cui_sankey_opts.format"] = { args = "double" },
    ["cui_scatter_opts.x_format"] = { args = "double" },
    ["cui_scatter_opts.y_format"] = { args = "double" },
    ["cui_split_bar_opts.format"] = { args = "double" },
    ["cui_treemap_opts.format"] = { args = "double" },
    ["cui_waffle_opts.format"] = { args = "double" },
    -- axis labels (cui_instrument.c:37-47,393-395,609)
    ["cui_dot_chart_opts.format"] = { args = "double" },
    ["cui_dot_chart_opts.x_format"] = { args = "double" },
    ["cui_event_track_opts.format"] = { args = "double" },
  },

  -- Opts fields hidden behind an identically named positional parameter (§6.2a rule 1).
  suppress_opts = {
    cui_icon_button = { "icon" },
    cui_donut_chart = { "labels", "label_count" },   -- the slice names are positional; axis labels are unused (cui_charts.c donut)
    cui_markdown = { "length" },   -- a byte count past the end of the Titan string would overread: CUI measures the copy
    cui_flame_graph = { "clock_epoch", "utc" },   -- upstream 084e6f3 wall-clock trace options deferred past 0.4.0
    cui_trace_view = { "clock_epoch", "utc" },    -- upstream 084e6f3 wall-clock trace options deferred past 0.4.0
  },

  -- Explicit renames for collisions rule 6.2a cannot resolve: ["<unit>.<name>"] = "titan_name".
  rename = {
    ["cui_step_slider_opts.value"] = "value_text",      -- `int *value` is positional
    ["cui_gradient_slider_opts.value"] = "value_text",  -- `float *value` is positional
  },
  -- Titan prose for C names the catalog's docs use (prose.lua translates enum values, icons,
  -- bound functions and records by itself; these are the rest).
  -- C pointer parameters that accept NULL, so the Titan parameter is optional
  -- a scope's middle call indexing an extent fixed by its begin (P3C-2): checked against the open
  -- scope's begin-time value before C
  scope_bounds = {
    ["cui_data_grid_row.row"] = { family = "data_grid", bound = "row_count",
      cite = "cui_grid.c:304-335 (b->o.selected[row] and the cursor written for the row)" },
  },
  -- 0.2.0, additive: families with a second closure form, `<name>_with`, whose body receives the
  -- begin's results (everything `begin_<name>` returns after its admission). `summary` replaces
  -- the begin's summary in that form: the managed form never asks the caller to end its scope.
  closure_results = {
    data_grid = { cite = "include/cui/cui.h:1549-1551 (begin returns the visible range the body must build)",
      summary = "A virtualized data grid as a managed scope: `body` builds the rows in view, from `first` to `last` (inclusive), with data.data_grid_row and the cell calls." },
    tree_table_menu = { cite = "src/cui_treetable.c:836 (*node = st->menu_node in begin)",
      summary = "The context menu of table `id` (after data.end_tree_table) as a managed scope: `body` runs while the menu is open and receives the node it was opened for; fill it with overlay.menu_item and friends." },
  },
  nullable = {
    ["cui_code_editor_find.query"] = true,   -- cui.h:1945 NULL closes the find bar
  },

  doc_names = {
    cui_board_begin = "planning.begin_board",
    cui_board_end = "planning.end_board",
    cui_node_editor_begin = "planning.begin_node_editor",
    cui_menu_item = "overlay.menu_item",
    cui_markdown = "data.markdown",
    cui_code_block = "data.code_block",
    cui_timeline_ruler = "a `cui.TimelineRuler`",
    CUI_VOICE_SILENT = "silent (a level below zero)",
  },

  -- Curated Titan prose: a parameter or field (`<struct-or-fn>.<name>`), a return (`<fn>.return`),
  -- a function summary (`<view>`) or a record summary (`<struct>`). Used where the C doc says
  -- something the Titan binding does differently (fact-check F28-F32).
  docs = {
    ["cui_data_grid_row.row"] = "a row of the open grid, 1 to the `row_count` its begin was given",
    ["cui_timeline_track.key_capacity"] = "room for keys: at least `#keys`, or `0` for none (a double click then adds no key); never negative",
    ["cui_step_slider_opts.labels"] = "one label per step from `min` to `max`; when `max <= min` there are two steps (`min` and `min + 1`), so two labels",
["cui_checklist.return"] = "the step whose action button was clicked (1-based), or `0`",
    ["cui_reactions.return"] = "the reaction that changed (1-based), or `0`",
    ["cui_speed_dial.return"] = "the chosen action (1-based), or `0`",
    ["cui_breadcrumb.return"] = "the clicked ancestor (1-based), or `0`",
    ["cui_toc.return"] = "the section now active (1-based)",
    ["cui_command_palette.return"] = "the chosen command (1-based), or `0`",
    ["cui_tree_move.return"] = "the new first top-level node (1-based)",
    ["cui_tree_sort.return"] = "the new first top-level node (1-based)",
    ["cui_tree_table_row.return"] = "the node of the next row in view (1-based), or `0` when there are no more",
    ["cui_activity_rings.return"] = "the clicked ring (1-based), or `0`",
    ["cui_bar_list.return"] = "the clicked item (1-based, in `items` order), or `0`",
    ["cui_calendar_heatmap.return"] = "the clicked day (1-based index into `values`), or `0`",
    ["cui_candlestick.return"] = "the candle under the crosshair, pointer or keys (1-based), or `0`",
    ["cui_funnel.return"] = "the clicked stage (1-based), or `0`",
    ["cui_heatmap.return"] = "the clicked cell (1-based, row by row: `(row - 1) * cols + col`), or `0`",
    ["cui_radar_chart.return"] = "the clicked axis (1-based), or `0`",
    ["cui_sankey.return"] = "the clicked node (1-based), `#nodes` plus the 1-based link for a clicked link, or `0`",
    ["cui_scatter_chart.return"] = "the clicked point (1-based, counting through the series in order), or `0`",
    ["cui_split_bar.return"] = "the clicked item (1-based), or `0`",
    ["cui_treemap.return"] = "the clicked item (1-based), or `0`",
    ["cui_waffle.return"] = "the clicked item (1-based), or `0`",
    ["cui_gantt.return"] = "the activated task (1-based), or `0`",
    ["cui_week_calendar.return"] = "the activated event (1-based), or `0`",
    ["cui_agent_plan.return"] = "the clicked step (1-based), or `0`",
    ["cui_prompt_suggestions.return"] = "the clicked suggestion (1-based), or `0`",
    ["cui_source_list.return"] = "the clicked source (1-based), or `0`",
    cui_sankey = "Sankey diagram. Returns the clicked node (1-based), `#nodes` plus the 1-based link for a clicked link, or `0` when neither was clicked.",
    cui_code_editor_find = "Opens the find bar with `query` and selects the next match; `nil` closes the bar.",
    cui_cron_describe = "Describes a cron expression in words, such as \"Every weekday at 09:30\".",
    ["cui_cron_describe.return"] = "an owned string, or `nil` if the expression is invalid",
    cui_flame_graph = "Flame graph of `spans`. `selected` is the selected span (1-based, `0` for none) and comes back updated.",
    cui_hex_view = "Hex viewer over `data`. `sel` holds the selection and is updated in place.",
    cui_json_view_selected_path = "The path of the node a click selected in the JSON viewer, or `nil` until one is.",
    cui_timeline_editor = "Timeline editor. `time` (or `time_cell`) is the playhead in seconds and comes back updated.",
    cui_title_bar = "Title bar: the top row of a window that draws its own title bar (`app.create` with `custom_title_bar = true`), with an optional icon and title, then the app's controls, and the window buttons (minimize, maximize or restore, close) at the end.",
    cui_flame_span_rect = "Where a span was drawn in the latest frame, in points (zero size when out of view). `flame` is the graph's id: `ui:last_id()` right after the call.",
    cui_trace_span_rect = "Where a span was drawn in the latest frame, in points (zero size when out of view). `trace` is the view's id: `ui:last_id()` right after the call.",
    cui_table_reveal_row = "Inside a `data.table` scope: keeps row `row` (1 for the first `data.table_row` call) in view with the least movement, as `layout.scroll_reveal` does, from the latest layout.",
    ["cui_file_picker_opts.list"] = "function that lists a folder; omitted, the picker lists the local disk",
    ["cui_sankey_opts.node_colors"] = "Optional, one color per node. Omit the array for defaults, or pass `cui.TRANSPARENT` for an individual node to use its default color.",
    ["cui_trace_opts.colors"] = "span colors, as in `data.flame_graph`; omitted: the six series colors",
    ["cui_swipe_item_end.return"] = "the raw action code: `-1` for none, `0` to `#left - 1` for the left actions, `100 + i` for the zero-based right action `i`",
    cui_board_target = "What a board's context menu was opened on: an item or a line (their ids, `-1` when not one), and the canvas point. A right click opens it (selecting what it was on), as does Shift+F10 for the selected item or line.",
    cui_cal_event = "An event of `planning.week_calendar`, which shows seven day columns on an hour grid. Drag an event to move it (15 minute steps), drag its bottom edge to resize it.",
    cui_check_step = "A step of `controls.checklist`, an onboarding card with progress and steps. The first open step shows its description and action. Clicking a step's circle toggles done.",
    cui_diff_hunk = "A change between two texts, from `data.diff_compute`: old lines `old_start` to `old_start + old_count - 1` became new lines `new_start` to `new_start + new_count - 1`, numbered from 0 as in CUI (lines are coordinates, not list indexes); a pure insertion has `old_count` 0 and goes before old line `old_start`.",
    cui_diff_range = "A word mark within one line, from `data.diff_words`: `length` bytes from byte offset `start` (0-based, as in CUI).",
    cui_meter_part = "A part of `controls.pattern_meter`, a stacked usage bar (storage, budgets, quotas) whose parts differ in color and in the density of their dots, so it still reads in grayscale, in print and without telling hues apart.",
    cui_reaction = "A pill of `controls.reactions`: an icon with a count. Clicking toggles `active` and adjusts the count.",
    cui_speed_action = "An action of `controls.speed_dial`, a round floating action button that fans out related actions.",
    cui_swipe_action = "An action of `controls.swipe_item`: drag a row sideways (or swipe on a trackpad) to reveal actions behind it. A long swipe triggers the first action.",
    cui_tour_step = "A step of `overlay.tour`: a spotlight on one control at a time, with a card beside it that says what the control does.",
  },
}
