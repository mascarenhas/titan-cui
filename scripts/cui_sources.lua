-- The vendored CUI sources and what each platform adds, as data for
-- scripts/build_cui.lua and scripts/vendor_cui.lua.
--
-- `core` mirrors CUI_CORE_SOURCES in vendor/cui/CMakeLists.txt plus the
-- embedded fonts (CUI_DEFAULT_FONTS=ON); `build_cui.lua check-sources` fails
-- when the two drift apart.

return {
   upstream = {
      url = "https://github.com/mascarenhas/CUI",
      commit = "0f730c64",
      commit_full = "0f730c648223e0ec679061c142a60cbd04109da8",   -- branch titan-cui-0.4 (fork of yappologistic/CUI 084e6f3)
      version = "1.5.0+titan-cui-0.4",
   },

   -- The provider's logical modules, in build order. The rockspec repeats this
   -- list as a string literal (rockspecs run with an empty _ENV).
   roots = {
      "cui", "cui.app", "cui.layout", "cui.theme", "cui.draw", "cui.icons",
      "cui.controls", "cui.inputs", "cui.overlay", "cui.files", "cui.hud",
      "cui.charts", "cui.instruments", "cui.navigation", "cui.data", "cui.planning",
      "cui.devtools", "cui.ai", "cui.social",
      -- The high-level models (pure Titan over the modules above).
      "cui.views", "cui.kanban", "cui.forms", "cui.commands",
   },

   -- Modules of the browser provider (titan-cui-browser): the shared ones, the
   -- browser variant of cui.app and the browser-only cui.web; cui.files and cui.hud are
   -- native only.
   browser_roots = {
      "cui", "cui.app", "cui.layout", "cui.theme", "cui.draw", "cui.icons",
      "cui.controls", "cui.inputs", "cui.overlay", "cui.web",
      "cui.charts", "cui.instruments", "cui.navigation", "cui.data", "cui.planning",
      "cui.devtools", "cui.ai", "cui.social",
      -- The high-level models (pure Titan over the modules above).
      "cui.views", "cui.kanban", "cui.forms", "cui.commands",
   },

   -- Provider test suites (tests/*_test.titan) that need the native target: windows,
   -- backends and waking (the native cui.app), cui.files, and the pixel baselines read
   -- from files. Every other suite also runs on the browser target, offscreen in Node
   -- (build_cui.lua browser-offscreen-test), so a new suite is covered there by default.
   native_only_tests = {
      "app_window_test", "backend_test", "contexts_threads_test", "files_test", "pixels_test",
      "wake_test", "gl_app_test", "hud_test",
   },

   -- The generated JavaScript bindings modules (tools/gen_bindings_js.lua) the
   -- browser rock installs into dist/browser/cui/: base grants, the confined panel
   -- and trusted page mounts, readback, clipboard, the WebGL2 grants (composed
   -- only where the browser has WebGL2; readback needs them), and the HUD's hit
   -- target for cui.web.attach_hud pages.
   browser_bindings = {
      "cui.bindings.mjs", "cui-panel.bindings.mjs", "cui-page.bindings.mjs",
      "cui-capture.bindings.mjs", "cui-clipboard.bindings.mjs", "cui-webgl.bindings.mjs",
      "cui-hud.bindings.mjs",
   },

   core = {
      "src/cui_core.c",
      "src/cui_theme.c",
      "src/cui_draw.c",
      "src/cui_text.c",
      "src/cui_layout.c",
      "src/cui_widgets.c",
      "src/cui_controls.c",
      "src/cui_textedit.c",
      "src/cui_overlay.c",
      "src/cui_data.c",
      "src/cui_charts.c",
      "src/cui_extras.c",
      "src/cui_actions.c",
      "src/cui_pickers.c",
      "src/cui_disclosure.c",
      "src/cui_loading.c",
      "src/cui_grid.c",
      "src/cui_treetable.c",
      "src/cui_code.c",
      "src/cui_markdown.c",
      "src/cui_editor.c",
      "src/cui_diff.c",
      "src/cui_tools.c",
      "src/cui_hex.c",
      "src/cui_social.c",
      "src/cui_media.c",
      "src/cui_planning.c",
      "src/cui_chrome.c",
      "src/cui_dock.c",
      "src/cui_viz.c",
      "src/cui_motion.c",
      "src/cui_ai.c",
      "src/cui_voice.c",
      "src/cui_image.c",
      "src/cui_nodes.c",
      "src/cui_flame.c",
      "src/cui_curves.c",
      "src/cui_timeline.c",
      "src/cui_dials.c",
      "src/cui_month.c",
      "src/cui_strings.c",
      "src/cui_devtools.c",
      "src/cui_graph.c",
      "src/cui_devpanels.c",
      "src/cui_regex.c",
      "src/cui_devviews.c",
      "src/cui_instrument.c",
      "src/cui_canvas.c",
      "src/cui_tour.c",
      "src/cui_photo.c",
      "src/cui_creative.c",
      "src/cui_files.c",
      "src/cui_terminal.c",
      "src/cui_emoji.c",
      "src/render/cui_render_sw.c",
      "src/render/cui_render_gl.c",
   },

   -- CUI_DEFAULT_FONTS=ON: the embedded Inter, Geist and Lucide fonts.
   fonts = {
      "src/cui_font_data.c",
      "src/cui_inflate.c",
   },

   -- Every native window backend uses the shared loop and the file dialogs.
   -- cui_dialogs.c is the only owner of cui__plat_file_dialog/open_url.
   app_common = {
      "src/platform/cui_app.c",
      "src/platform/cui_dialogs.c",
   },

   platforms = {
      x11 = {
         sources = { "src/platform/cui_app_x11.c" },
         pkg_config = "x11",
         env = "X11",
         libs = { "X11", "m", "dl", "pthread" },
         os = { linux = true, bsd = true },
      },
      wayland = {
         sources = { "src/platform/cui_app_wayland.c" },
         pkg_config = "wayland-client wayland-egl wayland-cursor xkbcommon",
         env = "WAYLAND",
         wayland_protocols = {
            "stable/xdg-shell/xdg-shell",
            "stable/viewporter/viewporter",
            "staging/fractional-scale/fractional-scale-v1",
            "unstable/xdg-decoration/xdg-decoration-unstable-v1",
         },
         defines = { "CUI_WAYLAND" },
         libs = { "wayland-client", "wayland-egl", "wayland-cursor", "xkbcommon", "m", "dl", "pthread" },
         os = { linux = true, bsd = true },
      },
      -- patches/0001-platform-headless-backend.patch
      headless = {
         sources = { "src/platform/cui_app_headless.c" },
         libs = { "m", "pthread" },
         os = { linux = true, bsd = true },
      },
      -- patches/0004-linux-runtime-backends.patch: Wayland, X11 and headless in one
      -- archive, chosen when the app is created; the window systems' libraries are
      -- opened with dlopen, so only their headers are needed here (pkg-config --cflags)
      -- and the provider links libdl, libm and the thread library alone. A backend
      -- whose headers are missing is left out (CUI_REQUIRE_BACKENDS=wayland,x11 makes
      -- that an error); headless is always built.
      linux = {
         sources = {
            "src/platform/cui_platform_multi.c",
            "src/platform/cui_dynsym.c",
            "src/platform/cui_app_headless.c",
         },
         backends = {
            {
               name = "wayland",
               sources = { "src/platform/cui_app_wayland.c" },
               pkg_config = "wayland-client wayland-egl wayland-cursor xkbcommon",
               define = "CUI_BACKEND_WAYLAND",
               wayland_core = true,   -- wayland.xml's interfaces, private (cui_wl_rename.h)
               wayland_protocols = {
                  "stable/xdg-shell/xdg-shell",
                  "stable/viewporter/viewporter",
                  "staging/fractional-scale/fractional-scale-v1",
                  "unstable/xdg-decoration/xdg-decoration-unstable-v1",
               },
            },
            {
               name = "x11",
               sources = { "src/platform/cui_app_x11.c" },
               pkg_config = "x11",
               define = "CUI_BACKEND_X11",
            },
         },
         env = "LINUX",
         defines = { "CUI_PLATFORM_MULTI" },
         libs = { "dl", "m", "pthread" },
         os = { linux = true, bsd = true },
      },
      cocoa = {
         objc = { "src/platform/cui_app_cocoa.m" },
         defines = { "GL_SILENCE_DEPRECATION" },
         frameworks = { "Cocoa", "QuartzCore", "OpenGL" },
         os = { darwin = true },
      },
      win32 = {
         sources = { "src/platform/cui_app_win32.c", "src/platform/cui_win32_composition.c" },
         libs = { "user32", "gdi32", "opengl32", "shell32", "imm32", "dwmapi", "comdlg32", "ole32" },
         os = { windows = true },
      },
   },

   -- What scripts/vendor_cui.lua keeps from the upstream tree (after applying
   -- patches/series): everything except the site's screenshots and the web
   -- build, of which the API exporter needs only the two files kept below.
   vendor_drop = {
      "docs/images",
      "web",
      ".github",
      ".gitignore",
      ".gitattributes",
      "AGENTS.md",
      "CLAUDE.md",
   },
   vendor_keep_inside_dropped = {
      "web/tools/gen_catalog.py",
      "web/host/extra_scenes.inc",
   },
}
