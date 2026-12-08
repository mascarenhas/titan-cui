-- Curated generator overrides for tools/gen_cui_bindings.lua.
-- Phase 1 emitters (enums, icons) read: skip_enums, extra_constants, header_module.
-- The remaining keys seed the Phase 3 component emitter and follow the binding
-- conventions contract (design §6); the generator rejects unknown keys.
return {
  -- CUI header → Titan module that owns its enum constants (§6.2).
  header_module = {
    ["include/cui/cui.h"] = "cui",
    ["include/cui/cui_app.h"] = "cui.app",
  },

  -- Calls whose category would place them elsewhere (§6.1).
  module_of = { cui_toast = "overlay", cui_toast_action_clicked = "overlay", cui_toast_dismiss = "overlay" },

  -- Modules written by hand; the component emitter never generates into them.
  hand_owned_modules = { layout = true, draw = true, theme = true, app = true, context = true, files = true },

  -- Enums with a Titan replacement or no public meaning.
  skip_enums = { cui_size_kind = true, cui_texture_format = true, cui_sw_format = true },

  -- Unnamed-enum constants of the host event-loop embedding (cui.app uses them privately).
  skip_constants = { CUI_APP_POLL_READABLE = true, CUI_APP_POLL_WRITABLE = true, CUI_APP_POLL_ERROR = true,
                     CUI_APP_POLL_STOPPED = true, CUI_APP_POLL_BEGIN = true, CUI_APP_POLL_WAIT = true },

  -- Macros that are not enum members but belong with the enum constants.
  extra_constants = {
    { name = "CUI_MOD_PRIMARY", type = "Mod", doc = "The primary shortcut modifier: Command on macOS, Ctrl elsewhere." },
  },

  -- Index out-parameters: 1-based in Titan, 0 = none, no cell form (§6.6).
  index_params = { cui_segmented = { "index" }, cui_select = { "index" }, cui_tabs = { "index" },
                   cui_radio_group = { "index" }, cui_pagination = { "page" } },

  -- Out-only parameters: returned, never accepted (§6.2a rule 4).
  out_only = { cui_virtual_list = { "first", "last" } },

  -- Pointers CUI keeps after the call (§6.6); mutated_later = false means the value
  -- form uses a frame-arena slot and the cell form roots the cell for the frame.
  retains_pointer = { cui_split = { ratio = { mutated_later = false } } },

  -- Optional arrays read with the count of a required array (§6.3, S10).
  parallel_to = { cui_segmented = { icons = "items" }, cui_select = { icons = "items" }, cui_tabs = { icons = "items" } },

  -- printf-style options that receive exactly one double (§7.7, S10).
  format_double = { cui_slider = { "format" } },

  -- Opts fields hidden behind an identically named positional parameter (§6.2a rule 1).
  suppress_opts = { cui_icon_button = { "icon" } },

  -- Explicit renames for collisions rule 6.2a cannot resolve.
  rename = {},

  -- Parameters audited as copied by CUI during the call (§6.5); none in Phase 1.
  copies_on_call = {},
}
